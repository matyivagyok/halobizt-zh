# A – Hálózat: R2 OPNsense (F1, F2)

[← 00 Közös](00-kozos.md) · Csak ezt a fájlt kövesd, felülről lefelé.

**A te dolgod:** `vmbr2` bridge · R2 (az R1 klónja, gyári resettel) · 4 VLAN, IP-k, DHCP, szabályok · F2 tűzfal · Management VM · nc tesztek.
**Te adod:** [JEL 0], [JEL 1]. **Te vársz:** [JEL 2] (az nc tesztekhez).
**Cél:** a [JEL 1] a 28. percig.

---

## 1. LAN bridge – 1 perc

**Előbb nézd meg:** Node → System → **Network**. A kurzus alapállapotában minden student accountnak saját bridge-e van, a **Comment** oszlopban a neveddel/accountoddal ([`halozat_rendszerbizt.png`](https://arato.inf.unideb.hu/bertok.csanad/halozat_rendszerbizt.png)). Ha van ilyen, **azt használd LAN/trunk bridge-nek** a `vmbr2` helyett (Edit → *VLAN aware ✓*), és a nevét mondd meg B-nek és C-nek.

Ha nincs, hozz létre egyet: Node → System → **Network** → **Create → Linux Bridge**:
- Name: `vmbr2`
- IPv4, Gateway, Bridge ports: **üres**
- **VLAN aware: ✓**

→ Create → **Apply Configuration**.

Ha nincs jogod hozzá: kérdezd az oktatót, van-e kész VLAN-aware bridge, és szólj B-nek és C-nek a nevéről.

> **[JEL 0] → B, C:** „vmbr2 kész”

## 2. Az R2 VM: az R1 klónja – 2 perc

Az R1 a **`100 (OPNSense1)`**. Az R2 VMID-je **`102`** legyen (órán ez volt az `OPNSense2`).

- **Ha a ZH-n már van `102 (OPNSense2)`:** a klónozást hagyd ki, de a lenti Hardware-beállítások és a gyári reset (3.) ugyanúgy kellenek.
- **Ha nincs:** jobb klikk a **100 (OPNSense1)**-en → **Clone**: VM ID **`102`**, Name `OPNSense2`, Mode: **Full Clone**, Target storage: ahol van hely.

Ezután:

1. **Indítás ELŐTT** az R2 (102) → **Hardware**:
   - **net0** → Edit: Bridge **`vmbr1`**, VLAN Tag üres, **Disconnect ✓** (ez a WAN)
   - **net1** → Edit: Bridge **`vmbr2`**, VLAN Tag üres, **Disconnect ✓** (ez a LAN/trunk). Ha nincs net1: **Add → Network Device**, ugyanígy.
   - Ha több NIC van, a fölöslegeseket a klónból töröld.
2. **Options → Start at boot:** Yes
3. **Start** → **Console**

> **Miért Disconnect?** A klón az R1 IP-ivel indul. Ha hálózatra kerülne, ütközne az R1-gyel. A kártyákat csak az 5. lépésben kötjük vissza.

## 3. Gyári alapállapot – 2 perc

1. Belépés: `root` / az R1 jelszava (valószínűleg `student`)
2. Menü: **4) Reset to factory defaults** → `y` → újraindul
3. Utána a belépés: **`root` / `opnsense`**
4. Ha bootoláskor interfész-kiosztást kér, csináld ott a 4/1 lépést.

> A NIC-ek neve: VirtIO → `vtnet0`, `vtnet1` · Intel E1000 → `em0`, `em1`. A net0 a kisebb sorszám.

## 4. Interfészek és IP-k a konzolon – 3 perc

1. **1) Assign interfaces**
   - LAGG: `n` · VLAN: `n`
   - WAN: **`vtnet0`** · LAN: **`vtnet1`** · opcionális: Enter → `y`
2. **2) Set interface IP address**
   - **WAN** (2): DHCP `n` → **`192.168.1.50`** / **`24`** → upstream gateway **`192.168.1.1`** → DNS-nek `y` → IPv6 `n` → HTTP `n`
   - **LAN** (1): DHCP `n` → **`10.0.0.1`** / **`24`** → gateway Enter → IPv6 `n` → **DHCP server: `y`**, `10.0.0.100`–`10.0.0.200`
