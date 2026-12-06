#!/usr/bin/env bash
# A teljes ZH ellenőrzése a Proxmox hostról (pct exec). Nem módosít semmit,
# csak ideiglenes nc listenereket indít. Kimenet: PASS/FAIL soronként.
source "$(dirname "$0")/../proxmox/lib.sh"
need_root

PASS_N=0; FAIL_N=0
pass() { printf '\e[1;32mPASS\e[0m  %s\n' "$*"; PASS_N=$((PASS_N+1)); }
fail() { printf '\e[1;31mFAIL\e[0m  %s\n' "$*"; FAIL_N=$((FAIL_N+1)); }
t()    { local d=$1; shift; if "$@" >/dev/null 2>&1; then pass "$d"; else fail "$d"; fi; }
tn()   { local d=$1; shift; if "$@" >/dev/null 2>&1; then fail "$d"; else pass "$d"; fi; }   # elvárt: NEM sikerül
asst() { pct exec "$1" -- su - student -c "$2"; }

ipof() { awk -v n="$1" '$2==n{print $4}' <<< "$LXCS"; }
S1=$(ipof server1); S2=$(ipof server2); BA=$(ipof bastion); AN=$(ipof ansible); ZB=$(ipof zabbix)
WZ=${WAZUH_IP%/*}

# nc teszt: listener a $1 CT-n a $2 porton, kliens a $3 CT-ről a $4 IP-re
nc_try() {
  local srv=$1 port=$2 cli=$3 ip=$4 rc
  pct exec "$srv" -- timeout 8 nc -lp "$port" >/dev/null 2>&1 &
  sleep 1
  pct exec "$cli" -- nc -z -w3 "$ip" "$port"; rc=$?
  wait 2>/dev/null || true
  return $rc
}

echo "== 01 Hálózat =="
check_net() {
  local id=$1 name=$2 vlan=$3 ip=$4
  t "$name: gateway 10.0.$vlan.1" pct exec "$id" -- ping -c1 -W2 "10.0.$vlan.1"
  t "$name: internet (1.1.1.1)"   pct exec "$id" -- ping -c1 -W2 1.1.1.1
  if [ "$ip" = dhcp ]; then
    t "$name: DHCP cím a 10.0.$vlan.0/24-ből" bash -c "pct exec $id -- hostname -I | grep -q '10\.0\.$vlan\.'"
  else
    t "$name: fix IP $ip" bash -c "pct exec $id -- hostname -I | grep -qw '$ip'"
  fi
}
each_lxc check_net
t "Teszt foglalt címe $TESZT_IP" bash -c "pct exec $TESZT_ID -- hostname -I | grep -qw '$TESZT_IP'"
t "Wazuh VM elérhető ($WZ)" pct exec "$ZABBIX_ID" -- ping -c1 -W2 "$WZ"

echo "== 02 Tűzfal =="
tn "VLAN40 -> VLAN20 TCP 10000 TILTVA (bastion -> zabbix)" nc_try "$ZABBIX_ID" 10000 "$BASTION_ID" "$ZB"
t  "VLAN20 -> VLAN40 TCP 10000 engedve (zabbix -> bastion)" nc_try "$BASTION_ID" 10000 "$ZABBIX_ID" "$BA"
tn "Teszt -> Ansible TCP 9000 TILTVA"                       nc_try "$ANSIBLE_ID" 9000 "$TESZT_ID" "$AN"
t  "Bastion -> Ansible TCP 9000 engedve"                    nc_try "$ANSIBLE_ID" 9000 "$BASTION_ID" "$AN"

echo "== 03 SSH és bastion =="
t  "Teszt: ssh server1 (ProxyJump)" asst "$TESZT_ID" 'ssh -o BatchMode=yes -o ConnectTimeout=5 server1 hostname'
t  "Teszt: ssh server2 (ProxyJump)" asst "$TESZT_ID" 'ssh -o BatchMode=yes -o ConnectTimeout=5 server2 hostname'
tn "Teszt -> server1 közvetlenül TILTVA (TCP wrappers)" asst "$TESZT_ID" "ssh -o BatchMode=yes -o ConnectTimeout=5 student@$S1 true"
t  "Bastion -> server1:22 TCP engedve" pct exec "$BASTION_ID" -- nc -z -w3 "$S1" 22
for id in "$SERVER1_ID" "$SERVER2_ID" "$BASTION_ID"; do
  t "CT $id: PasswordAuthentication no" bash -c "pct exec $id -- sshd -T | grep -qi '^passwordauthentication no'"
  t "CT $id: student sudo" pct exec "$id" -- sudo -l -U student
done
for id in "$SERVER1_ID" "$SERVER2_ID"; do
  t "CT $id: hosts.allow / hosts.deny" bash -c "pct exec $id -- grep -q '$BA' /etc/hosts.allow && pct exec $id -- grep -q ALL /etc/hosts.deny"
done

echo "== 04 Ansible =="
t "inventory + playbookok a masteren" pct exec "$ANSIBLE_ID" -- test -f /home/student/ansible/inventory.ini -a -f /home/student/ansible/site.yml
t "ansible all -m ping" asst "$ANSIBLE_ID" 'cd ~/ansible && ansible all -m ping'
for ip in "$S1" "$S2"; do
  t "Apache válaszol: http://$ip" pct exec "$ANSIBLE_ID" -- curl -fsI "http://$ip"
done
for id in "$SERVER1_ID" "$SERVER2_ID"; do
  t "CT $id: apache2 enabled" pct exec "$id" -- systemctl is-enabled apache2
done
for id in "$SERVER1_ID" "$SERVER2_ID" "$BASTION_ID"; do
  t "CT $id: htop, curl, operator user" bash -c "pct exec $id -- sh -c 'command -v htop && command -v curl && id operator'"
done
t "Bastion: tmux" pct exec "$BASTION_ID" -- sh -c 'command -v tmux'

echo "== 05 Zabbix és Wazuh =="
t "zabbix-server fut" pct exec "$ZABBIX_ID" -- systemctl is-active zabbix-server
t "Zabbix frontend válaszol" pct exec "$ZABBIX_ID" -- curl -fs -o /dev/null http://127.0.0.1/zabbix/
for ip in "$S1" "$S2"; do
  t "zabbix agent.ping $ip" bash -c "pct exec $ZABBIX_ID -- zabbix_get -s $ip -k agent.ping | grep -qx 1"
done
t "Wazuh dashboard válaszol (https://$WZ)" pct exec "$ZABBIX_ID" -- curl -ks -o /dev/null "https://$WZ"
for id in "$SERVER1_ID" "$SERVER2_ID"; do
  t "CT $id: wazuh-agent aktív" pct exec "$id" -- systemctl is-active wazuh-agent
  t "CT $id: wazuh-agent kapcsolódott" pct exec "$id" -- grep -q 'Connected to the server' /var/ossec/logs/ossec.log
done

echo
printf 'Összesen: \e[1;32m%d PASS\e[0m, \e[1;31m%d FAIL\e[0m\n' "$PASS_N" "$FAIL_N"
echo "Kézzel ellenőrizd még: Zabbix UI-ban server1/server2 zöld ZBX; Wazuh dashboardon 2 Active agent."
