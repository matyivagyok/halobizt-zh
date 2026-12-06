# F1 – OPNsense és hálózat (KÉZI)

[← 10 Proxmox alap](10-proxmox-alap.md) · Következő: [F2 – Tűzfal](F2-tuzfal.md)

Az OPNsense-hez nincs script, mindent kézzel csinálunk. Az R2 **az R1 klónja**, gyári alapállapotra visszaállítva, így nincs ISO és telepítés. **Felelős: A. Cél: kb. 20 perc** (klón + reset 5 perc, konfiguráció 15 perc).

**A feladat:** az R2-n 4 VLAN (10, 20, 30, 40), az interfészek címe 10.0.X.1/24, minden VLAN-ban DHCP a 10.0.X.150–200 tartományból, és minden gép éri el az internetet.

## A. Az R1 klónozása

1. Nézd meg az R1 VMID-jét, és hogy milyen hálózati kártyái vannak (VM → **Hardware**).
2. Jobb klikk az R1-en → **Clone**:
   - VM ID: **`100`** (ha foglalt, egy szabad ID), Name: `opnsense-r2`
   - Mode: **Full Clone** (független másolat), Target storage: ahol van hely
3. **Indítás ELŐTT** a klón (100) → **Hardware**:
   - **net0** → Edit: Bridge **`vmbr1`**, VLAN Tag üres, **Disconnect ✓** → ez lesz a WAN
   - **net1** → Edit: Bridge **`vmbr2`**, VLAN Tag üres (trunk), **Disconnect ✓** → ez lesz a LAN. Ha nincs net1: **Add → Network Device**, ugyanígy.
   - Ha az R1-nek több NIC-je van, a fölöslegeseket a klónból töröld (Remove).
   - **Options → Start at boot:** Yes

   **Miért Disconnect?** A klón az R1 teljes konfigurációjával indul (ugyanazok az IP-k). Ha rögtön hálózatra kerülne, ütközne az R1-gyel. A kártyákat csak a reset és az új IP-k után kötjük vissza (C/4).

4. **Start** → **Console**.

## B. Gyári alapállapot

1. Belépés: `root` / az R1 jelszava (valószínűleg `student`, a laborjelszó).
2. Konzol menü: **4) Reset to factory defaults** → `y` → a gép újraindul.
3. Reset után a belépés: **`root` / `opnsense`** (gyári jelszó).
4. Ha bootoláskor interfész-kiosztást kér (mert a gyári konfig más NIC-neveket vár), ott rögtön csináld meg a C/1 lépést.

> A NIC-ek neve a kártya típusától függ: VirtIO → `vtnet0`, `vtnet1`; Intel E1000 → `em0`, `em1`. A net0 mindig a kisebb sorszámú. Lent `vtnet`-tel írom, E1000 esetén `em`-et válassz.

## C. Interfészek és IP-k a konzolon

1. **1) Assign interfaces**
   - *Do you want to configure LAGGs now?* → `n`
   - *Do you want to configure VLANs now?* → `n` (ezeket a GUI-ban csináljuk)
   - WAN interface: **`vtnet0`**, LAN interface: **`vtnet1`**, opcionális: Enter (nincs) → `y`
2. **2) Set interface IP address**
   - **WAN** (2): DHCP? `n` → IPv4: **`192.168.1.50`**, subnet bit count: **`24`**, upstream gateway: **`192.168.1.1`**, gateway DNS-nek? `y`. IPv6: `n`, nincs. HTTP-re váltás: `n`.
   - **LAN** (1): DHCP? `n` → **`10.0.0.1`** / **`24`**, gateway: Enter (nincs), IPv6: `n`. **DHCP server on LAN: `y`**, tartomány pl. `10.0.0.100`–`10.0.0.200`. Ez kell ahhoz, hogy a Management VM címet kapjon.
3. Ellenőrizd a konzol fejlécében: `WAN (vtnet0) -> 192.168.1.50`, `LAN (vtnet1) -> 10.0.0.1`.
4. **Most kösd vissza a kártyákat:** Proxmox GUI → VM 100 → Hardware → net0 és net1 → Edit → **Disconnect ✗**.
5. **7) Ping host** → `1.1.1.1`. Ha válaszol, az R2 kijut az internetre.

## D. Belépés a GUI-ba

1. A Management VM NIC-je legyen a **`vmbr2`**-n, **tag nélkül**. A VM-ben újítsd meg a DHCP-t (vagy indítsd újra a hálózatot), 10.0.0.x címet kell kapnia.
2. Böngészőben: **https://10.0.0.1** (a tanúsítvány-figyelmeztetést fogadd el) → `root` / `opnsense`. Érdemes rögtön átírni `student`-re: System → Access → Users → root.
3. Az első belépéskor elindul a **setup wizard**. Ugord át: bal felül az OPNsense logóra kattintva kilépsz belőle. Ha végigmész rajta, a WAN és a LAN beállításai maradjanak a fentiek.

## E. VLAN-ok, interfészek, címek

