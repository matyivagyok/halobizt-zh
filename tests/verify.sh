#!/usr/bin/env bash
# ZH ellenőrzés az ANSIBLE MASTERRŐL, student userként (Proxmox root nem kell):
#   curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/tests/verify.sh | bash
# Amit innen nem lehet ellenőrizni (F2 nc tesztek, Teszt gép SSH), azt a végén kiírja kézi listaként.
set -uo pipefail
cd ~/ansible 2>/dev/null || { echo "Nincs ~/ansible – az Ansible masteren, student userként futtasd."; exit 1; }

PASS_N=0; FAIL_N=0
pass() { printf '\e[1;32mPASS\e[0m  %s\n' "$*"; PASS_N=$((PASS_N+1)); }
fail() { printf '\e[1;31mFAIL\e[0m  %s\n' "$*"; FAIL_N=$((FAIL_N+1)); }
t()  { local d=$1; shift; if "$@" >/dev/null 2>&1; then pass "$d"; else fail "$d"; fi; }
tn() { local d=$1; shift; if "$@" >/dev/null 2>&1; then fail "$d"; else pass "$d"; fi; }  # elvárt: NEM sikerül
a()  { ansible "$@" -o >/dev/null 2>&1; }

S1=10.0.30.10; S2=10.0.30.20; BA=10.0.40.10; ZB=10.0.20.10; WZ=10.0.20.20; TE=10.0.40.50

echo "== F1 Hálózat =="
t "saját IP 10.0.10.10"          sh -c "hostname -I | grep -qw 10.0.10.10"
t "gateway 10.0.10.1"            ping -c1 -W2 10.0.10.1
t "internet (1.1.1.1)"           ping -c1 -W2 1.1.1.1
t "DNS (archive.ubuntu.com)"      getent hosts archive.ubuntu.com
for ip in 10.0.20.1 10.0.30.1 10.0.40.1 $ZB $WZ $S1 $S2 $BA $TE; do
  t "elérhető: $ip"              ping -c1 -W2 "$ip"
done

echo "== F2 Tűzfal (ami innen mérhető) =="
t  "Ansible master -> Bastion:22 engedve"   nc -z -w3 $BA 22
t  "Ansible master -> Zabbix:80 engedve"    nc -z -w3 $ZB 80

echo "== F3 SSH és bastion =="
for ip in $S1 $S2 $BA; do
  out=$(ssh -o BatchMode=yes -o PubkeyAuthentication=no -o PreferredAuthentications=password,keyboard-interactive \
        -o ConnectTimeout=5 -o StrictHostKeyChecking=no student@$ip true 2>&1)
  if grep -q 'Permission denied (publickey)' <<< "$out"; then pass "$ip: jelszavas belépés tiltva"; else fail "$ip: jelszavas belépés tiltva ($out)"; fi
done
t "server1+2: hosts.allow (bastion+ansible)" a webservers -m shell -a "grep -q '$BA' /etc/hosts.allow && grep -q 10.0.10.10 /etc/hosts.allow"
t "server1+2: hosts.deny (ALL)"              a webservers -m shell -a "grep -q ALL /etc/hosts.deny"
t "menedzselt gépeken sudo (become)"         a all -b -m command -a "true"

echo "== F4 Ansible =="
t "inventory.ini + site.yml a masteren"      test -f inventory.ini -a -f site.yml
t "ansible all -m ping"                      a all -m ping
t "webservers csoport: server1, server2"     sh -c "ansible webservers --list-hosts | grep -q server1 && ansible webservers --list-hosts | grep -q server2"
t "accessservers csoport: bastion"           sh -c "ansible accessservers --list-hosts | grep -q bastion"
t "htop + curl mindenhol"                    a all -m shell -a "command -v htop && command -v curl"
t "operator user mindenhol"                  a all -m command -a "id operator"
t "apache2 active+enabled (webservers)"      a webservers -m shell -a "systemctl is-active apache2 && systemctl is-enabled apache2"
for ip in $S1 $S2; do t "HTTP 200: http://$ip" curl -fsI "http://$ip"; done
t "tmux (accessservers)"                     a accessservers -m shell -a "command -v tmux"

echo "== F5 Zabbix és Wazuh =="
t "Zabbix frontend: http://$ZB/zabbix/"      curl -fs -o /dev/null "http://$ZB/zabbix/"
t "Zabbix server port 10051"                 nc -z -w3 $ZB 10051
t "zabbix-agent active (webservers)"         a webservers -m shell -a "systemctl is-active zabbix-agent"
t "agent Server=10.0.20.10"                  a webservers -m shell -a "grep -q '^Server=10.0.20.10' /etc/zabbix/zabbix_agentd.conf"
t "Wazuh dashboard: https://$WZ"             curl -ks -o /dev/null "https://$WZ"
t "Wazuh agent port 1514"                    nc -z -w3 $WZ 1514
t "wazuh-agent active (webservers)"          a webservers -b -m shell -a "systemctl is-active wazuh-agent"
t "wazuh-agent kapcsolódott (webservers)"    a webservers -b -m shell -a "grep -q 'Connected to the server' /var/ossec/logs/ossec.log"

echo
printf 'Összesen: \e[1;32m%d PASS\e[0m, \e[1;31m%d FAIL\e[0m\n' "$PASS_N" "$FAIL_N"
cat <<'EOF'

Kézzel még (docs/90-ellenorzes.md):
  F2  nc párok: Zabbix<-Bastion :10000 TILTVA, Bastion<-Zabbix :10000 OK, Ansible<-Teszt :9000 TILTVA, Ansible<-Bastion :9000 OK
  F3  Teszten (student): ssh server1 / ssh server2 megy; ssh student@10.0.30.10 közvetlenül elutasítva
  F5  Zabbix UI: server1, server2 zöld ZBX · Wazuh dashboard: 2 Active agent
EOF
