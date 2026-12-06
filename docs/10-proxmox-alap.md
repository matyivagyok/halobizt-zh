# 10 – Proxmox alap: bridge, golden template, klónok, Wazuh VM

[← 00 Előkészítés](00-elokeszites.md) · Következő: [F1 – OPNsense és hálózat](F1-opnsense-halozat.md)

Minden parancs a **Proxmox host shelljében** fut, rootként, a `halobizt-zh-main` könyvtárból.

## Gépek

Az azonos színű kártyák egy VLAN-ba kerülnek: kék = 10, zöld = 20, lila = 30, narancs = 40.

| Gép | VMID | VLAN | IP / GW | Típus | RAM |
|---|---|---|---|---|---|
| R2 OPNsense | 100 | WAN: vmbr1, LAN: vmbr2 trunk | 192.168.1.50 / 10.0.0.1 + 10.0.X.1 | VM | 2 GB |
| Ansible master | 111 | 10 | 10.0.10.10/24, gw .1 | LXC | 1 GB |
| Management VM | (biztosított) | 10 | DHCP | VM | – |
| Zabbix Server | 120 | 20 | 10.0.20.10/24, gw .1 | LXC | 2 GB |
| Wazuh Server | 121 | 20 | 10.0.20.20/24, gw .1 | VM + Docker | 8 GB, 4 vCPU, 50 GB |
| Server1 | 130 | 30 | 10.0.30.10/24, gw .1 | LXC | 1 GB |
| Server2 | 131 | 30 | 10.0.30.20/24, gw .1 | LXC | 1 GB |
| Bastion | 140 | 40 | 10.0.40.10/24, gw .1 | LXC | 512 MB |
| Teszt | 141 | 40 | DHCP → foglalás: 10.0.40.50 (MAC `BC:24:11:40:00:50`) | LXC | 512 MB |
| *golden template* | 900 | ideiglenesen vmbr1 | 192.168.1.201 | LXC template | – |

## 1. LAN bridge (vmbr2, VLAN-aware) – A, 1 perc

```bash
proxmox/00-bridge.sh
```

**Kézzel:** Node → System → Network → Create → Linux Bridge. Name `vmbr2`, *Bridge ports* üresen, *VLAN aware* bepipálva → Create → **Apply Configuration**.

**Ellenőrzés:** `ip -d link show vmbr2 | grep vlan_filtering` → `vlan_filtering 1`.

## 2. Golden LXC template – B, ~8 perc

```bash
proxmox/10-golden-lxc.sh
```

A script lépései:

1. Letölti a legfrissebb `debian-12-standard` LXC template-et.
2. Létrehozza a CT 900-at a `vmbr1`-en, 192.168.1.201-es címmel, így OPNsense nélkül is van internete.
3. Telepíti: `openssh-server sudo python3 python3-apt curl wget gnupg netcat-traditional locales libwrap0`. Létrehozza a `student` usert (jelszó: `student`).
4. Beállítja, hogy minden klón első bootkor saját SSH host kulcsot generáljon, kiüríti a machine-id-t, végül template-té alakítja a CT-t.

**Kézzel (ha a script elhasal):**

```bash
pveam update && pveam available --section system | grep debian-12
pveam download local debian-12-standard_<verzió>_amd64.tar.zst
pct create 900 local:vztmpl/debian-12-standard_<verzió>_amd64.tar.zst --hostname golden \
  --memory 1024 --rootfs local-lvm:8 --net0 name=eth0,bridge=vmbr1,ip=192.168.1.201/24,gw=192.168.1.1 \
  --nameserver 1.1.1.1 --password student --unprivileged 1 --features nesting=1 --start 1
pct enter 900
  apt-get update && apt-get install -y openssh-server sudo python3 python3-apt curl gnupg netcat-traditional locales libwrap0
  useradd -m -s /bin/bash student && echo 'student:student' | chpasswd
  exit
pct shutdown 900 && pct template 900
```

## 3. A 6 LXC klónozása a végleges VLAN-okba – B, ~2 perc

Akkor futtasd, amikor az OPNsense-ben már megvannak a VLAN-ok (F1 E lépés), különben a klónoknak nem lesz gateway-ük.

```bash
proxmox/20-clone-lxcs.sh
```

Linked clone készül a 900-asból, a `config.env` `LXCS` táblája szerint (VLAN tag, IP, RAM). A Teszt fix MAC-et kap (`BC:24:11:40:00:50`), erre szól az OPNsense DHCP-foglalás. A végén minden gépre kiírja, hogy elérhető-e a gateway és az internet.

**Kézzel, gépenként** (példa: Server1):

```bash
pct clone 900 130 --hostname server1
pct set 130 --memory 1024 --onboot 1 --nameserver 1.1.1.1 \
  --net0 name=eth0,bridge=vmbr2,tag=30,ip=10.0.30.10/24,gw=10.0.30.1
pct start 130
# Teszt: --net0 name=eth0,bridge=vmbr2,tag=40,ip=dhcp,hwaddr=BC:24:11:40:00:50
```

Ha a `pct clone` linked clone hibát ad: `CLONE_FULL=1` a `config.env`-ben (vagy `--full 1`).

## 4. Wazuh VM cloud image-ből – C, ~3 perc + image letöltés

```bash
proxmox/30-wazuh-vm.sh
```

A script letölti a Debian 12 genericcloud image-et, és cloud-inittel létrehozza a VM 121-et: 8 GB RAM, 4 vCPU, 50 GB lemez, `vmbr1`-en 192.168.1.202 címmel, user `student` / `student`. Ezt követi a telepítés a VM konzolján: [F5 / Wazuh](F5-zabbix-wazuh.md#wazuh-server).

A költöztetés a VLAN20-ba akkor jön, amikor a Wazuh már fut **és** az OPNsense VLAN20 kész:

```bash
proxmox/31-wazuh-move.sh                  # NIC -> vmbr2 tag 20, újraindítás nélkül
# majd a VM konzolján:
sudo bash /root/wazuh-netswitch.sh        # 10.0.20.20/24, gw 10.0.20.1
```

## 5. Management VM

- Kezdetben: a NIC `vmbr2`-re kerül, **tag nélkül**, így az OPNsense LAN-járól (10.0.0.0/24) kap címet. Erről konfigurálod az OPNsense-t (F1 D).
- Amikor a VLAN10 és a rajta lévő pass szabály kész: Hardware → Network Device → VLAN Tag `10`. Ezután a GUI címe https://10.0.10.1.
- Ha nincs Management VM: SSH-alagút, lásd [99 – Hibaelhárítás](99-hibaelharitas.md#nincs-management-vm).
