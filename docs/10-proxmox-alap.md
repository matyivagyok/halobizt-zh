# 10 – Proxmox alap (GUI): bridge, golden template, klónok, Wazuh VM

[← 00 Előkészítés](00-elokeszites.md) · Következő: [F1 – OPNsense és hálózat](F1-opnsense-halozat.md)

Minden lépés a **Proxmox webes felületén** megy, root és shell nélkül.

## Gépek

Az azonos színű kártyák egy VLAN-ba kerülnek: kék = 10, zöld = 20, lila = 30, narancs = 40.

| Gép | VMID | Bridge / VLAN | IP / GW | Típus | RAM |
|---|---|---|---|---|---|
| R2 OPNsense | 100 | net0: vmbr1 (WAN) · net1: vmbr2 tag nélkül (LAN/trunk) | 192.168.1.50 · 10.0.0.1 + 10.0.X.1 | VM, **az R1 klónja** ([F1](F1-opnsense-halozat.md)) | mint az R1 |
| Ansible master | 111 | vmbr2, tag 10 | 10.0.10.10/24, gw 10.0.10.1 | LXC | 1 GB |
| Management VM | (biztosított) | vmbr2, tag 10 | DHCP | VM | – |
| Zabbix Server | 120 | vmbr2, tag 20 | 10.0.20.10/24, gw 10.0.20.1 | LXC | 2 GB |
| Wazuh Server | 121 | vmbr2, tag 20 (eleinte vmbr1) | 10.0.20.20/24, gw 10.0.20.1 (eleinte 192.168.1.202) | VM + Docker | 8 GB, 4 vCPU, 50 GB |
| Server1 | 130 | vmbr2, tag 30 | 10.0.30.10/24, gw 10.0.30.1 | LXC | 1 GB |
| Server2 | 131 | vmbr2, tag 30 | 10.0.30.20/24, gw 10.0.30.1 | LXC | 1 GB |
| Bastion | 140 | vmbr2, tag 40 | 10.0.40.10/24, gw 10.0.40.1 | LXC | 512 MB |
| Teszt | 141 | vmbr2, tag 40 | DHCP → foglalás 10.0.40.50, MAC **`BC:24:11:40:00:50`** | LXC | 512 MB |
| *golden template* | 900 | vmbr1 | 192.168.1.201/24, gw 192.168.1.1 | LXC template | 1 GB |

## 1. LAN bridge (vmbr2, VLAN-aware) – A, 1 perc

Node → System → **Network** → **Create → Linux Bridge**:
- Name: `vmbr2`
- IPv4/CIDR, Gateway: üres
- Bridge ports: **üres**
- **VLAN aware: ✓**

→ Create → **Apply Configuration**.

> Ha nincs jogod bridge-et létrehozni, kérdezd az oktatót: lehet, hogy van már erre szánt bridge. Ha van, de nem VLAN-aware, ugyanitt az Edit menüben pipáld be.

## 2. Debian 12 CT template letöltése – B, 1 perc

Bal oldali fa → `local` storage → **CT Templates** → **Templates** → keresés: `debian-12-standard` → **Download**.

## 3. Golden LXC – B, ~6 perc

**Create CT** (jobb felső gomb):

| Fül | Beállítás |
|---|---|
| General | CT ID **900**, Hostname `golden`, **Unprivileged ✓**, **Nesting ✓**, Password: `student` (kétszer) |
| Template | `debian-12-standard_…` |
| Disks | 8 GB |
| CPU | 2 core |
| Memory | 1024 MB, swap 512 |
| Network | Bridge **`vmbr1`**, VLAN tag üres, IPv4 **Static**: `192.168.1.201/24`, Gateway `192.168.1.1` |
| DNS | DNS servers: `1.1.1.1` |
| Confirm | **Start after created ✓** |

CT 900 → **Console** (xterm.js) → `root` / `student`, majd illeszd be:

```bash
apt-get update && apt-get install -y curl && curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/lxc/golden-bootstrap.sh | bash
```

A script feltelepíti az `openssh-server sudo python3 python3-apt curl wget gnupg netcat-traditional locales libwrap0` csomagokat. Létrehozza a `student` usert (jelszó: `student`, sudo NOPASSWD), beállítja, hogy minden klón első bootkor saját SSH host kulcsot kapjon, és kiüríti a machine-id-t.

Ezután: CT 900 → **Shutdown** → **More → Convert to template**.

