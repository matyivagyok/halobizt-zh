# F4 – Ansible master

[← F3 SSH](F3-ssh-bastion.md) · Következő: [F5 – Zabbix és Wazuh](F5-zabbix-wazuh.md)

**A feladat:**
- SSH-kulcs alapú hozzáférés a Server1, Server2 és Bastion gépekhez (ez az F3 1. lépésében készül el).
- Inventory: a két szerver a `webservers`, a Bastion az `accessservers` csoportban.
- Playbook: minden menedzselt gépre `htop` és `curl`, valamint egy `operator` user.
- A `webservers` csoportra Apache2, elindítva, automatikus indulással.
- Az `accessservers` csoportra `tmux`.
- Az inventory és a playbook maradjon elérhető az Ansible master gépen.

**Felelős: B.**

## 1. Ansible telepítése + fájlok a masterre – 2 perc

Proxmox shell (a `40-ssh-keys.sh` után):

```bash
proxmox/41-ansible-master.sh
```

Telepíti az `ansible` csomagot a CT 111-re, a repó `ansible/` könyvtárát átmásolja a **`/home/student/ansible`** alá, és lefuttat egy `ansible all -m ping`-et.

## 2. Playbookok futtatása

```bash
pct enter 111
su - student
cd ~/ansible
ansible all -m ping                 # 3x SUCCESS
ansible-playbook site.yml           # F4
ansible-playbook hardening.yml      # F3 (TCP wrappers + kulcs-only)
ansible-playbook monitoring.yml     # F5 agentek – miután a Zabbix és a Wazuh szerver fut
ansible-playbook site.yml           # 2. futás: changed=0 -> idempotens (bemutatáskor jól mutat)
```

## A fájlok

| Fájl | Tartalom |
|---|---|
| [`ansible.cfg`](../ansible/ansible.cfg) | inventory, `remote_user=student`, kulcs, `become=true`, nincs host key ellenőrzés |
| [`inventory.ini`](../ansible/inventory.ini) | `[webservers]` server1, server2 · `[accessservers]` bastion |
| [`group_vars/all.yml`](../ansible/group_vars/all.yml) | IP-k (bastion, ansible, zabbix, wazuh), verziók |
| [`site.yml`](../ansible/site.yml) | **F4**: htop+curl, operator user (mindenhol) · apache2 started+enabled (webservers) · tmux (accessservers) |
| [`hardening.yml`](../ansible/hardening.yml) | **F3**: kulcs-only SSH (mindenhol), TCP wrappers (webservers) |
| [`monitoring.yml`](../ansible/monitoring.yml) | **F5**: Zabbix agent és Wazuh agent (webservers) |

**Az `operator` buktató:** Debianon már létezik `operator` **csoport** (GID 37). Egy sima `user: name=operator` ezzel a hibával áll le: `useradd: group operator exists`. Ezért a `site.yml` előbb biztosítja a csoportot, és a usert `group: operator`-ral hozza létre.

## Kézi tartalék

Ha a `41-ansible-master.sh` elhasal:

```bash
pct enter 111
apt-get update && apt-get install -y ansible
su - student
mkdir -p ~/ansible && cd ~/ansible
# a fájlok tartalma: a repó ansible/ mappája (GitHubról nyers formában bemásolható), vagy:
curl -fsSL https://github.com/matyivagyok/halobizt-zh/archive/refs/heads/main.tar.gz | tar xz --strip-components=2 halobizt-zh-main/ansible
```

## Ellenőrzés

```bash
ansible webservers -m shell -a 'systemctl is-active apache2; systemctl is-enabled apache2'
ansible all -m shell -a 'id operator; command -v htop curl'
ansible accessservers -m shell -a 'command -v tmux'
curl -sI http://10.0.30.10 | head -1      # HTTP/1.1 200 OK
```

Automatikusan: `tests/verify.sh` → *04 Ansible* blokk.
