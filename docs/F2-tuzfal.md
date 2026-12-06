# F2 – Tűzfal az R2-n (KÉZI)

[← F1 OPNsense](F1-opnsense-halozat.md) · Következő: [F3 – SSH és bastion](F3-ssh-bastion.md)

**A feladat:**
- A VLAN40-ből a VLAN20 felé a TCP 10000-es port tiltott, az ellenkező irány engedélyezett.
- A Teszt gép ne érje el az Ansible master TCP 9000-es portját.
- Minden egyéb kommunikáció engedélyezett.

**Felelős: A. Kb. 5 perc.**

## Szabályok

Mindkét tiltás a **VLAN40** interfészre kerül, az F1-ben felvett pass szabály **fölé**: az interfészszabályoknál az első egyezés dönt. Az ellenkező irányt (VLAN20 → VLAN40:10000) már engedi a VLAN20 pass szabálya, ahhoz nem kell semmi.

**Firewall → Rules → VLAN40** → **+** (kétszer), majd húzd őket a pass szabály fölé, vagy a szabálysor elején lévő „beszúrás ide” ikonnal vedd fel:

| # | Action | Protocol | Source | Destination | Dest. port | Log | Description |
|---|---|---|---|---|---|---|---|
| 1 | **Reject** | TCP | VLAN40 net | VLAN20 net | 10000 | ✓ | VLAN40->VLAN20 10000 tiltva |
| 2 | **Reject** | TCP | Single host: `10.0.40.50` | Single host: `10.0.10.10` | 9000 | ✓ | Teszt->Ansible 9000 tiltva |
| 3 | Pass | any | VLAN40 net | any | – | | (az F1-ből, alul marad) |

→ **Apply changes**.

- **Reject vagy Block?** A *Reject* azonnal „Connection refused”-ot ad, a *Block* csak időtúllépést. Mindkettő helyes, a Reject gyorsabban tesztelhető.
- **Miért 10.0.40.50?** A Teszt DHCP-foglalással mindig ezt a címet kapja (F1 F/3). Ha a Teszt mégis más címet kapott (Teszt konzol: `hostname -I`), ehhez a címhez igazítsd a 2. szabályt.
- A **Log** pipa miatt a tiltás látszik itt: Firewall → Log Files → **Live View**. Ezt bemutatáskor is érdemes megmutatni.

## Tesztelés (a feladat szerint nc-vel)

Az LXC-ken már fent van a `netcat-traditional` (golden template), itt a `-lvp` szintaxis működik.

| # | Figyel (szerver) | Kapcsolódik (kliens) | Várt eredmény |
|---|---|---|---|
| 1 | Zabbix: `nc -lvp 10000` | Bastion: `nc -nv -w3 10.0.20.10 10000` | **tiltva** (refused / timeout) |
| 2 | Bastion: `nc -lvp 10000` | Zabbix: `nc -nv -w3 10.0.40.10 10000` | sikeres |
| 3 | Ansible: `nc -lvp 9000` | Teszt: `nc -nv -w3 10.0.10.10 9000` | **tiltva** |
| 4 | Ansible: `nc -lvp 9000` | Bastion: `nc -nv -w3 10.0.10.10 9000` | sikeres (csak a Teszt tiltott) |
| 5 | Server1: `nc -lvp 10000` | Teszt: `nc -nv -w3 10.0.30.10 10000` | sikeres (a tiltás csak a VLAN20 felé szól) |

Két böngészőfülön nyisd meg a két CT konzolját (Proxmox GUI → CT → Console), pl. a Zabbixét (120) és a Bastionét (140). Sikeres kapcsolódáskor a kliens oldalon `open` jelenik meg, és a begépelt szöveg átmegy a másik oldalra.

Ezeket kézzel kell lefuttatni, mert a feladat is nc-t kér, és a listener a nem menedzselt gépeken (Zabbix, Ansible) fut. Bemutatáskor élőben mutasd meg.
