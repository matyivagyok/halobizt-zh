# 95 – Kurzusanyag és korábbi ZH-k

[← 00 Közös](00-kozos.md)

> **Tartalék oldal.** A ZH 1:1 a [feladatlap](feladat.png) lesz, változtatás nélkül, ezért erre elvileg nincs szükség. Csak akkor nyisd meg, ha a helyszínen mégis eltér valami.

Ez az oldal két dolgot gyűjt össze. Egyrészt az oktató 2026-ban módosított, a ZH szempontjából releváns fájljait (<https://arato.inf.unideb.hu/bertok.csanad/>), és hogy mit vettünk át belőlük. Másrészt a tavaszi ZH-k mintáit, és hogy egy-egy eltérésnél mit kell gyorsan átírni.

## A kurzus 2026-os, releváns fájljai

| Fájl | Dátum | Tartalom | Hol használjuk |
|---|---|---|---|
| [`test6.svg`](https://arato.inf.unideb.hu/bertok.csanad/test6.svg) | 2026-12-03 | **a gyakorló ZH** (ez a repó alapja) | [`feladat.png`](feladat.png) |
| [`bastion.pdf`](https://arato.inf.unideb.hu/bertok.csanad/bastion.pdf) | 2026-10-08 | bastion: kulcspárok, userek, `authorized_keys`, `hosts.allow` → `sshd: <BASTION IP>`, `hosts.deny` → `sshd: ALL`, `~/.ssh/config` ProxyJump, `PermitRootLogin no` / `PasswordAuthentication no` / `PubkeyAuthentication yes` | B 7–11, `hardening.yml` |
| [`zabbix.txt`](https://arato.inf.unideb.hu/bertok.csanad/zabbix.txt) | 2026-01-15 | Zabbix 7.0 szerver, **Ubuntu 24.04**, MySQL, Apache | `lxc/zabbix-server.sh` (ugyanez automatizálva) |
| [`zabbix_agent.txt`](https://arato.inf.unideb.hu/bertok.csanad/zabbix_agent.txt) | 2026-01-15 | Zabbix 7.0 agent, Ubuntu 24.04. **A `Server=` beállítása hiányzik belőle!** | `monitoring.yml` (beállítja a `Server=`-t is) |
| [`halozat_rendszerbizt.png`](https://arato.inf.unideb.hu/bertok.csanad/halozat_rendszerbizt.png) | 2026-02-16 | alapállapot: a Management VM-et mindig ahhoz a bridge-hez és VLAN-hoz kell kötni, ahol dolgozunk. A student accountnak **saját bridge-e** van (lásd a bridge kommentjét). VLAN-elnevezés: VLAN ID = a 3. oktett, a gateway `.1`. | A 1, A 6/12 |
| [`2026_2_1.png`](https://arato.inf.unideb.hu/bertok.csanad/2026_2_1.png), [`_2`](https://arato.inf.unideb.hu/bertok.csanad/2026_2_2.png), [`_3`](https://arato.inf.unideb.hu/bertok.csanad/2026_2_3.png) | 2026-04-30 … 06-15 | tavaszi ZH-változatok | lent: eltérések |

Nem releváns a ZH-hoz: `devsecops/`, `Dockerfile*`, `gitlab-ci.yml`, `haproxy.cfg` (DevSecOps/Grafana feladatok), `creds.txt`, `rce.txt`, `he.txt` (etikus hackelés), `test_crypto.pdf`, `itbizt*.pdf`. A `tuzfal.zip`-et (2026-04-27, 22 MB) nem néztük meg.

## Ami minden korábbi ZH-ban közös volt

R1 és R2 router (OPNsense), VLAN-ok, Ansible szerver + kliens(ek), Zabbix szerver + kliens, Bastion TCP wrapperrel, egyes változatokban Wazuh Dockerben. A VLAN-ok között kifejezett tűzfalszabályok vannak, és **minden gépről elérhető az internet**. Ugyanazok az építőkockák, mint a gyakorlóban, csak más összeállításban.

## Tipikus eltérések és a gyors átírás

| Elem | Gyakorló (test6) | Korábbi ZH-k | Mit kell átírni |
|---|---|---|---|
| **IP-séma** | fix `10.0.X.0/24` | `10.[studentszám].[VLAN].x/24` (R1 alatt), `20.[studentszám].[VLAN].x/24` (R2 alatt) | B táblázat (klónok), `ansible/inventory.ini`, `ansible/group_vars/all.yml`, A 4/8/9/11 IP-k, a `verify.sh` IP-változói |
| **Címkiosztás** | statikus IP a CT-ben | „DHCP-vel kapja, **MAC cím alapján** statikusan” | CT → Network: IPv4 **DHCP**; A: Dnsmasq → **Hosts** minden gépre (MAC → IP), lásd lent |
| **DHCP tartomány** | .150–.200 | .100–.200 | A 9/2 |
| **Routerek** | csak R2 | R1-et és R2-t is mi állítjuk be. Az R2 WAN DHCP-t kap az R1-től, foglalással (pl. `.0.10`). | R1-en ugyanaz a VLAN/DHCP/szabály lépéssor, plusz egy Hosts bejegyzés az R2 WAN MAC-jére |
| **Tűzfal** | 2 tiltás, minden más engedve | „két VLAN között **csak** SSH és Zabbix (vagy Wazuh) forgalom, minden más tiltott”, illetve „egyik irányban csak egy porton” | lásd lent: *engedő + tiltó + internet* minta |
| **Bastion** | TCP wrappers a szervereken | 3 gép egy VLAN-ban; lánc: PC `root` → Bastion `tunnel` → Inside `sysadmin`, **config fájlban** | `~/.ssh/config`: `Host bastion` + `User tunnel`; `Host inside` + `User sysadmin` + `ProxyJump bastion`; userek és kulcsok |
| **Ansible** | csomagok, operator user, apache, tmux | „`ansible` user nevében fusson”; user létrehozása paraméteres jelszóval; kulcs másolása paraméterből; csomag telepítése/törlése paraméterből | kész playbookok: [`ansible/extra/`](../ansible/extra/) (lent) |
| **Zabbix hostok** | kézi felvétel | **Discovery rule + discovery action** (template: *Linux by Zabbix agent*) | lásd lent |
| **RAM** | – | Zabbix 3–4 GB, Ansible szerver 2 GB, kliensek 1 GB | CT → Resources |

### Tűzfal: „VLAN50 és VLAN60 között csak SSH és Zabbix”

Előbb egy alias: Firewall → Aliases → **+** `PRIVATE` (Network): `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`. Utána a **VLAN50** interfészen, ebben a sorrendben:

| # | Action | Protocol | Source | Destination | Port |
|---|---|---|---|---|---|
| 1 | Pass | TCP | VLAN50 net | VLAN60 net | 22 |
| 2 | Pass | TCP | VLAN50 net | VLAN60 net | 10050–10051 (Wazuh: 1514, 1515, 55000) |
| 3 | Block | any | VLAN50 net | VLAN60 net | – |
| 4 | Block | any | VLAN50 net | `PRIVATE` | – (ha minden más VLAN felé is tiltott) |
| 5 | Pass | any | VLAN50 net | any | – (internet) |

Ugyanez tükrözve a VLAN60-on. A Zabbix agent a 10050-et figyeli (a szerver kérdezi), az aktív ellenőrzés a 10051-re megy (az agent szól a szervernek).

### DHCP MAC-alapú foglalással

1. CT → Network → `eth0`: IPv4 **DHCP**, a **MAC address** mezőt jegyezd fel (vagy adj meg egy sajátot, pl. `BC:24:11:XX:YY:ZZ`).
2. OPNsense: Services → Dnsmasq → **Hosts** → **+**: Host, IP, Hardware address (gépenként) → Apply.
3. CT: `reboot`, ellenőrzés: `hostname -I`.

### Zabbix discovery rule + action

1. **Data collection → Discovery → Create discovery rule:** Name `LAN`, IP range `10.x.y.1-254`, Update interval `1m`, Checks: **Zabbix agent**, port `10050`, key `system.uname` → Add.
2. **Alerts → Actions → Discovery actions → Create action:** Conditions: *Discovery rule* = `LAN`, *Discovery status* = `Up`, *Service type* = `Zabbix agent`. Operations: **Add host**, **Link template** *Linux by Zabbix agent*, **Add to host group** *Linux servers* → Add.
3. Az agentekben a `Server=` sor tartalmazza a Zabbix szerver IP-jét (a `monitoring.yml` ezt beállítja).

### Paraméteres Ansible playbookok (`ansible/extra/`)

A `~/ansible`-ba a [B 9](B-lxc-ssh-ansible.md) lépés ezeket is letölti:

```bash
ansible-playbook extra/user.yml    -e user=judit -e jelszo=alma          # user + jelszó + sudo
ansible-playbook extra/authkey.yml -e user=judit                         # /home/judit/.ssh/id_ed25519.pub -> kliens authorized_keys (létrehoz/hozzáfűz)
ansible-playbook extra/pkg.yml     -e csomag=htop -e allapot=absent      # apt update + present/absent
# csak egy csoportra: ... -l webservers
```
