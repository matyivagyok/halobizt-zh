# F3 – SSH és bastion

[← F2 Tűzfal](F2-tuzfal.md) · Következő: [F4 – Ansible](F4-ansible.md)

**A feladat:**
- Server1 és Server2: SSH csak a Bastion és az Ansible master IP-címéről (TCP wrappers).
- A Bastion és a két szerver csak SSH-kulccsal engedjen belépést.
- A Teszt gépen SSH config: az `ssh server1` és `ssh server2` parancs a Bastionon át menjen (ProxyJump).
- A szükséges gépeken legyen `student` felhasználó, a menedzselt gépeken az Ansible számára sudo jog.

**Felelős: B.**

**Sorrend:** kulcsok → Ansible ping → TCP wrappers + kulcs-only. A jelszót csak a legvégén tiltjuk.

A `student` user (jelszó `student`) és a sudo jog a golden template-ből már minden LXC-n megvan ([10 / 3](10-proxmox-alap.md)).

## 1. Kulcsok az Ansible masteren – 1 perc

Ansible master (111) konzol → `root` / `student` → `su - student`:

```bash
ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
for h in 10.0.30.10 10.0.30.20 10.0.40.10; do ssh-copy-id -o StrictHostKeyChecking=accept-new student@$h; done
# 3x jelszó: student
ssh student@10.0.30.10 hostname        # jelszó nélkül kell kiírnia: server1
```

## 2. Teszt: SSH config + kulcsok – 2 perc

Teszt (141) konzol → `root` / `student` → `su - student`, majd illeszd be egyben:

```bash
ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
cat > ~/.ssh/config <<'EOF'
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
EOF
chmod 600 ~/.ssh/config
ssh-copy-id bastion
ssh-copy-id server1
ssh-copy-id server2
```

A jelszó minden kérésre `student`. A `server1`/`server2` másolásakor kétszer kérheti: egyszer a bastionhoz, egyszer a szerverhez.

ProxyJump-nál a TCP kapcsolat a szerver felé a **Bastion IP-jéről** indul, ezért a TCP wrappers átengedi. A hitelesítés viszont a **Teszt kulcsával** történik, így a Teszt publikus kulcsának a Bastionon és mindkét szerveren is bent kell lennie. Ezt csinálja a fenti `ssh-copy-id`, ami a configon keresztül szintén a bastionon át megy.

## 3. TCP wrappers + kulcs-only SSH – Ansible playbookkal

Az [F4](F4-ansible.md) után, amikor az `ansible all -m ping` már kulccsal megy, az Ansible masteren (student, `~/ansible`):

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

## Kézi tartalék (ha az Ansible nem megy)

```bash
# Server1, Server2 konzol (root)
echo "sshd, sshd-session: 10.0.40.10, 10.0.10.10" > /etc/hosts.allow
echo "sshd, sshd-session: ALL" > /etc/hosts.deny

# Bastion, Server1, Server2 konzol (root) – CSAK ha a kulcsos belépés már működik!
cat > /etc/ssh/sshd_config.d/00-keyonly.conf <<'EOF'
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin prohibit-password
EOF
sshd -t && systemctl restart ssh
```

Ha kizártad magad: a Proxmox GUI konzolja (`root` / `student`) mindig működik, mert nem SSH-n megy.

## Ellenőrzés

| Próba | Hol | Várt eredmény |
|---|---|---|
| `ssh server1 hostname` / `ssh server2 hostname` | Teszt (student) | jelszó nélkül kiírja a hostnevet |
| `ssh student@10.0.30.10` | Teszt (közvetlenül) | `kex_exchange_identification: ... Connection reset` (TCP wrappers) |
| `ssh -o PubkeyAuthentication=no bastion` | Teszt | `Permission denied (publickey)` |
| `sshd -T \| grep -i passwordauthentication` | Bastion, Server1, Server2 | `passwordauthentication no` |

Az Ansible masterről a `verify.sh` *F3* blokkja is ellenőrzi (jelszó tiltva, `hosts.allow`/`hosts.deny`, sudo).
