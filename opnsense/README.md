# OPNsense `config.xml` – otthoni előkészítés

A cél: a ZH-n az OPNsense friss telepítése után egyetlen visszaállítással (restore) meglegyen minden 01-es és 02-es beállítás.
A `config.xml`-t nekünk kell elkészíteni egy futó OPNsense-en. A fájl ebbe a mappába kerül: `opnsense/config.xml`.

## 1. Otthoni VM – pontosan úgy, mint a ZH-n

- Ugyanazzal a scripttel: `proxmox/01-opnsense-vm.sh`. **virtio** NIC-ek, net0 = WAN, net1 = LAN, így a nevük `vtnet0` és `vtnet1` lesz.
- Ugyanaz az OPNsense verzió (`OPNSENSE_VER` a `config.env`-ben).
- Internet nem kell hozzá: a WAN-ra a ZH értékeit írd be akkor is, ha otthon nem működnek.

## 2. Beállítások (a feladatlap 01-es és 02-es pontja)

- [ ] System → Settings → General: hostname `R2`, DNS `1.1.1.1`
- [ ] System → Access → Users: root jelszó `student`
- [ ] Interfaces → WAN: static `192.168.1.50/24`, gateway `192.168.1.1`; **Block private networks** és **Block bogon networks** pipa KI
- [ ] Interfaces → LAN: `10.0.0.1/24`
- [ ] Interfaces → Devices → VLAN: parent `vtnet1`, tag 10, 20, 30, 40
- [ ] Interfaces → Assignments: 4 új interfész, nevük `VLAN10` … `VLAN40`, Enable, static `10.0.X.1/24`
- [ ] Services → Dnsmasq DNS & DHCP → General: Enable, Interface: LAN + VLAN10–40 (a DNS port maradjon az alapértelmezett, a DNS-t az Unbound adja)
- [ ] Dnsmasq → DHCP ranges: VLAN-onként `10.0.X.150` – `10.0.X.200`
- [ ] Dnsmasq → Hosts: `teszt`, IP `10.0.40.50`, HW address `BC:24:11:40:00:50` (ezt a MAC-et a `20-clone-lxcs.sh` adja a Teszt gépnek)
- [ ] Firewall → Rules → VLAN10, VLAN20, VLAN30, VLAN40: Pass, any, source `VLANx net`, destination any
- [ ] Firewall → Rules → VLAN40, a pass szabály **fölé**:
  - Reject, TCP, src `VLAN40 net`, dst `VLAN20 net`, port `10000`, Log ✓
  - Reject, TCP, src `10.0.40.50`, dst `10.0.10.10`, port `9000`, Log ✓
- [ ] Firewall → NAT → Outbound: Automatic

## 3. Export

System → Configuration → Backups → **Download configuration** (titkosítás nélkül) → mentsd ide: `opnsense/config.xml`.

> A fájlban jelszó-hashek vannak (laborjelszó). Nyilvános repóban ez a ZH szempontjából nem gond, máshol ne használd újra.

## 4. Próba otthon

Telepíts egy **friss** OPNsense-t → állítsd vissza a `config.xml`-t → reboot → ellenőrizd: Interfaces → Overview (4 VLAN up), Dnsmasq leases, Firewall rules.

## 5. A ZH-n

1. `proxmox/01-opnsense-vm.sh` → telepítés a konzolon → `qm set 100 --ide2 none`
2. Konzol menü 2): LAN `10.0.0.1/24`, DHCP igen (hogy a Management VM címet kapjon)
3. A Management VM NIC-je `vmbr2`-n, **tag nélkül** → böngészőben: `https://raw.githubusercontent.com/matyivagyok/halobizt-zh/main/opnsense/config.xml` → Mentés másként
4. `https://10.0.0.1` → System → Configuration → Backups → Restore → config.xml → Restore → reboot
5. Management VM NIC → tag `10` → `https://10.0.10.1`

**Ha a visszaállítás után nincsenek interfészek:** a konzolon az 1) Assign menüben ellenőrizd a `vtnet0`/`vtnet1` párosítást. Végső esetben ott a kézi út a runbook doc 01-es részében (~15 perc).
