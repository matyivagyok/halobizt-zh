# B – LXC-k, SSH, Ansible (F3, F4)

[← 00 Közös](00-kozos.md) · Csak ezt a fájlt kövesd, felülről lefelé.

**A te dolgod:** golden LXC → 6 klón (Ansible, Zabbix, Server1, Server2, Bastion, Teszt) · SSH kulcsok, Teszt ProxyJump · Ansible: `site.yml`, `hardening.yml`, `monitoring.yml` · `verify.sh`.
**Te adod:** [JEL 2], [JEL 4]. **Te vársz:** [JEL 0] (a klónok hálózatához), [JEL 1] (internet), [JEL 3] (a `monitoring.yml`-hez).

**A feladatlap rád eső része:**
- **F3:** a Server1/2-re SSH csak a Bastion és az Ansible master IP-jéről (TCP wrappers). A Bastion és a szerverek csak kulccsal engednek be. A Teszten `ssh server1` / `ssh server2` a Bastionon át megy (ProxyJump). A student user és a sudo az Ansible-nek.
- **F4:** kulcsos hozzáférés, inventory (`webservers`: server1, server2 · `accessservers`: bastion). Mindenhova htop, curl és operator user. A webserversre apache2 (started+enabled), az accessserversre tmux. A fájlok maradjanak az Ansible masteren.

---

## 1. Ubuntu 24.04 CT template – 1 perc

Bal oldali fa → `local` → **CT Templates** → **Templates** → `ubuntu-24.04-standard` → **Download**

## 2. Golden CT – 2 perc

**Create CT**:

| Fül | Beállítás |
|---|---|
| General | CT ID **900**, Hostname `golden`, **Unprivileged ✓**, **Nesting ✓**, Password `student` |
| Template | `ubuntu-24.04-standard_…` |
| Disks | 8 GB |
| CPU | 2 |
| Memory | 1024 / swap 512 |
| Network | Bridge **`vmbr1`**, IPv4 **Static** `192.168.1.201/24`, Gateway `192.168.1.1` |
| DNS | `1.1.1.1` |
| Confirm | **Start after created ✓** |

## 3. Bootstrap a konzolon – 3 perc

CT 900 → **Console** (xterm.js) → `root` / `student` → illeszd be:

```bash
apt-get update && apt-get install -y curl && curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/lxc/golden-bootstrap.sh | bash
```

Akkor jó, ha a végén ezt írja ki: `[golden] KÉSZ`. Közben két sort is figyelj:
- `sshd libwrap: OK` – enélkül a TCP wrappers (F3) nem szűrne. Ha FIGYELMEZTETÉS jön, szólj.
- Ha a `netcat-traditional` nem elérhető, a `netcat-openbsd` marad. Ilyenkor az nc tesztekben a figyelés `nc -lv PORT` (`-p` nélkül), ezt mondd meg A-nak.

A script telepíti: openssh-server, sudo, python3(-apt), curl, wget, gnupg, locales, netcat-traditional (és `nc`-nek beállítja). Létrehozza a `student` usert (jelszó `student`, sudo NOPASSWD), beállítja, hogy minden klón első bootkor saját SSH host kulcsot kapjon, és kiüríti a machine-id-t.

<details><summary>Kézi tartalék</summary>

```bash
apt-get update && apt-get install -y openssh-server sudo python3 python3-apt curl wget gnupg netcat-traditional locales
update-alternatives --set nc /bin/nc.traditional
useradd -m -s /bin/bash student && echo 'student:student' | chpasswd
echo 'student ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/student && chmod 440 /etc/sudoers.d/student
rm -f /etc/ssh/ssh_host_* ; truncate -s0 /etc/machine-id
# a klónokon első belépéskor: ssh-keygen -A && systemctl restart ssh
```
</details>

## 4. Template – 1 perc

CT 900 → **Shutdown** → **More → Convert to template**

## 5. A 6 klón – 10 perc (a [JEL 0] után)

Gépenként:

1. Jobb klikk a **900**-on → **Clone**: **VM ID**, **Hostname**, Mode **Linked Clone** → Clone
2. Az új CT → **Network** → `eth0` → **Edit**: Bridge **`vmbr2`**, **VLAN Tag**, IPv4 **Static** + **Gateway** (a táblázat szerint)
3. **Resources → Memory** a táblázat szerint
4. **Options → Start at boot:** Yes → **Start**

