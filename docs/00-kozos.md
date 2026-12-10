# 00 – Közös: szabályok, első 3 perc, idővonal, jelek

[← README](../README.md)

Ezt **mindenki** olvassa el. Utána **csak a saját fájlodat** kövesd:

| Ki | Fájl | Feladatok |
|---|---|---|
| **A** | [A – Hálózat (R2 OPNsense)](A-halozat.md) | F1, F2 + vmbr2 + Management VM |
| **B** | [B – LXC-k, SSH, Ansible](B-lxc-ssh-ansible.md) | 6 LXC + F3 + F4 + agentek telepítése (Ansible) |
| **C** | [C – Monitorozás (Zabbix, Wazuh)](C-monitoring.md) | Wazuh VM + F5 szerveroldal + Zabbix hostok |

## Otthon, a ZH előtt

- [ ] Mindenki olvassa végig **ezt a fájlt és a sajátját**, és jelölje meg, ami nem világos.
- [ ] A ZH napján valaki nézze meg a Wazuh verziót: <https://documentation.wazuh.com/current/docker/wazuh-container.html>. Ha nem 4.14.11, írja át a `vm/wazuh-docker.sh` (`WAZUH_VER`) és az `ansible/group_vars/all.yml` (`wazuh_agent_ver`) fájlban, és pusholja.

## Szabályok a ZH alatt

- **A Proxmoxon nincs root és nincs node shell.** Minden Proxmox-lépés a webes felületen megy, scriptek csak a gépeken belül futnak (konzol → `curl … | bash`).
- **Jelszó mindenhol:** `student`.
- **A parancsokat másold, ne gépeld.** Az LXC-k konzolja (Console → **xterm.js**) tud beillesztést. A VM-ek noVNC konzolja nem, ott gépelni kell.
- **Fekete LXC konzol:** nyomj Enter-t. Ha így is fekete marad: CT → Options → **Console mode: `shell`**, majd nyisd újra a konzolt.
- **Ha egy script elhasal, ne javítgasd.** Válts a fájlodban lévő kézi tartalékra, és szólj.
- **Próbakör nem volt**, a scriptek élesben először most futnak. Ezért mindent korán indítsunk.
- **Ne nyúlj más gépéhez.** Ha segíteni kell, szólj annak, akié.

## Az első 3 perc – körülnézés (párhuzamosan)

| Ki | Mit néz meg | Hol |
|---|---|---|
| A | R1 = 100 (OPNSense1)? Van-e már 102 (OPNSense2)? Melyik bridge az R1 LAN-ja (várhatóan `vmbr1`), milyen a NIC-típus? Van-e accounthoz tartozó bridge, vagy létrehozható-e? | 100 → Hardware · Node → System → Network |
| B | Melyik storage-ra mehetnek a lemezek, mennyi a szabad hely? Szabadok-e a 111–141 és a 900-as ID-k? | Datacenter → Storage · bal oldali fa |
| C | Megvan-e a Management VM (101)? Szabad-e a 121-es ID, van-e 50 GB hely a Wazuh-nak? Megvan-e már az Ubuntu Server 24.04 ISO? (A kapott 103 „Docker” VM nem jó, ne használd.) | bal oldali fa · Storage → ISO Images |

Ha az R1 LAN bridge-e **nem** `vmbr1`, vagy A egy meglévő, accounthoz tartozó bridge-et használ `vmbr2` helyett, mindenki fejben cserélje ki a saját fájljában.

> **A ZH 1:1 a [feladatlap](feladat.png) lesz**, változtatás nélkül. A [95 – Kurzusanyag és korábbi ZH-k](95-korabbi-zh-k.md) csak tartalék arra az esetre, ha egy részlet mégis eltérne.

## Jelek – ki kinek szól

Ezek a csapat szinkronpontjai. A fájlokban **[JEL n]** jelöli, hol kell szólni vagy várni.

| Jel | Ki adja | Kinek | Jelentése |
|---|---|---|---|
| **[JEL 0]** | A | B, C | `vmbr2` (VLAN-aware) létrehozva |
| **[JEL 1]** | A | B, C | VLAN-ok + DHCP + engedélyező szabályok készen, a VLAN-okból van internet. A Management VM a VLAN10-ben van. |
| **[JEL 2]** | B | A, C | Mind a 6 LXC fut a saját VLAN-jában, van internetük |
| **[JEL 3]** | C | B | A Zabbix Server és a Wazuh Server fut (10.0.20.10, 10.0.20.20) |
| **[JEL 4]** | B | C | A Zabbix és Wazuh agentek telepítve a Server1/2-n (`monitoring.yml` lefutott) |
| **[JEL 5]** | bárki | mindenki | Kész a részem → közös ellenőrzés ([90](90-ellenorzes.md)) |

