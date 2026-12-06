#!/usr/bin/env bash
# SSH kulcsok jelszógépelés nélkül, a Proxmox hostról (pct exec):
#  - kulcspár az Ansible masteren és a Teszten (student)
#  - mindkét publikus kulcs a Server1/Server2/Bastion student authorized_keys-ébe
#  - sudo NOPASSWD a menedzselt gépeken (Ansible become)
#  - Teszt ~/.ssh/config ProxyJump-pal
# A TCP wrappers + kulcs-only SSH-t az Ansible hardening.yml csinálja (03-as feladat).
source "$(dirname "$0")/lib.sh"
need_root

for id in "$ANSIBLE_ID" "$TESZT_ID"; do
  pct exec "$id" -- su - student -c \
    'test -f ~/.ssh/id_ed25519 || ssh-keygen -q -t ed25519 -N "" -f ~/.ssh/id_ed25519'
done
AK=$(pct exec "$ANSIBLE_ID" -- cat /home/student/.ssh/id_ed25519.pub)
TK=$(pct exec "$TESZT_ID" -- cat /home/student/.ssh/id_ed25519.pub)
ok "kulcsok: ansible + teszt"

for id in "$SERVER1_ID" "$SERVER2_ID" "$BASTION_ID"; do
  pct exec "$id" -- env AK="$AK" TK="$TK" bash -s <<'EOF'
set -euo pipefail
install -d -m 700 -o student -g student /home/student/.ssh
f=/home/student/.ssh/authorized_keys
touch "$f"
for k in "$AK" "$TK"; do grep -qxF "$k" "$f" || echo "$k" >> "$f"; done
chown student:student "$f"; chmod 600 "$f"
echo 'student ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/student
chmod 440 /etc/sudoers.d/student
visudo -cf /etc/sudoers.d/student >/dev/null
EOF
  ok "CT $id: authorized_keys + sudo"
done

S1=$(awk -v n=server1 '$2==n{print $4}' <<< "$LXCS")
S2=$(awk -v n=server2 '$2==n{print $4}' <<< "$LXCS")
BA=$(awk -v n=bastion '$2==n{print $4}' <<< "$LXCS")
pct exec "$TESZT_ID" -- su - student -c "cat > ~/.ssh/config <<EOF
Host *
    StrictHostKeyChecking accept-new
    IdentityFile ~/.ssh/id_ed25519
    User student

Host bastion
    HostName $BA

Host server1
    HostName $S1
    ProxyJump bastion

Host server2
    HostName $S2
    ProxyJump bastion
EOF
chmod 600 ~/.ssh/config"
ok "Teszt ~/.ssh/config kész"

log "próba: Teszt -> server1 ProxyJump-pal"
pct exec "$TESZT_ID" -- su - student -c 'ssh -o BatchMode=yes server1 hostname' \
  && ok "ssh server1 működik" || warn "ssh server1 nem ment – hálózat/kulcs?"
