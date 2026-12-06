#!/usr/bin/env bash
# Ansible telepítése az Ansible masterre, és a repó ansible/ könyvtárának másolása
# a /home/student/ansible alá (ott kell maradnia a ZH végén is).
source "$(dirname "$0")/lib.sh"
need_root

log "ansible telepítése (CT $ANSIBLE_ID)"
pct exec "$ANSIBLE_ID" -- bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update -q && apt-get install -y -q ansible'

log "ansible/ másolása -> /home/student/ansible"
tar -C "$REPO_DIR" -czf - ansible | pct exec "$ANSIBLE_ID" -- tar -C /home/student -xzf -
pct exec "$ANSIBLE_ID" -- chown -R student:student /home/student/ansible

log "próba: ansible all -m ping"
pct exec "$ANSIBLE_ID" -- su - student -c 'cd ~/ansible && ansible all -m ping -o' \
  && ok "minden host elérhető" || warn "nem minden host válaszol"
cat <<EOF
Következő (az Ansible masteren, student userként):
  pct enter $ANSIBLE_ID ; su - student ; cd ~/ansible
  ansible-playbook site.yml         # 04
  ansible-playbook hardening.yml    # 03 (TCP wrappers + kulcs-only SSH)
  ansible-playbook monitoring.yml   # 05 agentek (miután a Zabbix/Wazuh szerver fut)
EOF