1. **Interfaces → Devices → VLAN** → **+** négyszer:

   | Parent | VLAN tag | Description |
   |---|---|---|
   | `vtnet1` | 10 | VLAN10 |
   | `vtnet1` | 20 | VLAN20 |
   | `vtnet1` | 30 | VLAN30 |
   | `vtnet1` | 40 | VLAN40 |

   Ezután **Apply**.

2. **Interfaces → Assignments**: a *New interface* listából vedd fel egyenként a 4 VLAN eszközt (**+** / Add), majd **Save**. OPT1–OPT4 néven jelennek meg.
3. Interfészenként (Interfaces → **[OPT1]** …):
   - **Enable** ✓, Description: `VLAN10` (… `VLAN40`)
   - IPv4 Configuration Type: **Static IPv4**
   - IPv4 address: **`10.0.10.1`** / **`24`** (ugyanígy 10.0.20.1, 10.0.30.1, 10.0.40.1)
   - Save → **Apply changes**
4. **Interfaces → WAN**: **Block private networks** és **Block bogon networks** pipa **KI**, mert a WAN maga is privát tartomány → Save → Apply.

## F. DHCP (Dnsmasq)

**Services → Dnsmasq DNS & DHCP**

1. **General**: *Enable* ✓, Interface: **LAN, VLAN10, VLAN20, VLAN30, VLAN40**. A *DNS port* maradjon az alapértelmezett, a DNS-t továbbra is az Unbound adja. Save → Apply.
2. **DHCP ranges** → **+** négyszer:

   | Interface | Start address | End address |
   |---|---|---|
   | VLAN10 | 10.0.10.150 | 10.0.10.200 |
   | VLAN20 | 10.0.20.150 | 10.0.20.200 |
   | VLAN30 | 10.0.30.150 | 10.0.30.200 |
   | VLAN40 | 10.0.40.150 | 10.0.40.200 |

   A gateway és a DNS alapból az interfész címe lesz, ezt nem kell megadni. → Apply.
3. **Hosts** → **+** (a Teszt foglalása, ez kell az F2 második szabályához):
   - Host: `teszt`, IP address: **`10.0.40.50`**, Hardware address: **`BC:24:11:40:00:50`** (ezt a MAC-et a Teszt LXC klónozásakor kézzel adjuk meg, lásd [10 / 4](10-proxmox-alap.md)) → Save → Apply.

> Ha az OPNsense-ben az ISC DHCP fut: Services → ISC DHCPv4 → [VLAN10] → Enable, Range from/to. A foglalás ott lent, a *Static mappings* résznél van.

## G. Engedélyező szabályok + NAT

1. **Firewall → Rules → VLAN10** → **+**:
   - Action **Pass**, Interface VLAN10, Direction in, TCP/IP Version IPv4, Protocol **any**
   - Source: **VLAN10 net**, Destination: **any**
   - Description: `VLAN10 allow all` → Save → **Apply changes**

   Ugyanez a **VLAN20, VLAN30, VLAN40** interfészen is (mindig a saját `net`-tel). Szabály nélkül egy új interfész **mindent tilt**.
2. **Firewall → NAT → Outbound**: maradjon **Automatic outbound NAT**, ez magától felveszi az új hálózatokat.
3. A VLAN40 két tiltó szabályát most vedd fel: [F2 – Tűzfal](F2-tuzfal.md).

## H. Management VM a VLAN10-be

Proxmox: Management VM → Hardware → Network Device → **VLAN Tag `10`**. A VM-ben újítsd meg a DHCP-t: 10.0.10.150–200 közötti címet kell kapnia. Innentől a GUI címe **https://10.0.10.1**.

## Ellenőrzés

- Interfaces → **Overview**: a VLAN10–40 *up*, a címek stimmelnek.
- Services → Dnsmasq → **Leases**: a Management VM és a Teszt (10.0.40.50) megjelenik.
- A klónok után egy-egy CT konzolján: `ping -c1 10.0.X.1` és `ping -c1 1.1.1.1`. Később az Ansible masteren a `verify.sh` *F1* blokkja is ellenőrzi.

| Tünet | Megoldás |
|---|---|
| A VLAN-on nincs forgalom | Bridge VLAN-aware? Az OPNsense LAN NIC-jén (`vmbr2`) biztosan **nincs** tag? Ha minden stimmel: Interfaces → Settings → *VLAN Hardware Filtering* → Disable → reboot |
| Van gateway, de nincs internet | WAN gateway 192.168.1.1? A VLAN-on van pass szabály? Outbound NAT Automatic? |
| Az R1 vagy a labor hálózata furcsán viselkedik a klón indítása után | IP-ütközés: a klón kártyái nem voltak lecsatlakoztatva | R2: net0/net1 Disconnect ✓ → reset + új IP-k (B–C) → visszakötés |
| A GUI elérhetetlen, miután a Management VM a VLAN10-be került | Nincs pass szabály a VLAN10-en → tedd vissza a VM-et tag nélkül, és vedd fel a szabályt |
