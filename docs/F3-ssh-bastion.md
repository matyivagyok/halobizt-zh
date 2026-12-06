# F3 – SSH és bastion

[← F2 Tűzfal](F2-tuzfal.md) · Következő: [F4 – Ansible](F4-ansible.md)

**A feladat:**
- Server1 és Server2: SSH csak a Bastion és az Ansible master IP-címéről (TCP wrappers).
- A Bastion és a két szerver csak SSH-kulccsal engedjen belépést.
- A Teszt gépen SSH config: az `ssh server1` és `ssh server2` parancs a Bastionon át menjen (ProxyJump).
- A szükséges gépeken legyen `student` felhasználó, a menedzselt gépeken az Ansible számára sudo jog.

**Felelős: B.** Sorrend: **kulcsok → Ansible ping → TCP wrappers + kulcs-only**. A jelszót csak a legvégén tiltjuk.

## 1. Kulcsok, sudo, Teszt SSH config – 1 perc

Proxmox shell:

```bash
proxmox/40-ssh-keys.sh
```

A script lépései:

| Lépés | Hol |
|---|---|
| `ed25519` kulcspár a `student` usernek | Ansible master, Teszt |
| Mindkét publikus kulcs bekerül az `authorized_keys`-be | Server1, Server2, Bastion |
| `student ALL=(ALL) NOPASSWD:ALL` (`/etc/sudoers.d/student`) | Server1, Server2, Bastion |
| `~/.ssh/config` ProxyJump-pal (lent) | Teszt |
| Próba: `ssh server1 hostname` | Teszt |

A `student` user minden LXC-n megvan a golden template-ből.

**A Teszt `~/.ssh/config` fájlja:**

```
Host *
    StrictHostKeyChecking accept-new
    IdentityFile ~/.ssh/id_ed25519
    User student

Host bastion
    HostName 10.0.40.10

Host server1
    HostName 10.0.30.10
    ProxyJump bastion

Host server2
    HostName 10.0.30.20
    ProxyJump bastion
```

ProxyJump-nál a TCP kapcsolat a szerver felé a **Bastion IP-jéről** indul, ezért a TCP wrappers átengedi. A hitelesítés viszont a **Teszt kulcsával** történik, így a Teszt publikus kulcsának a Bastionon és mindkét szerveren is bent kell lennie.

## 2. TCP wrappers + kulcs-only SSH – Ansible playbookkal

Az [F4](F4-ansible.md) után, amikor az `ansible all -m ping` már kulccsal megy, az Ansible masteren:

```bash
ansible-playbook hardening.yml
```

| Mit csinál | Hol |
|---|---|
| `/etc/ssh/sshd_config.d/00-keyonly.conf`: `PasswordAuthentication no`, `KbdInteractiveAuthentication no`, `PubkeyAuthentication yes`, `PermitRootLogin prohibit-password` → `sshd -t` → ssh restart | Bastion, Server1, Server2 |
| `/etc/hosts.allow`: `sshd, sshd-session: 10.0.40.10, 10.0.10.10` | Server1, Server2 |
| `/etc/hosts.deny`: `sshd, sshd-session: ALL` | Server1, Server2 |
| Kiírja az effektív `sshd -T` beállításokat | mindhárom |

- **`00-` előtag:** az sshd az első talált értéket használja, így ez felülírja például az `50-cloud-init.conf`-ot.
- **`sshd-session`:** az OpenSSH 9.8+ ezen a démonnéven is ellenőriz. A Debian OpenSSH ma is tartalmazza a TCP wrappers patch-et.
- A `hosts.allow` és `hosts.deny` fájlokat az sshd minden kapcsolatnál újraolvassa, ezért nem kell restart.

## Kézi tartalék

```bash
# Server1, Server2 (rootként, pct enter 130 / 131)
echo "sshd, sshd-session: 10.0.40.10, 10.0.10.10" > /etc/hosts.allow
echo "sshd, sshd-session: ALL" > /etc/hosts.deny

# Bastion, Server1, Server2 – CSAK ha a kulcsos belépés már működik!
cat > /etc/ssh/sshd_config.d/00-keyonly.conf <<'EOF'
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin prohibit-password
EOF
sshd -t && systemctl restart ssh

# Kulcsok kézzel (Ansible masteren, student userként; jelszó: student)
ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
for h in 10.0.30.10 10.0.30.20 10.0.40.10; do ssh-copy-id student@$h; done
# Teszten, student userként, a fenti ~/.ssh/config után:
ssh-copy-id bastion && ssh-copy-id server1 && ssh-copy-id server2
```

Ha kizártad magad: `pct enter <VMID>` a Proxmox shellből mindig működik.

## Ellenőrzés

| Próba | Hol | Várt eredmény |
|---|---|---|
| `ssh server1 hostname` / `ssh server2 hostname` | Teszt (student) | jelszó nélkül kiírja a hostnevet |
| `ssh student@10.0.30.10` | Teszt (közvetlenül) | `kex_exchange_identification: ... Connection reset` (TCP wrappers) |
| `ssh -o PubkeyAuthentication=no student@10.0.40.10` | Teszt | `Permission denied (publickey)` |
| `sshd -T \| grep -i passwordauthentication` | Bastion, Server1, Server2 | `passwordauthentication no` |

Automatikusan: `tests/verify.sh` → *03 SSH és bastion* blokk.
