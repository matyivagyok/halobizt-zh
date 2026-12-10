#!/usr/bin/env bash
# Golden LXC template előkészítése (Ubuntu 24.04 LXC). A golden CT KONZOLJÁBAN fut, rootként:
#   curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/lxc/golden-bootstrap.sh | bash
# Utána a GUI-ban: Shutdown -> More -> Convert to template -> Clone (docs/B-lxc-ssh-ansible.md)
set -euo pipefail
PASS=${PASS:-student}
export DEBIAN_FRONTEND=noninteractive

echo "[golden] csomagok"
apt-get update -q
apt-get install -y -q openssh-server sudo python3 python3-apt curl wget gnupg ca-certificates locales less
# nc: a feladat 'nc -lvp PORT' szintaxisát a netcat-traditional tudja (Ubuntun universe csomag)
if apt-get install -y -q netcat-traditional; then
  update-alternatives --set nc /bin/nc.traditional || true
else
  echo "[golden] FIGYELEM: netcat-traditional nem elérhető -> netcat-openbsd marad, ott: nc -lv PORT"
  apt-get install -y -q netcat-openbsd
fi
[ -f /etc/locale.gen ] && sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen en_US.UTF-8 >/dev/null 2>&1 || locale-gen >/dev/null
# TCP wrappers: az OpenSSH (Debian/Ubuntu patch) libwrap-pel van linkelve?
# (fájlonként: az sshd-session csak OpenSSH 9.8+-ban létezik; Ubuntu 24.04 = 9.6, ott nincs)
LIBWRAP=no
for b in /usr/sbin/sshd /usr/lib/openssh/sshd-session; do
  [ -x "$b" ] && ldd "$b" 2>/dev/null | grep -q libwrap && LIBWRAP=yes
done
if [ "$LIBWRAP" = yes ]; then
  echo "[golden] sshd libwrap: OK (hosts.allow/deny működni fog)"
else
  echo "[golden] FIGYELEM: az sshd nincs libwrap-pel linkelve -> a TCP wrappers nem fog szűrni!"
fi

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
# FONTOS: ssh.socket-et NEM szabad ide írni -> ordering cycle (basic.target), a boot 'initializing'-ben ragad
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
