# 99 – Hibaelhárítás

[← 90 Ellenőrzés](90-ellenorzes.md) · [README](../README.md)

## Gyakori hibák

| Tünet | Valószínű ok | Megoldás |
|---|---|---|
| A golden CT nem éri el a netet | rossz `WAN_BR` / `GOLDEN_TEMP_IP` / `TEMP_GW`, vagy az IP foglalt | `config.env` javítása, `pct destroy 900`, újrafuttatás |
| A klónoknak nincs gateway-ük | az OPNsense-ben nincs VLAN / IP / pass szabály, vagy a `vmbr2` nem VLAN-aware | [F1](F1-opnsense-halozat.md) E–G, `ip -d link show vmbr2` |
| Van gateway, de nincs internet | WAN gateway, Outbound NAT, *Block private networks* a WAN-on | [F1](F1-opnsense-halozat.md) C és E/4 |
| `pct clone` hiba | a storage nem tud linked clone-t | `CLONE_FULL=1` a `config.env`-ben |
| A Teszt nem 10.0.40.50-et kap | a Dnsmasq Host bejegyzés MAC-je eltér | `pct config 141 \| grep net0` → MAC összevetése az OPNsense-ben |
| `ansible ping` UNREACHABLE | nem futott le a `40-ssh-keys.sh`, vagy rossz a hálózat | `proxmox/40-ssh-keys.sh` újra; a Teszt `ssh server1` megy? |
| `ansible ping` permission denied a hardening után | a kulcs nincs bent, a jelszó pedig már tiltva | `pct enter <id>` → `/home/student/.ssh/authorized_keys` |
| `useradd: group operator exists` | Debianon létezik az `operator` csoport | a `site.yml` már kezeli (`group: operator`) |
| A Zabbix frontend hibát ír | az előre kitöltött `zabbix.conf.php` nem stimmel | `rm /etc/zabbix/web/zabbix.conf.php`, majd varázsló (DB jelszó: student) |
| Az agent ZBX piros | `Hostname` ≠ Host name a UI-ban, vagy rossz IP/port | `grep ^Hostname /etc/zabbix/zabbix_agentd.conf`; `zabbix_get -s IP -k agent.ping` |
| A Wazuh dashboard nem jön fel | kevés RAM, a `vm.max_map_count`, vagy még indul | `docker compose ps`, `docker compose logs wazuh.indexer`; min. 8 GB RAM |
| A Wazuh agent nem Active | verzióeltérés (az agent nem lehet újabb), vagy rossz manager cím | `/var/ossec/logs/ossec.log`; `grep -A2 '<server>' /var/ossec/etc/ossec.conf` |
| A Wazuh VM-nek nincs hálója a költözés után | elmaradt a `wazuh-netswitch.sh` | VM konzol: `sudo bash /root/wazuh-netswitch.sh` |

## Nincs Management VM

Ha mégsem kaptok Management VM-et, a webes felületeket (OPNsense, Zabbix, Wazuh) a saját gépetekről, SSH-alagúton értek el. Ehhez a Proxmox host ideiglenes IP-t kap az OPNsense LAN-ján (reboot után eltűnik):

```bash
# Proxmox host shell
ip addr add 10.0.0.2/24 dev vmbr2
ip route add 10.0.0.0/16 via 10.0.0.1          # a VLAN-ok az OPNsense-en át

# a saját gépről
ssh -L 8443:10.0.0.1:443 -L 8080:10.0.20.10:80 -L 9443:10.0.20.20:443 root@<proxmox-ip>
```

Böngészőben:
- https://127.0.0.1:8443 → OPNsense
- http://127.0.0.1:8080/zabbix → Zabbix
- https://127.0.0.1:9443 → Wazuh

Az OPNsense LAN-ján alapból van „allow any” szabály, a VLAN-okon pedig a saját pass szabályaink engedik a forgalmat.

## Utolsó mentsvár

- Minden LXC-be be lehet lépni a Proxmox shellből: `pct enter <VMID>`.
- Egy LXC újrahúzása 1 perc: `pct stop <id> && pct destroy <id>`, majd `proxmox/20-clone-lxcs.sh` (a meglévőket kihagyja). Utána a `40-ssh-keys.sh` és az érintett playbook újra.
