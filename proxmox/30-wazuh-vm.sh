#!/usr/bin/env bash
# Wazuh VM Debian 12 cloud image-ből (nincs ISO telepítés), cloud-inittel.
# Először az R1 mögötti ideiglenes hálón indul ($WAZUH_TEMP_IP), hogy a Docker image-ek
# letöltése az OPNsense-re várás nélkül elinduljon. Átköltöztetés: 31-wazuh-move.sh
source "$(dirname "$0")/lib.sh"
need_root

vm_exists "$WAZUH_ID" && die "VM $WAZUH_ID már létezik"

IMG="$ISO_DIR/$(basename "$DEBIAN_CLOUD_IMG_URL")"
if [ ! -f "$IMG" ]; then
  log "cloud image letöltése"
  wget -q --show-progress -O "$IMG" "$DEBIAN_CLOUD_IMG_URL"
fi

log "VM $WAZUH_ID létrehozása"
qm create "$WAZUH_ID" --name wazuh --memory "$WAZUH_RAM" --cores "$WAZUH_CORES" --cpu host --ostype l26 \
  --net0 "virtio,bridge=$WAN_BR" --scsihw virtio-scsi-pci \
  --scsi0 "$STORAGE:0,import-from=$IMG" --ide2 "$STORAGE:cloudinit" --boot order=scsi0 \
  --serial0 socket --vga serial0 --onboot 1 \
  --ciuser student --cipassword "$PASS" \
  --ipconfig0 "ip=$WAZUH_TEMP_IP,gw=$TEMP_GW" --nameserver "$TEMP_DNS"
qm resize "$WAZUH_ID" scsi0 "$WAZUH_DISK"
qm start "$WAZUH_ID"

ok "Wazuh VM indul. Következő lépés (~1 perc múlva):"
cat <<EOF
  GUI > $WAZUH_ID > Console (xterm.js, ide lehet bemásolni) -> login: student / $PASS
  sudo -i
  curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/vm/wazuh-docker.sh | WAZUH_VER=$WAZUH_VER bash
EOF
