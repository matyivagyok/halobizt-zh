#!/usr/bin/env bash
# Alap ("golden") LXC template az R1 mögötti ideiglenes hálón -> OPNsense nélkül is van internet.
# Ebből klónozzuk mind a 6 LXC-t (20-clone-lxcs.sh).
source "$(dirname "$0")/lib.sh"
need_root

ct_exists "$GOLDEN_ID" && die "CT $GOLDEN_ID már létezik (pct destroy $GOLDEN_ID, ha újra akarod)"

log "LXC template keresése: $LXC_TEMPLATE_PATTERN"
pveam update >/dev/null || warn "pveam update nem sikerült, a meglévő listával megyek tovább"
TPL=$(pveam available --section system | awk '{print $2}' | grep "^${LXC_TEMPLATE_PATTERN}" | sort -V | tail -1 || true)
[ -n "$TPL" ] || die "nincs $LXC_TEMPLATE_PATTERN template a listában"
if ! pveam list local | grep -q "$TPL"; then
  log "letöltés: $TPL"
  pveam download local "$TPL"
fi
ok "template: $TPL"

log "CT $GOLDEN_ID létrehozása ($WAN_BR, $GOLDEN_TEMP_IP)"
pct create "$GOLDEN_ID" "local:vztmpl/$TPL" --hostname golden --memory 1024 --cores 2 \
  --rootfs "$STORAGE:8" --net0 "name=eth0,bridge=$WAN_BR,ip=$GOLDEN_TEMP_IP,gw=$TEMP_GW" \
  --nameserver "$TEMP_DNS" --password "$PASS" --unprivileged 1 --features nesting=1 --start 1

wait_ct_net "$GOLDEN_ID" || die "a golden CT nem éri el az internetet ($WAN_BR / $GOLDEN_TEMP_IP / $TEMP_GW)"

log "alapcsomagok + student user"
pct exec "$GOLDEN_ID" -- env PASS="$PASS" bash -s <<'EOF'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q openssh-server sudo python3 curl wget gnupg ca-certificates \
  netcat-traditional locales libwrap0 less python3-apt
sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen && locale-gen >/dev/null
id student >/dev/null 2>&1 || useradd -m -s /bin/bash student
echo "student:$PASS" | chpasswd

# Klónonként egyedi SSH host kulcs: első bootkor generálódik
cat > /etc/systemd/system/regen-ssh-hostkeys.service <<'UNIT'
[Unit]
Description=Regenerate SSH host keys on first boot
Before=ssh.service
ConditionPathExists=!/etc/ssh/ssh_host_ed25519_key
[Service]
Type=oneshot
ExecStart=/usr/bin/ssh-keygen -A
[Install]
WantedBy=multi-user.target
UNIT
systemctl enable regen-ssh-hostkeys.service

# takarítás a template előtt
rm -f /etc/ssh/ssh_host_*
truncate -s0 /etc/machine-id
apt-get clean
rm -rf /var/lib/apt/lists/* /root/.bash_history
EOF

log "template-té alakítás"
pct shutdown "$GOLDEN_ID" --timeout 60 || pct stop "$GOLDEN_ID"
pct template "$GOLDEN_ID"
ok "golden template kész: CT $GOLDEN_ID"