3. A fejlécben: `WAN (vtnet0) -> 192.168.1.50`, `LAN (vtnet1) -> 10.0.0.1`

## 5. Kártyák visszakötése + internet-teszt – 1 perc

1. Proxmox GUI → VM **102** → Hardware → **net0** és **net1** → Edit → **Disconnect ✗**
2. Konzol: **7) Ping host** → `1.1.1.1` → válaszolnia kell

## 6. Belépés a GUI-ba – 2 perc

1. **Management VM (101)** → Hardware → Network Device: most a `vmbr1`-en van (R1 LAN) → Edit: Bridge **`vmbr2`** (vagy az 1. lépés bridge-e), **VLAN Tag üres**. A VM-ben újítsd meg a DHCP-t (vagy indítsd újra), 10.0.0.x címet kell kapnia.
2. Management VM böngésző: **https://10.0.0.1** → tanúsítvány elfogadása → `root` / `opnsense`
3. A **setup wizardból** lépj ki (bal felül az OPNsense logó).
4. System → Access → Users → root → jelszó: **`student`** → Save

## 7. VLAN-ok – 2 perc

**Interfaces → Devices → VLAN** → **+** négyszer → **Apply**:

| Parent | VLAN tag | Description |
|---|---|---|
| `vtnet1` | 10 | VLAN10 |
| `vtnet1` | 20 | VLAN20 |
| `vtnet1` | 30 | VLAN30 |
| `vtnet1` | 40 | VLAN40 |

## 8. Interfészek és címek – 4 perc

1. **Interfaces → Assignments**: a *New interface* listából vedd fel egyenként a 4 VLAN-t (**+**) → **Save** (OPT1–OPT4 lesz)
2. Mindegyik: Interfaces → **[OPTx]**:
   - **Enable ✓**, Description: `VLAN10` / `VLAN20` / `VLAN30` / `VLAN40`
   - IPv4 Configuration Type: **Static IPv4**
   - IPv4 address: **`10.0.10.1`** / **`24`** (illetve 10.0.20.1, 10.0.30.1, 10.0.40.1)
   - Save → **Apply changes**
3. **Interfaces → WAN**: **Block private networks ✗**, **Block bogon networks ✗** → Save → Apply

## 9. DHCP (Dnsmasq) – 3 perc

**Services → Dnsmasq DNS & DHCP**:

1. **General**: Enable ✓, Interface: **LAN, VLAN10, VLAN20, VLAN30, VLAN40** (a DNS port maradjon az alapértelmezett) → Save → Apply
2. **DHCP ranges** → **+** négyszer → Apply:

   | Interface | Start | End |
   |---|---|---|
   | VLAN10 | 10.0.10.150 | 10.0.10.200 |
   | VLAN20 | 10.0.20.150 | 10.0.20.200 |
   | VLAN30 | 10.0.30.150 | 10.0.30.200 |
   | VLAN40 | 10.0.40.150 | 10.0.40.200 |

3. **Hosts** → **+**: Host `teszt`, IP **`10.0.40.50`**, Hardware address **`BC:24:11:40:00:50`** → Save → Apply (ezt a MAC-et B adja a Teszt gépnek)

> Ha ISC DHCP van: Services → ISC DHCPv4 → [VLANx] → Enable + Range. A foglalás lent, a *Static mappings* résznél van.

## 10. Engedélyező szabályok – 3 perc

**Firewall → Rules → VLAN10** → **+**:
- Action **Pass**, Protocol **any**, Source **VLAN10 net**, Destination **any**, Description `allow all`
- Save → **Apply changes**

Ugyanez a **VLAN20, VLAN30, VLAN40** interfészen is, mindig a saját `net`-jével. Szabály nélkül egy új interfész mindent tilt.

**Firewall → NAT → Outbound**: maradjon **Automatic**.

## 11. F2 – a két tiltás a VLAN40-en – 3 perc

**Firewall → Rules → VLAN40** → **+** kétszer, majd mindkettőt húzd a pass szabály **FÖLÉ** (első egyezés dönt):

