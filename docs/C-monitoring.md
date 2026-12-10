# C – Monitorozás: Wazuh és Zabbix (F5)

[← 00 Közös](00-kozos.md) · Csak ezt a fájlt kövesd, felülről lefelé.

**A te dolgod:** Wazuh a kész Docker VM-en (103) · Zabbix Server telepítése a Zabbix CT-ben (a CT-t B klónozza) · a két host felvétele a Zabbix UI-ba **kézzel** · a Wazuh agentek ellenőrzése a dashboardon.
**Te adod:** [JEL 3]. **Te vársz:** [JEL 0] / [JEL 1] (a Wazuh VLAN20-ba költözéséhez), [JEL 2] (a Zabbix CT-hez), [JEL 4] (az agentekhez).

**Ráérsz:** amíg a Wazuh image-ek töltenek, szólj B-nek, hogy átvállalsz klónokat (pl. 120, 130, 131 – B fájljának 5. lépése szerint).

**A feladatlap rád eső része (F5):**
- Zabbix Server: működő telepítés, alapbeállítások.
- A Server1 és Server2 gépeket **manuálisan** kell hozzáadni a Zabbixhoz, és mindkét agent legyen elérhető. Az agentet B telepíti Ansible-lel.
- Wazuh Server: Docker-alapú telepítés VM-ben, alapbeállítások. Mindkét agent legyen aktív.
- Riasztások és szabályok nem kellenek.

A Wazuh Docker image-ek letöltése a ZH leghosszabb lépése, **ezzel kezdj**.

---

## 1. A Docker VM (103) indítása és ellenőrzése – 2 perc

A Wazuh-nak van **előre elkészített VM-je: `103 (Docker)`**. Ezt adják (8 GB RAM, 4 vCPU, 50 GB, a NIC a `vmbr1`-en, vagyis az R1 LAN-ján). Nem kell ISO-t letölteni és OS-t telepíteni.

1. VM 103 → **Options → Start at boot:** Yes → **Start**
2. **Console** → belépés (valószínűleg `student` / `student`; ha nem megy, kérdezd az oktatót)
3. Nézd meg:

   ```bash
   cat /etc/os-release | head -2      # Ubuntu 24.04?
   ip -4 a; ip r                      # van címe a 192.168.1.0/24-ből (R1 DHCP)?
   ping -c1 1.1.1.1                   # van internet?
   docker --version; docker compose version   # fent van-e már a Docker
   ```

A `vmbr1`-en az R1 mögött már van internet, ezért a telepítés **azonnal** indulhat, nem kell megvárni A-t.

## 4. Wazuh Docker stack – 2 perc gépelés + 10–15 perc letöltés

VM 103 konzol → **gépeld be** (a noVNC-be nem lehet beilleszteni):

```bash
wget -qO- https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/vm/wazuh-docker.sh | sudo bash
```

A sudo jelszava: `student`.

Ha a Docker már fent van, a script nem telepíti újra, csak a hiányzó compose plugint pótolja. Ezután beállítja a `vm.max_map_count`-ot, letölti a `wazuh-docker` repót (v4.14.11), legenerálja a tanúsítványokat, és elindítja a stacket. A végén megvárja, hogy a dashboard válaszoljon, és létrehozza a `/root/wazuh-netswitch.sh`-t.

**Hagyd futni**, közben mehetsz tovább, amint jön a jel.

<details><summary>Kézi tartalék (rootként: <code>sudo -i</code>)</summary>

```bash
apt-get update && apt-get install -y curl git
curl -fsSL https://get.docker.com | sh
sysctl -w vm.max_map_count=262144 && echo "vm.max_map_count=262144" > /etc/sysctl.d/99-wazuh.conf
git clone https://github.com/wazuh/wazuh-docker.git -b v4.14.11
cd wazuh-docker/single-node
docker compose -f generate-indexer-certs.yml run --rm generator
docker compose up -d && docker compose ps
```
</details>

## 5. Várj a [JEL 2]-re, aztán Zabbix Server – 5 perc

B jelzi, ha mind a 6 LXC fut. CT **120 (zabbix)** → **Console** (xterm.js) → `root` / `student` → illeszd be:

```bash
curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/lxc/zabbix-server.sh | bash
```

Akkor jó, ha a végén ezt írja: `[zabbix] OK – http://10.0.20.10/zabbix`.

