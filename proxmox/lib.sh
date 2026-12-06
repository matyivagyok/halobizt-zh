# shellcheck shell=bash
# Közös segédfüggvények a Proxmox-scriptekhez. Használat: source "$(dirname "$0")/lib.sh"
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../config.env
source "$REPO_DIR/config.env"

log()  { printf '\e[1;34m[%s]\e[0m %s\n' "$(date +%H:%M:%S)" "$*"; }
ok()   { printf '\e[1;32m[ OK ]\e[0m %s\n' "$*"; }
warn() { printf '\e[1;33m[WARN]\e[0m %s\n' "$*"; }
die()  { printf '\e[1;31m[FAIL]\e[0m %s\n' "$*"; exit 1; }

need_root() { [ "$(id -u)" -eq 0 ] || die "rootként futtasd a Proxmox hoston"; }

vm_exists() { qm status "$1" >/dev/null 2>&1; }
ct_exists() { pct status "$1" >/dev/null 2>&1; }

# Megvárja, amíg a konténerben működik a hálózat: wait_ct_net <id> [cél] [próbák]
wait_ct_net() {
  local id=$1 target=${2:-1.1.1.1} tries=${3:-30}
  for _ in $(seq 1 "$tries"); do
    if pct exec "$id" -- ping -c1 -W2 "$target" >/dev/null 2>&1; then return 0; fi
    sleep 2
  done
  return 1
}

# A config.env LXCS tábla soraira hívja meg a callbacket: cb id name vlan ip ram
each_lxc() {
  local cb=$1 id name vlan ip ram
  while read -r id name vlan ip ram; do
    [ -z "${id:-}" ] && continue
    "$cb" "$id" "$name" "$vlan" "$ip" "$ram"
  done <<< "$LXCS"
}
