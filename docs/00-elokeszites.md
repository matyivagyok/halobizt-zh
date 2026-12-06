# 00 – Előkészítés és beosztás

[← Vissza a README-hez](../README.md) · Következő: [10 – Proxmox alap](10-proxmox-alap.md)

## Otthon, a ZH előtt

- [ ] **Teljes próbakör** egy otthoni Proxmoxon, az elejétől a `tests/verify.sh` végéig. Mérjétek az időt, és ami elhasal, javítsátok a repóban.
  - Otthon az R1-et egy olyan bridge helyettesíti, amelyik mögött internet van. Ha ez nem a 192.168.1.0/24, írd át a `config.env`-ben a `TEMP_*` és `*_TEMP_IP` értékeket.
- [ ] **OPNsense kézi beállítása gyakorlásból**: az [F1](F1-opnsense-halozat.md) és az [F2](F2-tuzfal.md) egyszer, stopperrel. Cél: 25 perc alatt.
- [ ] **Wazuh verzió**: a ZH napján nézd meg a <https://documentation.wazuh.com/current/docker/wazuh-container.html> oldalon. Ha változott, írd át itt:
  - `config.env` → `WAZUH_VER`
  - `ansible/group_vars/all.yml` → `wazuh_agent_ver`
- [ ] Mindhárman tudjátok, ki mit csinál (lásd lent).

## A ZH első 3 perce – repó a Proxmox hostra

Proxmox GUI → node → **Shell** (rootként):

```bash
cd /root
wget -qO- https://github.com/matyivagyok/halobizt-zh/archive/refs/heads/main.tar.gz | tar xz
cd halobizt-zh-main
chmod +x proxmox/*.sh tests/*.sh
```

Ezután nézd meg a környezetet, és ha kell, javítsd a `config.env`-et (`nano config.env`):

| Mit nézz meg | Parancs | `config.env` |
|---|---|---|
| Melyik bridge-en van az R1 (192.168.1.0/24)? | `ip -br a` ; `cat /etc/network/interfaces` | `WAN_BR` |
| Hová kerüljenek a lemezek, van-e elég hely? (a Wazuh-nak 50 GB kell) | `pvesm status` | `STORAGE` |
| Szabadok-e az ideiglenes IP-k? (a ping **ne** válaszoljon) | `ping -c1 -W1 192.168.1.201` ; `.202` | `GOLDEN_TEMP_IP`, `WAZUH_TEMP_IP` |
| Foglaltak-e a VMID-k? | `qm list` ; `pct list` | `LXCS`, `*_ID` |
| Megvan-e a Management VM, és milyen ID-n? | `qm list` | – |

## Beosztás (3 fő)

A párhuzamosítás a kulcs. Amíg **A** kézzel felhúzza az OPNsense-t, **B** és **C** a `vmbr1`-en, az R1 mögött dolgozik, ahol az első perctől van internet.

| Perc | A – OPNsense (F1, F2) | B – LXC-k, SSH, Ansible (F3, F4) | C – monitorozás (F5) |
|---|---|---|---|
| 0–3 | repó letöltése, `config.env` (mindenki ugyanazt a shellt nézi) | | |
| 3–5 | `proxmox/00-bridge.sh` | | |
| 5–15 | OPNsense VM létrehozása + telepítése (F1 A–C) | `proxmox/10-golden-lxc.sh` | `proxmox/30-wazuh-vm.sh`, majd a VM konzolon `wazuh-docker.sh` |
| 15–30 | OPNsense GUI: VLAN-ok, IP-k, DHCP, szabályok (F1 D–F, F2) | vár, közben átnézi az F3/F4-et | a Docker image-ek letöltése fut, közben átnézi az F5-öt |
| 30–35 | Management VM → tag 10, ellenőrzés | `proxmox/20-clone-lxcs.sh` | `proxmox/31-wazuh-move.sh`, majd a VM konzolon `wazuh-netswitch.sh` |
| 35–45 | nc tesztek (F2) | `proxmox/40-ssh-keys.sh` → `proxmox/41-ansible-master.sh` → `site.yml`, `hardening.yml` | `proxmox/50-zabbix-server.sh` |
| 45–55 | segít, ahol elakadás van | `monitoring.yml` | Zabbix UI: két host felvétele kézzel, Wazuh dashboard |
| 55– | **mindenki:** `tests/verify.sh` → FAIL sorok javítása → bemutatás ([90](90-ellenorzes.md)) | | |

## Hasznos tudnivalók

- **Konzol másolás-beillesztéssel:** az LXC-k és a Wazuh VM konzolja xterm.js, ide lehet szöveget beilleszteni. Az OPNsense noVNC konzolja ezt nem tudja, ott gépelni kell.
- **Belépés egy LXC-be:** a Proxmox shellből `pct enter <VMID>`. SSH nem kell hozzá, és akkor is működik, ha a hálózat vagy az SSH rossz.
- **Jelszó mindenhol:** `student`.
