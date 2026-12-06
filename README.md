# halobizt-zh – Hálózat- és rendszerbiztonság gyakorlati ZH

Központi tudástár a ZH megírásához: a feladat, a beosztás, és minden lépés sorban, kézi tartalékkal együtt.

## A feladat

![A ZH feladatlapja](docs/feladat.png)

**Feltételek:** 100 perc, legfeljebb 3 fő csapatonként. Saját anyag, internet és AI használható. A Proxmox alapállapotban indul: **csak az R1 adott**, minden mást nekünk kell felépíteni. A grafikus Management VM biztosított. Az azonos színű kártyák egy VLAN-ba kerülnek. Laborjelszó: `student`.

> **A Proxmoxon nincs root és nincs node shell.** Minden Proxmox-szintű lépés (bridge, VM, LXC, klón, hálózati kártya) a **webes felületen** megy. Scriptek csak a vendéggépeken belül futnak (konzol → `curl … | bash`), meg az Ansible masteren.

## Útmutató – ebben a sorrendben

| # | Oldal | Ki | Hogyan |
|---|---|---|---|
| 00 | [Előkészítés és beosztás](docs/00-elokeszites.md) | mindenki | otthoni teendők, az első 3 perc, idővonal |
| 10 | [Proxmox alap](docs/10-proxmox-alap.md) | A, B, C | **GUI**: vmbr2, golden LXC → 6 klón, Wazuh VM (Debian netinst) |
| F1 | [OPNsense és hálózat](docs/F1-opnsense-halozat.md) | A | **kézi**: R1 klónozása + gyári reset, VLAN-ok, IP-k, DHCP, pass szabályok |
| F2 | [Tűzfal – R2](docs/F2-tuzfal.md) | A | **kézi**: 2 Reject szabály + nc tesztek |
| F3 | [SSH és bastion](docs/F3-ssh-bastion.md) | B | kulcsok (`ssh-copy-id`), Teszt ProxyJump, TCP wrappers + kulcs-only (Ansible) |
| F4 | [Ansible master](docs/F4-ansible.md) | B | ansible + playbookok a GitHubról, futtatás |
| F5 | [Zabbix és Wazuh](docs/F5-zabbix-wazuh.md) | C | szerverek (konzol scripttel), agentek (Ansible), Zabbix hostok (kézi) |
| 90 | [Ellenőrzés és bemutatás](docs/90-ellenorzes.md) | mindenki | `verify.sh` az Ansible masteren + kézi lista + mit mutass |
| 99 | [Hibaelhárítás](docs/99-hibaelharitas.md) | – | tünet → ok → megoldás |

## A lényeg egy bekezdésben

Amíg **A** az R1-et klónozza, gyári alapra állítja, és kézzel beállítja R2-nek (kb. 20 perc), **B** és **C** már az R1 mögötti hálón (`vmbr1`) dolgozik, ahol az első perctől van internet. B egy golden LXC-t készít (egy script a konzolon), template-té alakítja, és GUI-ból klónozza a 6 gépet. C Debian netinstről telepíti a Wazuh VM-et, és indítja a Docker stacket, ez a leghosszabb letöltés. Amikor az OPNsense VLAN-ok készen vannak, a klónoknak és a Wazuh-nak már csak a hálózata változik. Az F3–F5 Ansible playbookokkal megy, a végén az Ansible masteren futó `verify.sh` PASS/FAIL-lel ellenőriz.

## Konzolba másolandó sorok

| Hol (GUI konzol, root) | Parancs |
|---|---|
| golden CT (900) | `apt-get update && apt-get install -y curl && curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/lxc/golden-bootstrap.sh \| bash` |
| Wazuh VM (121) – gépelni kell | `wget -qO- https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/vm/wazuh-docker.sh \| bash` |
| Wazuh VM, a NIC áthelyezése után | `bash /root/wazuh-netswitch.sh` |
| Zabbix CT (120) | `curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/lxc/zabbix-server.sh \| bash` |
| Ansible master (111), student | `curl -fsSL https://github.com/matyivagyok/halobizt-zh/archive/refs/heads/main.tar.gz \| tar xz --strip-components=2 halobizt-zh-main/ansible` (a `~/ansible`-ban) |
| Ansible master (111), student | `curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/tests/verify.sh \| bash` |

## Repó szerkezet

```
README.md                  # ez az oldal
docs/                      # lépésenkénti útmutatók (00, 10, F1–F5, 90, 99) + feladat.png
lxc/golden-bootstrap.sh    # golden LXC: csomagok, student + sudo, SSH host kulcs újragenerálás
lxc/zabbix-server.sh       # Zabbix 7.0 LTS + MariaDB + Apache (varázsló nélkül)
vm/wazuh-docker.sh         # Docker + wazuh-docker single-node + /root/wazuh-netswitch.sh
ansible/                   # site.yml (F4), hardening.yml (F3), monitoring.yml (F5) + inventory
tests/verify.sh            # PASS/FAIL ellenőrzés az Ansible masterről
```

## Verziók

| Komponens | Verzió | Hol állítható |
|---|---|---|
| Proxmox VE | 8.1 (labor) | – |
| OPNsense | amilyen az R1 (klón) | [F1](docs/F1-opnsense-halozat.md) A lépés |
| LXC template | debian-12-standard | [10](docs/10-proxmox-alap.md) 2. lépés |
| Wazuh VM OS | Debian netinst (aktuális) | [10](docs/10-proxmox-alap.md) 5. lépés |
| Zabbix | 7.0 LTS | `lxc/zabbix-server.sh`, `ansible/group_vars/all.yml` |
| Wazuh | 4.14.11 | `vm/wazuh-docker.sh`, `ansible/group_vars/all.yml` – a ZH napján ellenőrizd! |
