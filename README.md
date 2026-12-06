# halobizt-zh – Hálózat- és rendszerbiztonság gyakorlati ZH

Központi tudástár a ZH megírásához: a feladat, a beosztás, és minden lépés sorban, scripttel és kézi tartalékkal együtt.

## A feladat

![A ZH feladatlapja](docs/feladat.png)

**Feltételek:** 100 perc, legfeljebb 3 fő csapatonként. Saját anyag, internet és AI használható. A Proxmox alapállapotban indul: **csak az R1 adott**, minden mást nekünk kell felépíteni. A grafikus Management VM biztosított. Az azonos színű kártyák egy VLAN-ba kerülnek. Laborjelszó: `student`.

## Útmutató – ebben a sorrendben

| # | Oldal | Ki | Hogyan |
|---|---|---|---|
| 00 | [Előkészítés és beosztás](docs/00-elokeszites.md) | mindenki | otthoni teendők, a ZH első 3 perce, idővonal |
| 10 | [Proxmox alap](docs/10-proxmox-alap.md) | A, B, C | vmbr2, golden LXC template, 6 klón, Wazuh VM (script) |
| F1 | [OPNsense és hálózat](docs/F1-opnsense-halozat.md) | A | **kézi**: VM, telepítés, VLAN-ok, IP-k, DHCP, pass szabályok |
| F2 | [Tűzfal – R2](docs/F2-tuzfal.md) | A | **kézi**: 2 Reject szabály + nc tesztek |
| F3 | [SSH és bastion](docs/F3-ssh-bastion.md) | B | kulcsok (script), TCP wrappers + kulcs-only (Ansible) |
| F4 | [Ansible master](docs/F4-ansible.md) | B | inventory + playbookok |
| F5 | [Zabbix és Wazuh](docs/F5-zabbix-wazuh.md) | C | szerverek (script), agentek (Ansible), Zabbix hostok (kézi) |
| 90 | [Ellenőrzés és bemutatás](docs/90-ellenorzes.md) | mindenki | `tests/verify.sh` + kézi lista + mit mutass |
| 99 | [Hibaelhárítás](docs/99-hibaelharitas.md) | – | gyakori hibák, SSH-alagút ha nincs Management VM |

## A lényeg egy bekezdésben

Amíg **A** kézzel felhúzza és beállítja az OPNsense-t (kb. 25 perc), **B** és **C** már az R1 mögötti hálón (`vmbr1`) dolgozik, ahol az első perctől van internet. B felépít egy golden LXC template-et, C cloud image-ből elindítja a Wazuh VM-et, és azonnal indul a Docker image-ek letöltése. Amikor a VLAN-ok készen vannak, a 6 LXC klónozása 2 perc. Az F3–F5 Ansible playbookokkal megy, a végén a `tests/verify.sh` minden pontot PASS/FAIL-lel ellenőriz.

## Gyors parancslista (Proxmox shell, rootként)

```bash
cd /root && wget -qO- https://github.com/matyivagyok/halobizt-zh/archive/refs/heads/main.tar.gz | tar xz
cd halobizt-zh-main && chmod +x proxmox/*.sh tests/*.sh && nano config.env

proxmox/00-bridge.sh          # A   vmbr2 VLAN-aware            -> utána F1, F2 kézzel
proxmox/10-golden-lxc.sh      # B   golden template (vmbr1)
proxmox/30-wazuh-vm.sh        # C   Wazuh VM (vmbr1) -> konzol: wazuh-docker.sh
# --- amikor az OPNsense VLAN-ok készen vannak ---
proxmox/20-clone-lxcs.sh      # B   6 LXC a VLAN-okba
proxmox/31-wazuh-move.sh      # C   Wazuh -> VLAN20 -> konzol: wazuh-netswitch.sh
proxmox/40-ssh-keys.sh        # B   kulcsok, sudo, Teszt ProxyJump
proxmox/41-ansible-master.sh  # B   ansible + playbookok a masterre
proxmox/50-zabbix-server.sh   # C   Zabbix Server
# Ansible masteren: site.yml, hardening.yml, monitoring.yml
# Zabbix UI: server1, server2 kézzel
tests/verify.sh               # mindenki
```

## Repó szerkezet

```
README.md                  # ez az oldal
config.env                 # minden változó egy helyen (VMID, IP, bridge, verziók)
docs/                      # lépésenkénti útmutatók (00, 10, F1–F5, 90, 99) + feladat.png
proxmox/                   # a Proxmox hoston fut, rootként
  lib.sh                   #   közös függvények
  00-bridge.sh             #   vmbr2 VLAN-aware
  10-golden-lxc.sh         #   alap LXC template (vmbr1-en, internettel)
  20-clone-lxcs.sh         #   6 LXC klónozása a végleges VLAN-okba
  30-wazuh-vm.sh           #   Wazuh VM cloud image-ből (vmbr1-en)
  31-wazuh-move.sh         #   Wazuh VM NIC -> VLAN20
  40-ssh-keys.sh           #   kulcsok, sudo, Teszt ProxyJump config
  41-ansible-master.sh     #   ansible telepítés + ansible/ másolása a masterre
  50-zabbix-server.sh      #   lxc/zabbix-server.sh futtatása a Zabbix CT-ben
lxc/zabbix-server.sh       # Zabbix 7.0 LTS + MariaDB + Apache (varázsló nélkül)
vm/wazuh-docker.sh         # Docker + wazuh-docker single-node + netswitch script
ansible/                   # site.yml (F4), hardening.yml (F3), monitoring.yml (F5)
tests/verify.sh            # minden feladat PASS/FAIL ellenőrzése
```

## Verziók

| Komponens | Verzió | Hol állítható |
|---|---|---|
| Proxmox VE | 8.x | – |
| OPNsense | 26.7 | [F1](docs/F1-opnsense-halozat.md) A lépés |
| LXC template | debian-12-standard | `config.env` |
| Zabbix | 7.0 LTS | `config.env`, `ansible/group_vars/all.yml` |
| Wazuh | 4.14.11 | `config.env`, `ansible/group_vars/all.yml` – a ZH napján ellenőrizd! |