| # | Action | Protocol | Source | Destination | Dest. port | Log | Description |
|---|---|---|---|---|---|---|---|
| 1 | **Reject** | TCP | VLAN40 net | VLAN20 net | 10000 | ✓ | VLAN40->VLAN20 10000 tiltva |
| 2 | **Reject** | TCP | Single host `10.0.40.50` | Single host `10.0.10.10` | 9000 | ✓ | Teszt->Ansible 9000 tiltva |
| 3 | Pass | any | VLAN40 net | any | – | | (a 10. lépésből, alul marad) |

→ **Apply changes**. Az ellenkező irányt (VLAN20 → VLAN40:10000) a VLAN20 pass szabálya engedi, ahhoz nem kell semmi.

## 12. Management VM a VLAN10-be – 1 perc

Proxmox: Management VM (101) → Hardware → Network Device → **VLAN Tag `10`**. A VM-ben újítsd meg a DHCP-t, 10.0.10.15x címet kell kapnia. A GUI innentől: **https://10.0.10.1**.

> **[JEL 1] → B, C:** „VLAN-ok, DHCP, szabályok kész, a Management VM a VLAN10-ben”
> Ezután a Management VM-et C is használja (Zabbix/Wazuh UI) – egyeztessetek.

## 13. Várj a [JEL 2]-re, aztán nc tesztek – 5 perc

B jelzi, ha mind a 6 LXC fut. A konzolokat a Proxmox GUI-ban nyisd meg (CT → Console, `root` / `student`), két böngészőfülön:

| # | Figyel (szerver konzol) | Kapcsolódik (kliens konzol) | Várt |
|---|---|---|---|
| 1 | Zabbix (120): `nc -lvp 10000` | Bastion (140): `nc -nv -w3 10.0.20.10 10000` | **tiltva** |
| 2 | Bastion (140): `nc -lvp 10000` | Zabbix (120): `nc -nv -w3 10.0.40.10 10000` | sikeres |
| 3 | Ansible (111): `nc -lvp 9000` | Teszt (141): `nc -nv -w3 10.0.10.10 9000` | **tiltva** |
| 4 | Ansible (111): `nc -lvp 9000` | Bastion (140): `nc -nv -w3 10.0.10.10 9000` | sikeres |
| 5 | Server1 (130): `nc -lvp 10000` | Teszt (141): `nc -nv -w3 10.0.30.10 10000` | sikeres |

Ha `nc -lvp` hibát ad (*cannot use -p and -l*), openbsd netcat van: a figyelés legyen `nc -lv PORT`. Sikeres kapcsolódáskor a kliensen `open` vagy `succeeded` látszik, és a begépelt szöveg átmegy. A tiltások itt látszanak: Firewall → Log Files → **Live View**.

Ha a 3-as nem tiltódik: Teszt konzol → `hostname -I`. Ha nem 10.0.40.50 a cím, javítsd a 11/2 szabályt erre a címre, vagy a 9/3 MAC-et.

## 14. Kész

> **[JEL 5]:** „A kész” → segíts annak, aki elakadt, majd közös ellenőrzés: [90 – Ellenőrzés](90-ellenorzes.md)

---

## Ha elakadsz

| Tünet | Megoldás |
|---|---|
| Az R1/labor furcsa a klón indítása után | IP-ütközés → R2 net0/net1 Disconnect ✓ → reset + IP-k (3–4) → visszakötés |
| A VLAN-on nincs forgalom | `vmbr2` VLAN-aware? Az R2 net1-en biztosan **nincs** tag? Végső eset: Interfaces → Settings → *VLAN Hardware Filtering* → Disable → reboot |
| Van gateway, de nincs internet | WAN gateway 192.168.1.1? Pass szabály a VLAN-on? NAT Automatic? *Block private* kikapcsolva? |
| A GUI elérhetetlen, miután a Management VM a VLAN10-be került | nincs pass szabály a VLAN10-en → VM vissza tag nélkül, szabály felvétele |
| A Teszt nem 10.0.40.50-et kap | Dnsmasq Hosts MAC ≠ a CT MAC-je (B: CT 141 → Network) |
| Az R1 (100) nem klónozható | kérdezd az oktatót; tartalék: OPNsense ISO-ról telepítés (kicsomagolt `.iso` feltöltése, a 8.1-es GUI nem bontja ki a `.bz2`-t) |
