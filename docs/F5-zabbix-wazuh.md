# F5 – Zabbix és Wazuh

[← F4 Ansible](F4-ansible.md) · Következő: [90 – Ellenőrzés](90-ellenorzes.md)

**A feladat:**
- Zabbix Server: működő telepítés, alapbeállítások.
- Server1 és Server2: Zabbix agent telepítése, és a gépek **manuális** hozzáadása a Zabbix szerverhez. Mindkét agent legyen elérhető.
- Wazuh Server: Docker-alapú telepítés VM-ben, alapbeállítások.
- Server1 és Server2: Wazuh agent telepítése és regisztrációja a Wazuh szerverhez. Mindkét agent legyen aktív.
- Zabbix riasztások és Wazuh szabályok létrehozása nem feladat.

**Felelős: C.**

## Wazuh Server

Ezt **minél előbb** indítsd, mert a Docker image-ek letöltése a leghosszabb lépés a ZH-n.

1. Proxmox shell: `proxmox/30-wazuh-vm.sh` (lásd [10 / 4. lépés](10-proxmox-alap.md)).
2. VM 121 → **Console** (xterm.js, ide lehet beilleszteni), kb. 1 perc múlva → `student` / `student`:

   ```bash
   sudo -i
   curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/vm/wazuh-docker.sh | WAZUH_VER=4.14.11 bash
   ```

   A script feltelepíti a Dockert, beállítja a `vm.max_map_count=262144`-et, letölti a `wazuh-docker` repót (`v4.14.11`), legenerálja a tanúsítványokat, és `docker compose up -d`-vel elindítja a stacket. A végén megvárja, hogy a dashboard válaszoljon, és létrehozza a `/root/wazuh-netswitch.sh`-t.
3. Amikor a stack fut **és** az OPNsense VLAN20 kész:

   ```bash
   # Proxmox shell
   proxmox/31-wazuh-move.sh
   # VM konzol
   sudo bash /root/wazuh-netswitch.sh     # -> 10.0.20.20/24, gw 10.0.20.1, a végén ping-teszt
   ```

4. Dashboard (Management VM-ről): **https://10.0.20.20** → `admin` / `SecretPassword`.

**Kézi tartalék (a VM-ben, rootként):**

```bash
curl -fsSL https://get.docker.com | sh
sysctl -w vm.max_map_count=262144
echo "vm.max_map_count=262144" > /etc/sysctl.d/99-wazuh-max-map-count.conf
git clone https://github.com/wazuh/wazuh-docker.git -b v4.14.11
cd wazuh-docker/single-node
docker compose -f generate-indexer-certs.yml run --rm generator
docker compose up -d
docker compose ps
```

## Zabbix Server

Az LXC-k klónozása után, Proxmox shellben:

```bash
proxmox/50-zabbix-server.sh
```

A script a Zabbix 7.0 LTS repóból telepíti a szervert MariaDB-vel és Apache frontenddel. Létrehozza a `zabbix` adatbázist (jelszó: `student`), beimportálja a sémát (1–3 perc), beállítja a `DBPassword`-öt, és előre kitölti a frontend konfigot, így a telepítő varázsló kimarad.

Frontend (Management VM-ről): **http://10.0.20.10/zabbix** → `Admin` / `zabbix`.

**Kézi tartalék:** a [`lxc/zabbix-server.sh`](../lxc/zabbix-server.sh) parancsai sorban, a CT 120-ban (`pct enter 120`). Ha a frontend hibát ír: `rm /etc/zabbix/web/zabbix.conf.php`, és végig kell menni a varázslón (DB jelszó: `student`).

## Agentek a két szerverre (Ansible)

Az Ansible masteren (student, `~/ansible`):

```bash
ansible-playbook monitoring.yml
```

- **Zabbix agent:** repó, `zabbix-agent`, majd a konfigban `Server=10.0.20.10`, `ServerActive=10.0.20.10`, `Hostname=server1` / `server2`. Végül fut és automatikusan indul.
- **Wazuh agent:** GPG kulcs + repó, `wazuh-agent=4.14.11-1` `WAZUH_MANAGER=10.0.20.20` beállítással (így automatikusan regisztrál). Az `ossec.conf`-ban biztosítja a manager címét, majd elindítja az agentet.

> Az agent verziója soha nem lehet **újabb**, mint a manageré: `group_vars/all.yml` → `wazuh_agent_ver`.

## A Zabbix hostok felvétele – KÉZZEL (a feladat ezt kéri)

Zabbix UI → **Data collection → Hosts → Create host**:

| Mező | server1 | server2 |
|---|---|---|
| Host name | `server1` (pontosan egyezzen az agent `Hostname` értékével) | `server2` |
| Templates | *Linux by Zabbix agent* | *Linux by Zabbix agent* |
| Host groups | *Linux servers* | *Linux servers* |
| Interfaces → Add → **Agent** | IP `10.0.30.10`, port `10050` | IP `10.0.30.20`, port `10050` |

→ **Add**. Kb. 1 perc múlva az *Availability* oszlopban zöld **ZBX** jelenik meg.

## Ellenőrzés

| Próba | Hol | Várt eredmény |
|---|---|---|
| `zabbix_get -s 10.0.30.10 -k agent.ping` | Zabbix CT | `1` (server2-re is) |
| Data collection → Hosts | Zabbix UI | server1, server2: zöld ZBX |
| Agents (Endpoints) | Wazuh dashboard | 2 **Active** agent |
| `docker exec single-node-wazuh.manager-1 /var/ossec/bin/agent_control -l` | Wazuh VM | server1, server2: Active |
| `grep 'Connected to the server' /var/ossec/logs/ossec.log` | Server1/2 | van találat |

Automatikusan: `tests/verify.sh` → *05 Zabbix és Wazuh* blokk.
