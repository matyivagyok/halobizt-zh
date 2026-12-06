# 99 – Hibaelhárítás

[← 90 Ellenőrzés](90-ellenorzes.md) · [README](../README.md)

A Proxmoxon nincs root: minden gépbe a **GUI konzolon** lépsz be (`root` / `student`), ez akkor is működik, ha a hálózat vagy az SSH rossz.

## Gyakori hibák

| Tünet | Valószínű ok | Megoldás |
|---|---|---|
| Nem lehet bridge-et létrehozni | nincs `Sys.Modify` jog a node-on | kérdezd az oktatót, van-e kész LAN/VLAN bridge |
| Az R1 nem klónozható (nincs jog / template / zárolt) | jogosultság | kérdezd az oktatót; végső esetben OPNsense ISO-ról telepítés (az ISO-t kicsomagolva kell feltölteni, a 8.1-es GUI nem bontja ki a `.bz2`-t) |
| IP-ütközés az R1-gyel a klón indításakor | a klón NIC-jei nem voltak lecsatlakoztatva | [F1](F1-opnsense-halozat.md) A/3 és C/4 |
| A golden CT nem éri el a netet | rossz bridge (nem az R1-é), foglalt 192.168.1.201, rossz gateway | CT → Network → Edit; `ping 192.168.1.1` a konzolon |
| `curl: command not found` a golden CT-ben | a template-ben nincs curl | `apt-get update && apt-get install -y curl` (benne van a doksi sorában) |
| A klónoknak nincs gateway-ük | az OPNsense-ben nincs VLAN / IP / pass szabály, a `vmbr2` nem VLAN-aware, vagy rossz a VLAN tag | [F1](F1-opnsense-halozat.md) E–G; CT → Network ellenőrzése |
| Van gateway, de nincs internet | WAN gateway, Outbound NAT, *Block private networks* a WAN-on | [F1](F1-opnsense-halozat.md) C és E/4 |
| Linked clone nem engedélyezett | jogosultság vagy storage | Full Clone, vagy Create CT + `golden-bootstrap.sh` |
| A Teszt nem 10.0.40.50-et kap | a Dnsmasq Host MAC-je eltér a CT MAC-jétől | CT 141 → Network → MAC összevetése az OPNsense Hosts bejegyzéssel; Teszt konzol: `dhclient -r && dhclient` vagy reboot |
| `ssh-copy-id` a Tesztről nem megy a szerverre | a bastionon még nincs bent a kulcs | előbb `ssh-copy-id bastion`, utána `server1` / `server2` |
| `ansible ping` UNREACHABLE | a kulcs nincs bent, vagy a hálózat rossz | Ansible masteren: `ssh student@10.0.30.10` – kér jelszót? → `ssh-copy-id` újra |
| `ansible ping` permission denied a hardening után | a kulcs nincs bent, a jelszó pedig már tiltva | a cél konzolján: `rm /etc/ssh/sshd_config.d/00-keyonly.conf && systemctl restart ssh`, kulcs másolása, majd `hardening.yml` újra |
| `useradd: group operator exists` | Debianon létezik az `operator` csoport | a `site.yml` már kezeli (`group: operator`) |
| A Zabbix frontend hibát ír | az előre kitöltött `zabbix.conf.php` nem stimmel | `rm /etc/zabbix/web/zabbix.conf.php`, majd varázsló (DB jelszó: student) |
| Az agent ZBX piros | `Hostname` ≠ Host name a UI-ban, vagy rossz IP/port | `grep ^Hostname /etc/zabbix/zabbix_agentd.conf`; `zabbix_get -s IP -k agent.ping` a Zabbix CT-ből |
| A Wazuh dashboard nem jön fel | kevés RAM, a `vm.max_map_count`, vagy még indul | `cd /root/wazuh-docker/single-node && docker compose ps && docker compose logs wazuh.indexer`; min. 8 GB RAM |
| A Wazuh agent nem Active | verzióeltérés (az agent nem lehet újabb), vagy rossz manager cím | `/var/ossec/logs/ossec.log`; `grep -A2 '<server>' /var/ossec/etc/ossec.conf` |
| A Wazuh VM-nek nincs hálója a költözés után | elmaradt a netswitch, vagy rossz a VLAN tag | VM konzol: `bash /root/wazuh-netswitch.sh`; GUI: Network Device vmbr2 / tag 20 |
| A Debian telepítő nem talál mirrort | a vmbr1-en nincs DHCP / rossz kézi IP | kézi hálózat: 192.168.1.202/24, gw 192.168.1.1, DNS 1.1.1.1 |

## Nincs Management VM

A host root nélkül nem lehet SSH-alagutat építeni a Proxmoxon át. Ilyenkor:
- Kérdezd az oktatót: a feladatlap szerint a Management VM biztosított.
- Átmenetileg az OPNsense alapjait (WAN, LAN, IP-k) a konzol menüből be lehet állítani ([F1](F1-opnsense-halozat.md) C), a többihez viszont kell egy böngésző a LAN-on vagy egy VLAN-ban.

## Utolsó mentsvár

- Egy LXC újrahúzása kb. 2 perc: CT → Stop → More → **Remove**, majd újra Clone a 900-ból + hálózat ([10 / 4](10-proxmox-alap.md)). Utána a kulcsok ([F3](F3-ssh-bastion.md)) és az érintett playbook újra.
- Ha egy script félúton megállt: a scriptek újrafuttathatók, a már kész lépéseket átugorják vagy felülírják.
