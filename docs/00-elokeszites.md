# 00 – Előkészítés és beosztás

[← Vissza a README-hez](../README.md) · Következő: [10 – Proxmox alap](10-proxmox-alap.md)

> **A ZH alatt a Proxmoxon nincs root, és nincs node shell.** Minden Proxmox-szintű lépés (bridge, VM, LXC, klónozás, hálózati kártya) **a webes felületen**, kézzel megy. Scriptek csak a vendéggépeken belül futnak (LXC/VM konzol → `curl … | bash`), és az Ansible masteren.

## Otthon, a ZH előtt

- [ ] **Mindenki olvassa végig a saját oldalait** (A: F1, F2 · B: 10/2–4, F3, F4 · C: 10/5, F5), és jelölje meg, ami nem világos.
- [ ] **Próbakör nem lesz**, így a scriptek élesben először a ZH-n futnak. Ezért:
  - minden script **korán** induljon, hogy egy hiba még időben kiderüljön;
  - mindegyik lépésnél ott a **kézi tartalék** – ha egy script elhasal, ne javítgasd, válts a kézi útra;
  - a parancsokat innen **másold**, ne gépeld (kivéve a Wazuh VM noVNC konzolját).
- [ ] **Wazuh verzió:** a ZH napján nézd meg itt: <https://documentation.wazuh.com/current/docker/wazuh-container.html>. Ha változott, írd át a repóban:
  - `vm/wazuh-docker.sh` → `WAZUH_VER`
  - `ansible/group_vars/all.yml` → `wazuh_agent_ver`
- [ ] Mindhárman tudjátok, ki mit csinál (lásd lent), és ki milyen gépről dolgozik.

## A ZH első 3 perce – körülnézés a GUI-ban

| Mit nézz meg | Hol | Miért |
|---|---|---|
| Melyik bridge-en van az R1 LAN-ja (192.168.1.0/24)? | R1 → Hardware, Node → System → **Network** | ez lesz az R2 WAN-ja (a doksiban `vmbr1`) |
| Mi az R1 VMID-je, milyen NIC-típusa van, és klónozható-e? | R1 → Hardware, jobb klikk → Clone látszik? | ebből lesz az R2 ([F1](F1-opnsense-halozat.md) A) |
| Létre tudunk-e hozni bridge-et? | Node → System → Network → Create | ha nem, kérdezd az oktatót, van-e kész `vmbr2` / VLAN-aware bridge |
| Melyik storage-ra mehetnek a lemezek, van-e elég hely? (a Wazuh-nak 50 GB) | Datacenter → **Storage**, node → Summary | |
| Megvan-e a Management VM, és melyik bridge-en? | bal oldali fa | ezzel konfiguráljuk az OPNsense-t |
| Melyik VMID-k szabadok? | bal oldali fa | a táblázat 100, 111–141, 900 ID-ket használ |

## Beosztás (3 fő)

A párhuzamosítás a kulcs. Amíg **A** az OPNsense-t húzza fel, **B** és **C** a `vmbr1`-en, az R1 mögött dolgozik, ahol az első perctől van internet.

| Perc | A – OPNsense (F1, F2) | B – LXC-k, SSH, Ansible (F3, F4) | C – monitorozás (F5) |
|---|---|---|---|
| 0–3 | körülnézés (lásd fent), `vmbr2` létrehozása | Debian 12 CT template letöltése (GUI) | Debian netinst ISO letöltése (Download from URL) |
| 3–12 | R1 klónozása → gyári reset → konzolon IP-k (F1 A–C) | golden CT (vmbr1) → konzol: `golden-bootstrap.sh` → template | Wazuh VM létrehozása, Debian telepítés indítása (vmbr1) |
| 12–28 | OPNsense GUI: VLAN-ok, IP-k, DHCP, szabályok (F1 D–G, F2) | 6 klón + hálózat beállítása (a VLAN-ok elkészülte előtt is mehet) | Debian telepítés vége → konzol: `wazuh-docker.sh` (image pull) |
| 28–32 | Management VM → tag 10, ellenőrzés | a klónok gateway/internet ellenőrzése | Zabbix CT konzol: `zabbix-server.sh` |
| 32–45 | nc tesztek (F2) | SSH kulcsok, Teszt config, Ansible telepítés → `site.yml`, `hardening.yml` | Wazuh VM → VLAN20 (GUI + `wazuh-netswitch.sh`) |
| 45–55 | segít, ahol elakadás van | `monitoring.yml` | Zabbix UI: két host kézzel, Wazuh dashboard |
| 55– | **mindenki:** `verify.sh` az Ansible masteren + kézi lista → bemutatás ([90](90-ellenorzes.md)) | | |

## Hasznos tudnivalók

- **Konzolok:** az LXC-k konzolja (Console → **xterm.js**) tud beillesztést, így a hosszú parancsok bemásolhatók. A VM-ek noVNC konzolja ezt nem tudja, ott gépelni kell. Ezért a VM-eken csak egy rövid `wget … | bash` sort kell begépelni.
- **Belépés az LXC-kbe:** Proxmox GUI → CT → Console → `root` / `student`. SSH nem kell hozzá, és akkor is működik, ha a hálózat vagy az SSH rossz.
- **Kényelmesebb terminál:** amint a Management VM a VLAN10-ben van, a termináljából SSH-zz a gépekre (`ssh student@10.0.10.10`, majd `su -`). Ott a másolás-beillesztés is működik.
- **Jelszó mindenhol:** `student`.
