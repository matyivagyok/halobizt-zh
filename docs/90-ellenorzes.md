# 90 – Ellenőrzés és bemutatás

[← 00 Közös](00-kozos.md) · Saját fájlok: [A](A-halozat.md) · [B](B-lxc-ssh-ansible.md) · [C](C-monitoring.md)

A **[JEL 5]** után közösen. Az ellenőrző scriptet **B** futtatja, a kézi listát **mindenki** a saját részére.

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
| F5 – C | Zabbix frontend + 10051, zabbix-agent active + `Server=`, Wazuh dashboard + 1514, wazuh-agent active + kapcsolódott |

A FAIL sort annak a gépnek a gazdája javítja, a saját fájlja végén lévő „Ha elakadsz” táblázat alapján.

## Kézi lista (amit a script nem lát)

- [ ] **A · F1** OPNsense: Interfaces → Overview, mind a 4 VLAN up, 10.0.X.1/24
- [ ] **A · F1** OPNsense: Dnsmasq → Leases, a Management VM és a Teszt (10.0.40.50) megjelenik
- [ ] **A · F2** nc párok ([A / 13](A-halozat.md)): Bastion → Zabbix :10000 **tiltva**, Zabbix → Bastion :10000 OK, Teszt → Ansible :9000 **tiltva**, Bastion → Ansible :9000 OK
- [ ] **A · F2** OPNsense: Firewall → Rules → VLAN40, a 2 Reject a pass **fölött** van
- [ ] **B · F3** Teszten (student): `ssh server1` és `ssh server2` megy; `ssh student@10.0.30.10` közvetlenül elutasítva
- [ ] **C · F5** Zabbix UI: server1 és server2 felvéve, zöld **ZBX**
- [ ] **C · F5** Wazuh dashboard: 2 **Active** agent (server1, server2)

## Bemutatás – mit mutass, feladatonként

| Feladat | Mit mutass | Hogyan |
|---|---|---|
| F1 – A | VLAN interfészek, DHCP leases, internet egy LXC-ből | OPNsense GUI · Teszt konzol: `ip a`, `ping 1.1.1.1` |
| F2 – A | A két tiltás és a két engedett irány | `nc -lvp` / `nc -nv` párok két konzolon + Firewall → Log Files → Live View |
| F3 – B | ProxyJump megy, a közvetlen SSH elutasítva, a jelszó tiltva | Teszt: `ssh server1`, `ssh student@10.0.30.10`, `ssh -o PubkeyAuthentication=no bastion` |
| F4 – B | Inventory, playbook, idempotens futás | `cat inventory.ini site.yml` · `ansible-playbook site.yml` (changed=0) |
| F5 – C | Zabbix hostok, Wazuh agentek | Zabbix UI → Hosts · Wazuh dashboard → Agents |
| mind – B | Összefoglaló | `verify.sh` kimenete |
