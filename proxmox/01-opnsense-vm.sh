#!/usr/bin/env bash
# Letölti az OPNsense ISO-t és létrehozza+elindítja az R2 VM-et.
# Utána: GUI console -> installer/opnsense -> Install (UFS) -> root jelszó -> reboot.
source "$(dirname "$0")/lib.sh"
need_root

ISO="OPNsense-${OPNSENSE_VER}-dvd-amd64.iso"
mkdir -p "$ISO_DIR"
if [ ! -f "$ISO_DIR/$ISO" ]; then
  log "ISO letöltése: $OPNSENSE_MIRROR/$OPNSENSE_VER/$ISO.bz2"
  wget -q --show-progress -O "$ISO_DIR/$ISO.bz2" "$OPNSENSE_MIRROR/$OPNSENSE_VER/$ISO.bz2"
  log "kitömörítés"
  bunzip2 -f "$ISO_DIR/$ISO.bz2"
fi
ok "ISO: $ISO_DIR/$ISO"

if vm_exists "$OPNSENSE_ID"; then
  warn "VM $OPNSENSE_ID már létezik, nem hozom létre újra"
else
  log "VM $OPNSENSE_ID létrehozása (WAN=$WAN_BR net0, LAN=$LAN_BR net1 tag nélkül)"
  qm create "$OPNSENSE_ID" --name opnsense --memory 2048 --cores 2 --cpu host --ostype other \
    --net0 "virtio,bridge=$WAN_BR" --net1 "virtio,bridge=$LAN_BR" \
    --scsihw virtio-scsi-pci --scsi0 "$STORAGE:16" \
    --cdrom "local:iso/$ISO" --boot "order=scsi0;ide2" --onboot 1
fi
qm start "$OPNSENSE_ID" 2>/dev/null || true
ok "OPNsense VM fut. Következő lépések a konzolon:"
cat <<EOF
  1) login: installer / opnsense -> Install (UFS) -> disk -> root jelszó: $PASS -> Reboot
  2) utána ISO ki:   qm set $OPNSENSE_ID --ide2 none
  3) konzol menü 1) Assign: VLAN no, WAN=vtnet0, LAN=vtnet1
  4) konzol menü 2) WAN static $OPNSENSE_WAN_IP gw $TEMP_GW ; LAN $OPNSENSE_LAN_IP (+DHCP)
  5) Management VM (LAN_BR, tag nélkül) -> https://10.0.0.1 -> System > Configuration > Backups > Restore config.xml
  6) Management VM NIC -> tag 10
EOF
