# halobizt-zh – Hálózat- és rendszerbiztonság gyakorlati ZH

Központi tudástár a ZH-hoz. **Mindenkinek saját utasításfájlja van**, felülről lefelé követve, hogy a ZH hevében ne keveredjenek össze a lépések.

## Ki vagy? Ezt nyisd meg

| Ki | Saját fájl | Feladatok |
|---|---|---|
| **A** | **[A – Hálózat (R2 OPNsense)](docs/A-halozat.md)** | vmbr2 · R1 klón → R2 · VLAN, IP, DHCP, szabályok (F1) · tűzfal + nc tesztek (F2) · Management VM |
| **B** | **[B – LXC-k, SSH, Ansible](docs/B-lxc-ssh-ansible.md)** | golden LXC → 6 klón · SSH kulcsok, ProxyJump, TCP wrappers (F3) · Ansible (F4) · agentek telepítése |
| **C** | **[C – Monitorozás](docs/C-monitoring.md)** | Wazuh VM + Docker · Zabbix Server · Zabbix hostok kézzel · Wazuh agentek (F5) |

**Közös, mindenki olvassa:** [00 – Közös](docs/00-kozos.md) (szabályok, első 3 perc, **jelek**, idővonal, IP-tábla) · a végén [90 – Ellenőrzés és bemutatás](docs/90-ellenorzes.md) · tartalék, ha mégis eltérne valami: [95 – Kurzusanyag és korábbi ZH-k](docs/95-korabbi-zh-k.md).

## A feladat – a ZH 1:1 ez lesz

![A ZH feladatlapja](docs/feladat.png)

**Feltételek:** 100 perc, max. 3 fő. Minden gép **Ubuntu 24.04** (ahogy órán). Saját anyag, internet és AI használható. **Adott:** R1 = `100 (OPNSense1)`, Management VM = `101`. A kapott `103 (Docker)` VM nem működik jól, a Wazuh-nak saját VM-et csinálunk (121). Minden mást nekünk kell felépíteni; az R2 a `102`. Az azonos színű kártyák egy VLAN-ba kerülnek. Jelszó: `student`.

> **A Proxmoxon nincs root és nincs node shell.** A Proxmox-lépések (bridge, VM, LXC, klón, NIC) a webes felületen mennek, scriptek csak a gépeken belül futnak (konzol → `curl … | bash`).

## Jelek (szinkronpontok)

| Jel | Ki → kinek | Jelentése |
|---|---|---|
| **[JEL 0]** | A → B, C | `vmbr2` kész |
| **[JEL 1]** | A → B, C | VLAN-ok, DHCP, szabályok kész, van internet a VLAN-okból |
| **[JEL 2]** | B → A, C | mind a 6 LXC fut a VLAN-jában |
| **[JEL 3]** | C → B | a Zabbix és a Wazuh szerver fut |
| **[JEL 4]** | B → C | az agentek fent vannak a Server1/2-n |
| **[JEL 5]** | bárki | kész a részem → közös ellenőrzés |

## Repó szerkezet

```
README.md                  # ez az oldal
docs/00-kozos.md           # közös: szabályok, első 3 perc, jelek, idővonal, gépek
docs/A-halozat.md          # A saját fájlja
docs/B-lxc-ssh-ansible.md  # B saját fájlja
docs/C-monitoring.md       # C saját fájlja
docs/90-ellenorzes.md      # közös végső ellenőrzés + bemutatás
docs/95-korabbi-zh-k.md    # a kurzus 2026-os anyagai + korábbi ZH-k mintái, gyors átalakítási receptek
docs/feladat.png           # a feladatlap
lxc/golden-bootstrap.sh    # B: golden LXC (csomagok, student + sudo, SSH host kulcs újragenerálás)
lxc/zabbix-server.sh       # C: Zabbix 7.0 LTS + MariaDB + Apache (varázsló nélkül)
vm/wazuh-docker.sh         # C: Docker + wazuh-docker single-node + /root/wazuh-netswitch.sh
ansible/                   # B: site.yml (F4), hardening.yml (F3), monitoring.yml (F5) + inventory
ansible/extra/             # korábbi ZH-minták: user.yml, authkey.yml, pkg.yml (paraméteres)
tests/verify.sh            # B: PASS/FAIL ellenőrzés az Ansible masterről
```

## Verziók

| Komponens | Verzió | Hol állítható |
|---|---|---|
| Proxmox VE | 8.1 (labor) | – |
| OPNsense (R2) | amilyen az R1 (klón + gyári reset) | – |
| LXC template | **ubuntu-24.04-standard** | B / 1 |
| Wazuh VM | új **121**, Ubuntu Server 24.04 (live-server ISO), 8 GB / 4 vCPU / 50 GB | C / 1–3 |
| Zabbix | 7.0 LTS | `lxc/zabbix-server.sh`, `ansible/group_vars/all.yml` |
| Wazuh | 4.14.11 | `vm/wazuh-docker.sh`, `ansible/group_vars/all.yml` – a ZH napján ellenőrizd! |
