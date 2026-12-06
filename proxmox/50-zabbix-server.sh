#!/usr/bin/env bash
# Lefuttatja a lxc/zabbix-server.sh-t a Zabbix LXC-ben.
source "$(dirname "$0")/lib.sh"
need_root
wait_ct_net "$ZABBIX_ID" || die "a Zabbix CT nem éri el az internetet"
pct exec "$ZABBIX_ID" -- env PASS="$PASS" ZABBIX_VER="$ZABBIX_VER" bash -s < "$REPO_DIR/lxc/zabbix-server.sh"
