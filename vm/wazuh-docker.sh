#!/usr/bin/env bash
# Wazuh single-node Docker stack a Wazuh VM-en (121, Ubuntu Server 24.04), a VM konzolján:
#   curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/vm/wazuh-docker.sh | sudo bash
# (verzió felülírása: ... | WAZUH_VER=4.14.x bash)
# A végén létrehozza a /root/wazuh-netswitch.sh-t (átköltöztetés a VLAN20-ba, docs/C-monitoring.md).
set -euo pipefail
WAZUH_VER=${WAZUH_VER:-4.14.11}
export DEBIAN_FRONTEND=noninteractive

echo "[wazuh] alapcsomagok + docker"
apt-get update -q
apt-get install -y -q curl git ca-certificates
if command -v docker >/dev/null; then
  echo "[wazuh] Docker már fent van: $(docker --version)"
else
  curl -fsSL https://get.docker.com | sh
fi
systemctl enable --now docker
if ! docker compose version >/dev/null 2>&1; then
  echo "[wazuh] docker compose plugin hiányzik -> telepítés"
  apt-get install -y -q docker-compose-plugin || apt-get install -y -q docker-compose-v2
fi
docker compose version

echo "[wazuh] vm.max_map_count"
sysctl -w vm.max_map_count=262144
echo "vm.max_map_count=262144" > /etc/sysctl.d/99-wazuh-max-map-count.conf

cd /root
[ -d wazuh-docker ] || git clone --depth 1 https://github.com/wazuh/wazuh-docker.git -b "v${WAZUH_VER}"
cd wazuh-docker/single-node
if [ ! -f config/wazuh_indexer_ssl_certs/root-ca.pem ]; then
  # a generator konténer néha nem nulla kóddal lép ki (pl. "find: command not found"), pedig a tanúsítványok elkészülnek
  docker compose -f generate-indexer-certs.yml run --rm generator || true
fi
[ -f config/wazuh_indexer_ssl_certs/root-ca.pem ] || { echo "[wazuh] HIBA: nem készültek el a tanúsítványok"; exit 1; }
echo "[wazuh] tanúsítványok OK"
echo "[wazuh] docker compose up (az image-ek letöltése néhány perc)"
docker compose up -d

# --- átköltöztető script a VLAN20-ba (31-wazuh-move.sh UTÁN futtasd) ---
cat > /root/wazuh-netswitch.sh <<'NET'
#!/usr/bin/env bash
# Statikus IP a VLAN20-ban. Előtte a Proxmox GUI-ban: VM -> Hardware -> Network Device -> vmbr2, VLAN Tag 20
set -euo pipefail
IP=${WAZUH_IP:-10.0.20.20/24}; GW=${WAZUH_GW:-10.0.20.1}; DNS=${DNS:-1.1.1.1}
IF=$(ip -o link show | awk -F': ' '$2!="lo" && $2!~/^(docker|br-|veth)/{print $2; exit}')
echo "interfész: $IF -> $IP gw $GW"
mkdir -p /etc/cloud/cloud.cfg.d
echo 'network: {config: disabled}' > /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
if ls /etc/netplan/*.yaml >/dev/null 2>&1; then
  mkdir -p /root/netplan.bak && mv /etc/netplan/*.yaml /root/netplan.bak/
  cat > /etc/netplan/90-static.yaml <<EOF
network:
  version: 2
  ethernets:
    $IF:
      dhcp4: false
      addresses: [$IP]
      routes: [{to: default, via: $GW}]
      nameservers: {addresses: [$DNS]}
EOF
  chmod 600 /etc/netplan/90-static.yaml
  netplan apply
else
  # ifupdown (Debian netinst): az egész /etc/network/interfaces újraírva
  cp /etc/network/interfaces /root/interfaces.bak 2>/dev/null || true
  rm -f /etc/network/interfaces.d/50-cloud-init
  cat > /etc/network/interfaces <<EOF
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback

auto $IF
iface $IF inet static
    address $IP
    gateway $GW
EOF
  ip addr flush dev "$IF"; ip addr add "$IP" dev "$IF"; ip link set "$IF" up
  ip route replace default via "$GW"
fi
if [ -L /etc/resolv.conf ] && command -v resolvectl >/dev/null; then
  resolvectl dns "$IF" "$DNS" || true
else
  echo "nameserver $DNS" > /etc/resolv.conf
fi
ip -4 a show "$IF"; ip r
ping -c2 -W2 "$GW" && ping -c2 -W2 1.1.1.1 && echo "OK: VLAN20 + internet"
NET
chmod +x /root/wazuh-netswitch.sh

echo "[wazuh] várakozás a dashboardra..."
for _ in $(seq 1 60); do
  if curl -ks -o /dev/null -w '%{http_code}' https://127.0.0.1 | grep -qE '^(200|302)$'; then
    echo "[wazuh] OK – dashboard: https://<VM IP>  (admin / SecretPassword)"; docker compose ps; exit 0
  fi
  sleep 10
done
echo "[wazuh] a dashboard még nem válaszol: docker compose ps ; docker compose logs -f wazuh.dashboard"