| VMID | Hostname | VLAN Tag | IPv4/CIDR | Gateway | RAM |
|---|---|---|---|---|---|
| 111 | ansible | 10 | 10.0.10.10/24 | 10.0.10.1 | 1024 |
| 120 | zabbix | 20 | 10.0.20.10/24 | 10.0.20.1 | **3072** |
| 130 | server1 | 30 | 10.0.30.10/24 | 10.0.30.1 | 1024 |
| 131 | server2 | 30 | 10.0.30.20/24 | 10.0.30.1 | 1024 |
| 140 | bastion | 40 | 10.0.40.10/24 | 10.0.40.1 | 512 |
| 141 | teszt | 40 | **DHCP**, és a **MAC address** mezőbe: **`BC:24:11:40:00:50`** | – | 512 |

Ha a Linked Clone nem engedélyezett: **Full Clone**.

## 6. Klónok ellenőrzése (a [JEL 1] után) – 2 perc

Mind a 6 CT konzolján (`root` / `student`):

```bash
hostname -I; ping -c1 -W2 $(ip r | awk '/default/{print $3}'); ping -c1 -W2 1.1.1.1
```

A Tesztnek a **10.0.40.50** címet kell kapnia. Ha nem azt kapja: `reboot`, ha úgy sem, szólj A-nak (MAC-foglalás).

> **[JEL 2] → A, C:** „Mind a 6 LXC fut, van internet”

## 7. Kulcsok az Ansible masteren – 1 perc

Ansible (111) konzol → `su - student`:

```bash
ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519
for h in 10.0.30.10 10.0.30.20 10.0.40.10; do ssh-copy-id -o StrictHostKeyChecking=accept-new student@$h; done
ssh student@10.0.30.10 hostname
```

A jelszó 3× `student`. Az utolsó sornak jelszó nélkül kell kiírnia: `server1`.

## 8. Teszt: SSH config + kulcsok – 2 perc

