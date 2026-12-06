#!/usr/bin/env bash
# A golden template-ből létrehozza a 6 LXC-t a végleges VLAN-jukban, és elindítja őket.
source "$(dirname "$0")/lib.sh"
need_root

pct config "$GOLDEN_ID" 2>/dev/null | grep -q '^template: 1' || die "CT $GOLDEN_ID nem template (előbb: 10-golden-lxc.sh)"

clone_one() {
  local id=$1 name=$2 vlan=$3 ip=$4 ram=$5 ipcfg mac=""
  if ct_exists "$id"; then warn "CT $id ($name) már létezik, kihagyom"; return; fi
  if [ "$ip" = dhcp ]; then ipcfg="ip=dhcp"; else ipcfg="ip=$ip/24,gw=10.0.$vlan.1"; fi
  [ "$name" = teszt ] && mac=",hwaddr=$TESZT_MAC"
  log "CT $id $name -> VLAN $vlan ($ip)"
  pct clone "$GOLDEN_ID" "$id" --hostname "$name" --full "$CLONE_FULL" >/dev/null
  pct set "$id" --memory "$ram" --cores 1 --onboot 1 --nameserver "$LXC_DNS" \
    --net0 "name=eth0,bridge=$LAN_BR,tag=$vlan,$ipcfg$mac"
  pct start "$id"
}
each_lxc clone_one

log "hálózat ellenőrzése (gateway + internet) – ehhez az OPNsense-nek már futnia kell"
check_one() {
  local id=$1 name=$2 vlan=$3
  if wait_ct_net "$id" "10.0.$vlan.1" 5 && pct exec "$id" -- ping -c1 -W2 1.1.1.1 >/dev/null 2>&1; then
    ok "$name: gw + internet OK ($(pct exec "$id" -- hostname -I))"
  else
    warn "$name: nincs gw/internet – OPNsense VLAN/DHCP/szabály?"
  fi
}
each_lxc check_one
