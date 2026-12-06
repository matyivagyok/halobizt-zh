#!/usr/bin/env bash
# Golden LXC template előkészítése. A golden CT KONZOLJÁBAN fut, rootként:
#   curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/lxc/golden-bootstrap.sh | bash
# Utána a GUI-ban: Shutdown -> More -> Convert to template -> Clone (docs/B-lxc-ssh-ansible.md)
set -euo pipefail
PASS=${PASS:-student}
export DEBIAN_FRONTEND=noninteractive

echo "[golden] csomagok"
apt-get update -q
apt-get install -y -q openssh-server sudo python3 python3-apt curl wget gnupg ca-certificates \
  netcat-traditional locales libwrap0 less
sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen && locale-gen >/dev/null

echo "[golden] student user + sudo (az Ansible menedzselt gépeken kell; a klónok öröklik)"
id student >/dev/null 2>&1 || useradd -m -s /bin/bash student
echo "student:$PASS" | chpasswd
echo 'student ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/student
chmod 440 /etc/sudoers.d/student
visudo -cf /etc/sudoers.d/student >/dev/null

echo "[golden] klónonként egyedi SSH host kulcs (első bootkor generálódik)"
cat > /etc/systemd/system/regen-ssh-hostkeys.service <<'UNIT'
[Unit]
Description=Regenerate SSH host keys on first boot
Before=ssh.service
ConditionPathExists=!/etc/ssh/ssh_host_ed25519_key
[Service]
Type=oneshot
ExecStart=/usr/bin/ssh-keygen -A
[Install]
WantedBy=multi-user.target
UNIT
systemctl enable regen-ssh-hostkeys.service

echo "[golden] takarítás"
rm -f /etc/ssh/ssh_host_*
truncate -s0 /etc/machine-id
apt-get clean
rm -f /root/.bash_history

echo "[golden] KÉSZ. Most a GUI-ban: Shutdown -> More -> Convert to template"