## Idővonal

| Perc | A | B | C |
|---|---|---|---|
| 0–3 | körülnézés | körülnézés | körülnézés |
| 3–5 | `vmbr2` → **[JEL 0]** | Ubuntu 24.04 CT template letöltése | Ubuntu Server 24.04 ISO letöltése |
| 5–12 | R2 (102): klón/meglévő → gyári reset → konzolos IP-k | golden CT → bootstrap → template | Wazuh VM (121) létrehozása, Ubuntu telepítés |
| 12–28 | OPNsense GUI: VLAN, IP, DHCP, szabályok, F2 → **[JEL 1]** | 6 klón + hálózatuk | Ubuntu vége → `wazuh-docker.sh` (hosszú letöltés) |
| 28–35 | vár **[JEL 2]**-re | klónok ellenőrzése → **[JEL 2]** | Wazuh VM → VLAN20 · Zabbix script |
| 35–45 | nc tesztek (F2) | kulcsok, Teszt config, Ansible, `site.yml`, `hardening.yml` | UI-k ellenőrzése → **[JEL 3]** |
| 45–55 | segít | `monitoring.yml` → **[JEL 4]** | Zabbix hostok kézzel, Wazuh agentek |
| 55– | **[JEL 5]** → közös ellenőrzés és bemutatás ([90](90-ellenorzes.md)) | | |

## A Management VM közös

Ha mégsem kapunk Management VM-et: azonnal szóljatok az oktatónak (a feladatlap szerint biztosított). Host root nélkül nem lehet SSH-alagutat építeni, böngésző nélkül pedig az OPNsense GUI nem érhető el.


A Management VM-en egyetlen grafikus felület van. **A** használja az OPNsense beállítására (kb. a 30. percig), utána **C** a Zabbix és a Wazuh webes felületére. A Proxmox GUI-ban több ember is megnyithatja ugyanazt a konzolt, de az egér és a billentyűzet közös, ezért beszéljétek meg, ki használja éppen.

## Gépek és címek (mindenkinek)

**Operációs rendszer mindenhol Ubuntu 24.04**: az LXC-k az `ubuntu-24.04-standard` template-ből, a Wazuh VM Ubuntu Server 24.04-ről, ahogy órán is. Az azonos színű kártyák egy VLAN-ba kerülnek: kék = 10, zöld = 20, lila = 30, narancs = 40.

| Gép | VMID | Bridge / VLAN tag | IP | Ki csinálja |
|---|---|---|---|---|
| R1 OPNSense1 | **100** (adott) | WAN: uplink · LAN: `vmbr1` | 192.168.1.1 | – |
| R2 OPNSense2 | **102** | net0 `vmbr1` · net1 `vmbr2` (tag nélkül) | 192.168.1.50 · 10.0.0.1 · 10.0.X.1 | A |
| Management VM | **101** (adott, 4 GB, most `vmbr1`) | → `vmbr2` / 10 | DHCP | A |
| Ansible master | 111 | `vmbr2` / 10 | 10.0.10.10 | B |
| Zabbix Server | 120 | `vmbr2` / 20 | 10.0.20.10 | B (klón), C (telepítés) |
| Wazuh Server | **121** (új VM; a kapott 103 „Docker” nem jó) | → `vmbr2` / 20 (eleinte `vmbr1`) | 10.0.20.20 (eleinte 192.168.1.202 vagy R1 DHCP) | C |
| Server1 | 130 | `vmbr2` / 30 | 10.0.30.10 | B |
| Server2 | 131 | `vmbr2` / 30 | 10.0.30.20 | B |
| Bastion | 140 | `vmbr2` / 40 | 10.0.40.10 | B |
| Teszt | 141 | `vmbr2` / 40 | DHCP → 10.0.40.50 (MAC `BC:24:11:40:00:50`) | B |
| golden template | 900 | `vmbr1` | 192.168.1.201 | B |
