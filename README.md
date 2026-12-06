# halobizt-zh – Hálózat- és rendszerbiztonság gyakorlati ZH, scriptelve

Az R1-en kívül minden ebből a repóból áll fel. Kiinduló állapot: Proxmox VE 8.x, az R1 a `vmbr1` mögött (192.168.1.0/24, internettel), és valószínűleg egy Management VM.

## A trükk

Amíg A az OPNsense-t telepíti, B és C **az R1 mögötti hálón (`vmbr1`)** már dolgozik. Itt az első perctől van internet, ezért senki nem vár senkire:

- **B** felépíti a golden LXC template-et (minden alapcsomaggal), és ebből klónozza a 6 LXC-t.
- **C** cloud image-ből elindítja a Wazuh VM-et, és azonnal húzza a Docker image-eket (ez a leghosszabb lépés).

A VLAN-ba költözés a végén csak egy `pct set` / `qm set` parancs.

## Előkészítés (otthon, a ZH előtt)

1. (A GitHub felhasználónév már be van írva: `matyivagyok`.)
2. Készítsd el az `opnsense/config.xml`-t → lásd: [opnsense/README.md](opnsense/README.md)
3. Egyszer futtasd végig az egészet egy otthoni Proxmoxon (próbakör, mérd az időt).
4. A ZH napján nézd meg a Wazuh aktuális verzióját, és ha változott, írd át a `config.env`-ben és az `ansible/group_vars/all.yml`-ben.

## A ZH-n – repó a Proxmox hostra

```bash
cd /root
wget -qO- https://github.com/matyivagyok/halobizt-zh/archive/refs/heads/main.tar.gz | tar xz
cd halobizt-zh-main
nano config.env        # bridge-nevek, storage, ideiglenes IP-k (192.168.1.201/.202 szabad?)
chmod +x proxmox/*.sh tests/*.sh
```

## Sorrend és beosztás

| Perc | A – hálózat (01, 02) | B – LXC-k, SSH, Ansible (03, 04) | C – monitorozás (05) |
|---|---|---|---|
| 0–2 | `proxmox/00-bridge.sh` | | |
| 2–12 | `proxmox/01-opnsense-vm.sh` → telepítés a konzolon | `proxmox/10-golden-lxc.sh` (vmbr1) | `proxmox/30-wazuh-vm.sh` (vmbr1) → konzol: `wazuh-docker.sh` (curl) |
| 12–18 | konzol: LAN IP → Management VM → **restore config.xml** → reboot | várja a VLAN-okat | image pull fut |
| 18–22 | Management VM → tag 10 | `proxmox/20-clone-lxcs.sh` | `proxmox/50-zabbix-server.sh` |
| 22–30 | ellenőrzés: `tests/verify.sh` 01–02 rész | `proxmox/40-ssh-keys.sh` → `proxmox/41-ansible-master.sh` | `proxmox/31-wazuh-move.sh` → VM konzol: `bash /root/wazuh-netswitch.sh` |
| 30–40 | segít | masteren: `ansible-playbook site.yml hardening.yml` | Zabbix UI: server1/server2 felvétele **kézzel** |
| 40–50 | | masteren: `ansible-playbook monitoring.yml` | Wazuh dashboard: 2 Active agent |
| 50– | **mindenki: `tests/verify.sh`** → a FAIL sorok javítása | | |

Az Ansible masteren:

```bash
pct enter 111
su - student
cd ~/ansible
ansible all -m ping
ansible-playbook site.yml          # 04
ansible-playbook hardening.yml     # 03 – csak ha a ping már kulccsal megy!
ansible-playbook monitoring.yml    # 05 agentek
```

## Mi marad kézi munka (a feladat szerint vagy technikai okból)

- OPNsense telepítő + konzolos interfész-kiosztás + a config.xml visszaállítása
- Wazuh VM konzol: a `wazuh-docker.sh` és a `wazuh-netswitch.sh` futtatása (a Proxmox host nem éri el a VM-et SSH-n)
- Zabbix UI: a két host felvétele (Data collection → Hosts → Create host, template: *Linux by Zabbix agent*, interface: Agent `10.0.30.x:10050`)

## Repó szerkezet

```
config.env                 # minden változó egy helyen (VMID, IP, bridge, verziók)
proxmox/                   # a Proxmox hoston fut, rootként
  lib.sh                   #   közös függvények
  00-bridge.sh             #   vmbr2 VLAN-aware
  01-opnsense-vm.sh        #   OPNsense ISO + VM
  10-golden-lxc.sh         #   alap LXC template (vmbr1-en, internettel)
  20-clone-lxcs.sh         #   6 LXC klónozása a végleges VLAN-okba
  30-wazuh-vm.sh           #   Wazuh VM cloud image-ből (vmbr1-en)
  31-wazuh-move.sh         #   Wazuh VM NIC -> VLAN20
  40-ssh-keys.sh           #   kulcsok, sudo, Teszt ProxyJump config
  41-ansible-master.sh     #   ansible telepítés + ansible/ másolása a masterre
  50-zabbix-server.sh      #   lxc/zabbix-server.sh futtatása a Zabbix CT-ben
lxc/zabbix-server.sh       # Zabbix 7.0 + MariaDB + Apache (varázsló nélkül)
vm/wazuh-docker.sh         # Docker + wazuh-docker single-node + netswitch script
ansible/                   # site.yml (04), hardening.yml (03), monitoring.yml (05)
opnsense/                  # config.xml + elkészítési útmutató
tests/verify.sh            # minden feladat PASS/FAIL ellenőrzése
```

## Ha valami elakad

| Tünet | Valószínű ok |
|---|---|
| A golden CT nem éri el a netet | rossz `WAN_BR` / `GOLDEN_TEMP_IP` / `TEMP_GW` a `config.env`-ben, vagy az IP foglalt |
| A klónoknak nincs gw-je | OPNsense: nincs VLAN / IP / pass szabály, vagy a `vmbr2` nem VLAN-aware |
| `pct clone` hiba (linked clone) | `CLONE_FULL=1` a `config.env`-ben |
| `ansible ping` UNREACHABLE | lefutott a `40-ssh-keys.sh`? A hardening után csak a 10.0.10.10-ről megy |
| A Zabbix frontend hibát ír | `rm /etc/zabbix/web/zabbix.conf.php`, és végig kell menni a varázslón (DB jelszó: student) |
| A Wazuh agent nem Active | az agent nem lehet újabb verziójú, mint a manager; `/var/ossec/logs/ossec.log` |
