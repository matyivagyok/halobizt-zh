#!/usr/bin/env bash
# Átrakja a futó Wazuh VM NIC-jét a végleges VLAN-ba (újraindítás nélkül).
# UTÁNA a VM konzolján:  sudo bash /root/wazuh-netswitch.sh   (a wazuh-docker.sh tette oda)
source "$(dirname "$0")/lib.sh"
need_root

vm_exists "$WAZUH_ID" || die "VM $WAZUH_ID nem létezik"
log "net0 -> $LAN_BR tag $WAZUH_VLAN (élőben)"
qm set "$WAZUH_ID" --net0 "virtio,bridge=$LAN_BR,tag=$WAZUH_VLAN" \
  --ipconfig0 "ip=$WAZUH_IP,gw=$WAZUH_GW" --nameserver "$LXC_DNS" >/dev/null
ok "kész. Most a VM konzolján: sudo bash /root/wazuh-netswitch.sh"