> A sudo így minden klónon ott lesz. A feladat a menedzselt gépeken (Server1, Server2, Bastion) kéri. Ha a többin nem akarod: `rm /etc/sudoers.d/student` a Zabbix, a Teszt és az Ansible master konzolján.

## 4. A 6 LXC klónozása – B, ~10 perc

Klónozni bármikor lehet, de internetük csak akkor lesz, ha az OPNsense VLAN-ok (F1 E–G) már készen vannak.

Gépenként (a táblázat szerint):

1. Jobb klikk a **900**-on → **Clone**: Target node, **VM ID** (pl. `130`), **Hostname** (`server1`), Mode: **Linked Clone** → Clone.
2. Az új CT → **Network** → `eth0` → **Edit**:
   - Bridge: **`vmbr2`**, VLAN Tag: **`30`**
   - IPv4: **Static**, IPv4/CIDR: `10.0.30.10/24`, Gateway: `10.0.30.1`
   - **Teszt (141):** IPv4 **DHCP**, és a **MAC address** mezőbe: `BC:24:11:40:00:50`
3. **Resources → Memory:** a táblázat szerint (Zabbix: 2048, Bastion/Teszt: 512).
4. **Options → Start at boot:** Yes → **Start**.

| VMID | Hostname | VLAN Tag | IPv4/CIDR | Gateway |
|---|---|---|---|---|
| 111 | ansible | 10 | 10.0.10.10/24 | 10.0.10.1 |
| 120 | zabbix | 20 | 10.0.20.10/24 | 10.0.20.1 |
| 130 | server1 | 30 | 10.0.30.10/24 | 10.0.30.1 |
| 131 | server2 | 30 | 10.0.30.20/24 | 10.0.30.1 |
| 140 | bastion | 40 | 10.0.40.10/24 | 10.0.40.1 |
| 141 | teszt | 40 | DHCP, MAC `BC:24:11:40:00:50` | – |

**Ellenőrzés** (CT konzol): `ip -4 a`, `ping -c1 10.0.X.1`, `ping -c1 1.1.1.1`.

> Ha a linked clone nem engedélyezett: Mode **Full Clone**. Ha a klónozás sem megy: Create CT minden géphez (mint a 3. pontban, de egyből a végleges hálózattal), majd a konzolban ugyanaz a `golden-bootstrap.sh` sor.

## 5. Wazuh VM (Debian netinst) – C, ~15 perc

1. **ISO:** `local` → **ISO Images** → **Download from URL**. URL: a <https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/> oldalon lévő `debian-…-amd64-netinst.iso` linkje → **Query URL** → **Download**.
2. **Create VM:**

   | Fül | Beállítás |
   |---|---|
   | General | VM ID **121**, Name `wazuh` |
   | OS | ISO: a Debian netinst, Guest OS: Linux |
   | System | alapértelmezett |
   | Disks | SCSI, **50 GB** |
   | CPU | **4** core, Type `host` |
   | Memory | **8192** MB |
   | Network | Bridge **`vmbr1`** (ideiglenesen), VirtIO |
   | Confirm | Start after created ✓ |

3. **Debian telepítés** (Console, noVNC), *Install* (szöveges):
   - Language / location / keyboard: tetszőleges
   - Hálózat: ha az R1 ad DHCP-t, maradhat. Ha nem: *Configure network manually* → `192.168.1.202/24`, gateway `192.168.1.1`, DNS `1.1.1.1`
   - Hostname: `wazuh`, domain: üres
   - Root jelszó: `student`, user: `student` / `student`
   - Partitioning: *Guided – use entire disk* → *All files in one partition*
   - Mirror: alapértelmezett (`deb.debian.org`)
   - **Software selection: CSAK** „SSH server” + „standard system utilities” (a desktopot **vedd ki**!)
   - GRUB: igen, `/dev/sda`
   - Reboot előtt: Hardware → CD/DVD → **Do not use any media**
4. Folytatás: [F5 / Wazuh Server](F5-zabbix-wazuh.md).

## 6. Management VM

- **Kezdetben:** Hardware → Network Device → Bridge **`vmbr2`**, **VLAN Tag üres**. Így az OPNsense LAN-járól (10.0.0.0/24) kap címet, erről konfigurálod az OPNsense-t (F1 D).
- **Amikor a VLAN10 és a pass szabálya kész:** VLAN Tag **`10`**. A GUI innentől: https://10.0.10.1.