Teszt (141) konzol → `su - student` → illeszd be egyben:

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
ssh server1 hostname
```

A jelszó minden kérésre `student`. Szerverenként kétszer is kérheti: a bastionhoz és a szerverhez.

Ez ugyanaz a felépítés, mint a kurzus [`bastion.pdf`](https://arato.inf.unideb.hu/bertok.csanad/bastion.pdf)-jében. ProxyJump-nál a TCP kapcsolat a **Bastion IP-jéről** indul, ezért a TCP wrappers átengedi. A Teszt kulcsa ezért kell a Bastionra és mindkét szerverre is.

## 9. Ansible + playbookok – 2 perc

Ansible (111) konzol, **rootként**:

```bash
apt-get update && apt-get install -y ansible
su - student
mkdir -p ~/ansible && cd ~/ansible
curl -fsSL https://github.com/matyivagyok/halobizt-zh/archive/refs/heads/main.tar.gz | tar xz --strip-components=2 halobizt-zh-main/ansible
ls
ansible all -m ping
```

Az `ls` kimenete: `ansible.cfg  extra  group_vars  hardening.yml  inventory.ini  monitoring.yml  site.yml`. Az `extra/` a korábbi ZH-k paraméteres playbookjait tartalmazza, lásd [95](95-korabbi-zh-k.md). A pingre 3× SUCCESS kell.

## 10. F4 – site.yml – 3 perc

```bash
ansible-playbook site.yml
```

A `failed=0` a jó eredmény. A playbook mindenhova telepíti a htop+curl-t és létrehozza az operator usert, a webserversre apache2-t tesz (started+enabled), az accessserversre tmux-ot.

> Ubuntun (és Debianon) már létezik `operator` **csoport** (GID 37), ezért a playbook `group: operator`-ral hozza létre a usert. Enélkül a `useradd: group operator exists` hibával állna le.

## 11. F3 – hardening.yml – 1 perc

Csak ha a 10. lépés `ansible ping`-je már kulccsal ment:

```bash
ansible-playbook hardening.yml
```

| Mit csinál | Hol |
|---|---|
| `sshd_config.d/00-keyonly.conf`: `PermitRootLogin no`, `PasswordAuthentication no`, `KbdInteractiveAuthentication no`, `PubkeyAuthentication yes` → `sshd -t` → restart | Bastion, Server1, Server2 |
| `/etc/hosts.allow`: `sshd, sshd-session: 10.0.40.10, 10.0.10.10` | Server1, Server2 |
| `/etc/hosts.deny`: `sshd, sshd-session: ALL` | Server1, Server2 |

A Teszten (student) ellenőrizd:

```bash
ssh server1 hostname                          # megy (ProxyJump)
ssh server2 hostname                          # megy
ssh student@10.0.30.10                        # Connection reset -> TCP wrappers OK
ssh -o PubkeyAuthentication=no bastion        # Permission denied (publickey) -> jelszó tiltva
```

<details><summary>Kézi tartalék (ha az Ansible nem megy)</summary>

```bash
# Server1, Server2 konzol (root)
echo "sshd, sshd-session: 10.0.40.10, 10.0.10.10" > /etc/hosts.allow
echo "sshd, sshd-session: ALL" > /etc/hosts.deny
# Bastion, Server1, Server2 konzol (root) – csak ha a kulcs már működik!
printf 'PubkeyAuthentication yes\nPasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin no\n' > /etc/ssh/sshd_config.d/00-keyonly.conf
mkdir -p /run/sshd && sshd -t && systemctl restart ssh
```
</details>

## 12. Várj a [JEL 3]-ra, aztán monitoring.yml – 3 perc

C jelzi, ha a Zabbix és a Wazuh szerver fut.

```bash
ansible-playbook monitoring.yml
```

A playbook a Server1/2-re telepíti a Zabbix agentet (`Server=10.0.20.10`, `Hostname=server1/2`) és a Wazuh agentet (`WAZUH_MANAGER=10.0.20.20`, automatikus regisztráció).

> **[JEL 4] → C:** „Agentek fent a Server1/2-n” (C ezután veszi fel kézzel a hostokat a Zabbixba)

## 13. Ellenőrzés – 2 perc

Ansible master, student:

```bash
cd ~/ansible
ansible-playbook site.yml        # 2. futás: changed=0 (idempotens)
curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/tests/verify.sh | bash
```

A FAIL sorokat javítsd, vagy szólj annak, akié a gép.

> **[JEL 5]:** „B kész” → közös ellenőrzés: [90 – Ellenőrzés](90-ellenorzes.md)

---

## Ha elakadsz

| Tünet | Megoldás |
|---|---|
| `sshd -t`: *Missing privilege separation directory: /run/sshd* | Ubuntu 24.04 socket-aktivált ssh: `mkdir -p /run/sshd` (a `hardening.yml` már csinálja) |
| `nc -lvp`: *cannot use -p and -l* | openbsd netcat van: `nc -lv PORT`, vagy `apt-get install -y netcat-traditional && update-alternatives --set nc /bin/nc.traditional` |
| A CT konzolja fekete, csak a kurzor villog | nyomj **Enter**-t; ha marad: CT → **Options → Console mode → `shell`** → Console újranyitása (root shell jelszó nélkül). Nézd meg az **Options → Features**-ben, hogy a `nesting=1` megvan-e. |
| `systemctl is-system-running` → `initializing` marad, fekete konzol | régi golden-bootstrap hibája (ordering cycle). A klón konzolján (Console mode: shell): `systemctl disable regen-ssh-hostkeys; ssh-keygen -A; reboot` |
| A golden CT nem éri el a netet | `ping 192.168.1.1`; jó bridge (az R1-é)? foglalt a .201? |
| A klónnak nincs gateway-e | jó VLAN tag? A [JEL 1] megvolt? (A OPNsense) |
| A Teszt nem kap IP-t / nem 10.0.40.50-et kap | előbb: `systemctl restart systemd-networkd; sleep 5; hostname -I` (ha a CT előbb indult, mint hogy A elkészült a DHCP-vel). Ha így sem: CT 141 → Network → MAC = `BC:24:11:40:00:50`? → `reboot` |
| Az `ssh-copy-id` a Tesztről a szerverre nem megy | előbb `ssh-copy-id bastion` |
| `ansible ping` UNREACHABLE | Ansible masterről `ssh student@10.0.30.10` – kér jelszót? → `ssh-copy-id` újra |
| Kizártad magad a hardening után | a cél konzolján (GUI, root): `rm /etc/ssh/sshd_config.d/00-keyonly.conf && systemctl restart ssh` → kulcs → `hardening.yml` újra |
| A `monitoring.yml` Wazuh lépése hibát ad | fut már a Wazuh szerver (C)? Verzió: `group_vars/all.yml` → `wazuh_agent_ver` |
| Egy LXC teljesen elromlott | Stop → More → Remove → újra Clone (5. lépés) → kulcsok (7–8) → playbookok újra |