A script a kurzus [`zabbix.txt`](https://arato.inf.unideb.hu/bertok.csanad/zabbix.txt)-jének lépéseit csinálja meg automatikusan: Zabbix 7.0 LTS, Ubuntu 24.04, MySQL és Apache. Létrehozza a DB-t (jelszó `student`), importálja a sémát (1–3 perc), és előre kitölti a frontend konfigot, így nincs varázsló.

<details><summary>Kézi tartalék</summary>

A [`lxc/zabbix-server.sh`](../lxc/zabbix-server.sh) parancsai sorban. Ha a frontend hibát ír: `rm /etc/zabbix/web/zabbix.conf.php`, és végig kell menni a varázslón (DB jelszó: `student`).
</details>

## 6. Wazuh VM költözése a VLAN20-ba – 2 perc

Feltétel: a 4. lépés kiírta, hogy `[wazuh] OK`, **és** megvolt a [JEL 1].

1. Proxmox GUI: VM **103** → Hardware → **Network Device** → Edit: Bridge **`vmbr2`** (vagy A LAN bridge-e), VLAN Tag **`20`** → OK. Újraindítás nem kell.
2. VM konzol:

   ```bash
   sudo bash /root/wazuh-netswitch.sh
   ```

   A végén ezt kell kiírnia: `OK: VLAN20 + internet`. Az új cím 10.0.20.20/24, a gateway 10.0.20.1. A script a netplan konfigot cseréli le, és kikapcsolja a cloud-init hálózatkezelését, így a beállítás reboot után is megmarad.

## 7. Webes felületek ellenőrzése – 2 perc

A **Management VM** böngészőjéből (A-val egyeztess, mert közös):

| Felület | Cím | Belépés |
|---|---|---|
| Zabbix | http://10.0.20.10/zabbix | `Admin` / `zabbix` |
| Wazuh | https://10.0.20.20 | `admin` / `SecretPassword` |

> **[JEL 3] → B:** „Zabbix és Wazuh szerver fut”

## 8. Várj a [JEL 4]-re, aztán Zabbix hostok KÉZZEL – 3 perc

B jelzi, ha az agentek fent vannak. Zabbix UI → **Data collection → Hosts → Create host**:

| Mező | server1 | server2 |
|---|---|---|
| Host name | `server1` | `server2` |
| Templates | *Linux by Zabbix agent* | *Linux by Zabbix agent* |
| Host groups | *Linux servers* | *Linux servers* |
| Interfaces → Add → **Agent** | `10.0.30.10`, port `10050` | `10.0.30.20`, port `10050` |

→ **Add**. Kb. 1 perc múlva az *Availability* oszlopban zöld **ZBX** jelenik meg.

A Host name pontosan egyezzen az agent `Hostname`-jével (`server1`, `server2`).

## 9. Wazuh agentek – 1 perc

Wazuh dashboard → **Agents** (Endpoints): **server1** és **server2** legyen **Active**.

## 10. Kész

Ellenőrzés a Zabbix CT konzolján:

```bash
zabbix_get -s 10.0.30.10 -k agent.ping     # 1
zabbix_get -s 10.0.30.20 -k agent.ping     # 1
```

> **[JEL 5]:** „C kész” → közös ellenőrzés: [90 – Ellenőrzés](90-ellenorzes.md)

---

## Ha elakadsz

| Tünet | Megoldás |
|---|---|
| A 103-nak nincs IP-je a `vmbr1`-en | `sudo dhclient` / `sudo netplan apply`; ha az R1 nem ad DHCP-t: ideiglenesen `sudo ip addr add 192.168.1.202/24 dev ens18 && sudo ip route add default via 192.168.1.1` |
| Nem tudsz belépni a 103-ba | kérdezd az oktatót a jelszóról; végső esetben új VM Ubuntu Server 24.04 ISO-ról (Download from URL: releases.ubuntu.com/24.04; Create VM 8 GB / 4 vCPU / 50 GB; telepítéskor LVM nélkül, OpenSSH igen) |
| Kevés a hely, a Docker elhasal (`df -h /`) | LVM-mel települt és nincs kiosztva a teljes lemez: `sudo lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv` |
| A Wazuh dashboard nem jön fel | `sudo -i; cd /root/wazuh-docker/single-node && docker compose ps` · `docker compose logs wazuh.indexer \| tail` · kell 8 GB RAM |
| A netswitch után nincs háló | jó a VLAN tag (20)? Megvolt a [JEL 1]? `ip a`, `ip r` |
| A Zabbix script hibát ad a repónál | van internet a CT-ben? (`ping 1.1.1.1`) · [JEL 1]/[JEL 2] megvolt? |
| A Zabbix frontend hibát ír | `rm /etc/zabbix/web/zabbix.conf.php` → varázsló (DB jelszó: student) |
| A ZBX piros | Host name ≠ agent Hostname, vagy rossz IP/port · `zabbix_get` a Zabbix CT-ből. A kurzus `zabbix_agent.txt`-je **nem** állítja be a `Server=` sort (alapból 127.0.0.1), így kézi telepítésnél mindenképp: `Server=10.0.20.10` a `/etc/zabbix/zabbix_agentd.conf`-ban, majd restart. A `monitoring.yml` ezt beállítja. |
| A Wazuh agent nem Active | B: `monitoring.yml` lefutott? A Server1-en: `tail /var/ossec/logs/ossec.log` · az agent nem lehet újabb a managernél |
