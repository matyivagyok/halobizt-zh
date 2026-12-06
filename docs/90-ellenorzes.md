# 90 – Ellenőrzés és bemutatás

[← F5 Zabbix és Wazuh](F5-zabbix-wazuh.md) · Következő: [99 – Hibaelhárítás](99-hibaelharitas.md)

## Automatikus ellenőrzés

Proxmox shell:

```bash
tests/verify.sh
```

A script `pct exec`-kel minden feladatpontot végignéz, és soronként **PASS/FAIL**-t ír ki. Semmit nem módosít, csak ideiglenes `nc` listenereket indít. Futási idő kb. 1 perc. A FAIL sorokhoz nézd meg az adott feladat oldalát vagy a [hibaelhárítást](99-hibaelharitas.md).

## Kézi lista (amit a script nem lát)

- [ ] OPNsense: Interfaces → Overview, mind a 4 VLAN up, 10.0.X.1/24
- [ ] OPNsense: Dnsmasq → Leases, a Management VM és a Teszt (10.0.40.50) megjelenik
- [ ] OPNsense: Firewall → Rules → VLAN40, a 2 Reject a pass **fölött** van
- [ ] Zabbix UI: server1 és server2 felvéve, zöld **ZBX**
- [ ] Wazuh dashboard: 2 **Active** agent (server1, server2)
- [ ] Ansible master: `/home/student/ansible` alatt megvan az inventory és a playbookok

## Bemutatás – mit mutass, feladatonként

| Feladat | Mit mutass | Hogyan |
|---|---|---|
| F1 | VLAN interfészek, DHCP leases, internet egy LXC-ből | OPNsense GUI · `pct enter 141` → `ip a`, `ping 1.1.1.1` |
| F2 | A két tiltás és a két engedett irány | `nc -lvp` / `nc -nv` párok ([F2 táblázat](F2-tuzfal.md#tesztelés-a-feladat-szerint-nc-vel)) + Firewall → Live View |
| F3 | ProxyJump megy, a közvetlen SSH elutasítva, a jelszó tiltva | Teszt: `ssh server1`, `ssh student@10.0.30.10`, `ssh -o PubkeyAuthentication=no bastion` |
| F4 | Inventory, playbook, idempotens futás | `cat inventory.ini site.yml` · `ansible-playbook site.yml` (changed=0) |
| F5 | Zabbix hostok, Wazuh agentek | Zabbix UI → Hosts · Wazuh dashboard → Agents |
