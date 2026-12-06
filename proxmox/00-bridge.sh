#!/usr/bin/env bash
# Létrehozza a VLAN-aware LAN bridge-et (LAN_BR), ha még nincs.
source "$(dirname "$0")/lib.sh"
need_root

ip link show "$WAN_BR" >/dev/null 2>&1 || warn "$WAN_BR nem létezik – ellenőrizd, melyik bridge néz az R1 felé, és írd át a config.env-ben!"

if grep -q "^iface $LAN_BR" /etc/network/interfaces; then
  log "$LAN_BR már létezik"
  if ! grep -A8 "^iface $LAN_BR" /etc/network/interfaces | grep -q 'bridge-vlan-aware yes'; then
    warn "$LAN_BR nem VLAN-aware -> GUI: Node > System > Network > $LAN_BR > VLAN aware, majd Apply"
  fi
else
  log "$LAN_BR létrehozása (VLAN-aware, port nélkül)"
  cp /etc/network/interfaces "/etc/network/interfaces.bak.$(date +%s)"
  cat >> /etc/network/interfaces <<EOF

auto $LAN_BR
iface $LAN_BR inet manual
	bridge-ports none
	bridge-stp off
	bridge-fd 0
	bridge-vlan-aware yes
	bridge-vids 2-4094
EOF
  ifreload -a
fi
ip -d link show "$LAN_BR" | grep -q 'vlan_filtering 1' && ok "$LAN_BR VLAN-aware" || warn "$LAN_BR vlan_filtering nem 1"
