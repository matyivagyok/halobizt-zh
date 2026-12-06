# 90 – Ellenőrzés és bemutatás

[← F5 Zabbix és Wazuh](F5-zabbix-wazuh.md) · Következő: [99 – Hibaelhárítás](99-hibaelharitas.md)

## Automatikus ellenőrzés – az Ansible masterről

Ansible master (111) konzol → `su - student`:

```bash
curl -fsSL https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/tests/verify.sh | bash
```

A script soronként **PASS/FAIL**-t ír ki, semmit nem módosít, a futási idő kb. 1 perc. Amit az Ansible masterről lát:

| Blokk | Mit néz |
|---|---|
| F1 | saját IP, gateway, internet, DNS, minden VLAN gateway és minden gép (a Teszt 10.0.40.50-en) pingelhető |
| F2 | ami innen mérhető (a tiltásokat lásd lent, kézzel) |
| F3 | jelszavas belépés tiltva a Server1/2/Bastionon, `hosts.allow`/`hosts.deny`, sudo |
| F4 | inventory és csoportok, `ansible ping`, htop/curl/operator, apache active+enabled + HTTP 200, tmux |
| F5 | Zabbix frontend + 10051, zabbix-agent active + `Server=`, Wazuh dashboard + 1514, wazuh-agent active + kapcsolódott |

A FAIL sorokhoz nézd meg az adott feladat oldalát vagy a [hibaelhárítást](99-hibaelharitas.md).

## Kézi lista (amit a script nem lát)

- [ ] **F1** OPNsense: Interfaces → Overview, mind a 4 VLAN up, 10.0.X.1/24
- [ ] **F1** OPNsense: Dnsmasq → Leases, a Management VM és a Teszt (10.0.40.50) megjelenik
- [ ] **F2** nc párok ([táblázat](F2-tuzfal.md#tesztelés-a-feladat-szerint-nc-vel)): Bastion → Zabbix :10000 **tiltva**, Zabbix → Bastion :10000 OK, Teszt → Ansible :9000 **tiltva**, Bastion → Ansible :9000 OK
- [ ] **F2** OPNsense: Firewall → Rules → VLAN40, a 2 Reject a pass **fölött** van
- [ ] **F3** Teszten (student): `ssh server1` és `ssh server2` megy; `ssh student@10.0.30.10` közvetlenül elutasítva
- [ ] **F5** Zabbix UI: server1 és server2 felvéve, zöld **ZBX**
- [ ] **F5** Wazuh dashboard: 2 **Active** agent (server1, server2)

## Bemutatás – mit mutass, feladatonként

| Feladat | Mit mutass | Hogyan |
|---|---|---|
| F1 | VLAN interfészek, DHCP leases, internet egy LXC-ből | OPNsense GUI · Teszt konzol: `ip a`, `ping 1.1.1.1` |
| F2 | A két tiltás és a két engedett irány | `nc -lvp` / `nc -nv` párok két konzolon + Firewall → Log Files → Live View |
| F3 | ProxyJump megy, a közvetlen SSH elutasítva, a jelszó tiltva | Teszt: `ssh server1`, `ssh student@10.0.30.10`, `ssh -o PubkeyAuthentication=no bastion` |
| F4 | Inventory, playbook, idempotens futás | `cat inventory.ini site.yml` · `ansible-playbook site.yml` (changed=0) |
| F5 | Zabbix hostok, Wazuh agentek | Zabbix UI → Hosts · Wazuh dashboard → Agents |
| mind | Összefoglaló | `verify.sh` kimenete |
