# Übung Modul 04: Netzwerkgrundlagen und Konnektivität

| | |
|---|---|
| **Geschätzte Zeit** | 2 bis 3 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Subnetze mit `ipaddress` planen und prüfen.
- Offene Ports auf dem eigenen Rechner bestimmen.
- Eine Netzwerkdiagnose in Schichten ordnen und erweitern.
- Die rechtlichen Grenzen von Portprüfungen benennen.

## Voraussetzungen

Python ab 3.10; Skript Modul 04 gelesen (besonders 4.8).

## Hintergrund

Ein Netzwerk wird nach Schichten betrachtet. Adresspläne (IPv4 mit Präfix) lassen sich berechnen; Fehlersuche geht von der untersten Schicht (Kabel, Link) nach oben (Adresse, Gateway, DNS, Anwendung).

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **Präfix** | Anzahl der Netzbits, zum Beispiel /26 |
| **Broadcastadresse** | letzte Adresse eines Netzes |
| **Port** | Nummer eines Dienstes auf einem Rechner |
| **APIPA** | automatische Adresse 169.254.x.x ohne DHCP |

## Material

Terminal und Texteditor; Python 3. Es wird nur der eigene Rechner geprüft.

## Aufgabe

### Aufgabe 1: Subnetze

Teile ein Netz und prüfe eine Adresse.

### Aufgabe 2: Ports

Prüfe Ports auf `127.0.0.1`.

### Aufgabe 3: Diagnose

Ergänze den Fall „Paketverlust“.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen. Die Portprüfung in Aufgabe 2 betrifft nur den eigenen Rechner (`127.0.0.1`); im Container war nur der selbst gestartete Port 8080 offen.*

### Vorbereitung

```bash
mkdir -p ~/uebung04 && cd ~/uebung04
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung04`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: Subnetz-Plan mit `ipaddress`

Ein /24-Netz wird in vier gleich große Teilnetze (/26) geteilt. Dazu die Berechnung für `172.16.8.0/22` und die Prüfung einer Adresse.

Speichere als `a1.py`:

```python
import ipaddress

netz = ipaddress.ip_network("192.168.20.0/24")
for t in netz.subnets(new_prefix=26):
    h = list(t.hosts())
    print(f"{str(t):18} erste {h[0]}  letzte {h[-1]}  Broadcast {t.broadcast_address}")

n = ipaddress.ip_network("172.16.8.0/22")
print()
print("Maske:", n.netmask, "| nutzbar:", n.num_addresses - 2)
print("Netz:", n.network_address, "| Broadcast:", n.broadcast_address)
a = ipaddress.ip_address("172.16.10.20")
print(a, "im Netz:", a in n, "| privat:", a.is_private)
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
192.168.20.0/26    erste 192.168.20.1  letzte 192.168.20.62  Broadcast 192.168.20.63
192.168.20.64/26   erste 192.168.20.65  letzte 192.168.20.126  Broadcast 192.168.20.127
192.168.20.128/26  erste 192.168.20.129  letzte 192.168.20.190  Broadcast 192.168.20.191
192.168.20.192/26  erste 192.168.20.193  letzte 192.168.20.254  Broadcast 192.168.20.255

Maske: 255.255.252.0 | nutzbar: 1022
Netz: 172.16.8.0 | Broadcast: 172.16.11.255
172.16.10.20 im Netz: True | privat: True
```

*Kontrolle:* Du erklärst, warum von 64 Adressen eines /26 nur 62 nutzbar sind.

### Aufgabe 2: Ports auf dem eigenen Rechner prüfen

Eine Liste von Ports wird auf `127.0.0.1` geprüft; vorher startet das Programm einen eigenen Server auf Port 8080. **Prüfe niemals fremde Systeme ohne Erlaubnis.** Ist Port 8080 belegt, wähle einen anderen.

Speichere als `a2.py`:

```python
import socket

DIENSTE = {22: "SSH", 80: "HTTP", 443: "HTTPS", 8080: "HTTP-Alternativ"}

server = socket.socket()
server.bind(("127.0.0.1", 8080))
server.listen()
for port, name in DIENSTE.items():
    with socket.socket() as s:
        s.settimeout(0.3)
        zustand = "offen" if s.connect_ex(("127.0.0.1", port)) == 0 else "geschlossen"
    print(f"{port:5} {name:16} {zustand}")
server.close()
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
   22 SSH              geschlossen
   80 HTTP             geschlossen
  443 HTTPS            geschlossen
 8080 HTTP-Alternativ  offen
```

Auf deinem Rechner können 22, 80 oder 443 offen sein, wenn dort Dienste laufen; im Container waren sie geschlossen.

*Kontrolle:* Du erklärst, warum der Test nur auf dem eigenen Rechner erfolgt (fremde Systeme zu scannen kann rechtlich problematisch sein).

### Aufgabe 3: Diagnose um „Paketverlust“ erweitern

Die Funktion `diagnose` aus Abschnitt 4.8 bekommt einen weiteren Fall: Alle Prüfungen bestehen, aber mehr als 5 Prozent der Pakete gehen verloren. Die Zeile `lokale_ip()` am Ende des Skriptbeispiels entfällt hier, weil sie vom Rechner abhängt.

Speichere als `a3.py`:

```python
import ipaddress, socket

def lokale_ip():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        try:
            s.connect(("203.0.113.1", 9))
            return s.getsockname()[0]
        except OSError:
            return None

def diagnose(ergebnisse):
    if not ergebnisse["link"]:
        return "Schicht 1/2: Kein Link - Kabel, WLAN, Adapter pruefen"
    ip = ipaddress.ip_address(ergebnisse["ip"]) if ergebnisse["ip"] else None
    if ip is None or ip.is_link_local:
        return "Schicht 3: Keine gueltige IP (APIPA) - DHCP-Server erreichbar?"
    if not ergebnisse["gateway"]:
        return "Schicht 3: Gateway nicht erreichbar - Maske, Gateway, Switch pruefen"
    if not ergebnisse["internet_ip"]:
        return "Schicht 3: Internet ueber IP nicht erreichbar - Router/Provider"
    if not ergebnisse["dns"]:
        return "Namensaufloesung: Ping per IP klappt, per Name nicht - DNS pruefen"
    if not ergebnisse["web"]:
        return "Schicht 7: Netz in Ordnung - Browser, Proxy, Zertifikat pruefen"
    if ergebnisse.get("verlust", 0) > 5:
        return "Paketverlust ueber 5 Prozent - WLAN-Signal, Kanal, Kabel pruefen"
    return "Alle Pruefungen bestanden - Problem zeitweilig oder serverseitig"

faelle = {
    "Kabel gezogen":     {"link": False, "ip": None, "gateway": False,
                          "internet_ip": False, "dns": False, "web": False},
    "DHCP faellt aus":   {"link": True, "ip": "169.254.8.9", "gateway": False,
                          "internet_ip": False, "dns": False, "web": False},
    "DNS-Server defekt": {"link": True, "ip": "192.168.1.20", "gateway": True,
                          "internet_ip": True, "dns": False, "web": False},
    "Seite blockiert":   {"link": True, "ip": "192.168.1.20", "gateway": True,
                          "internet_ip": True, "dns": True, "web": False},
}
for name, werte in faelle.items():
    print(f"{name:18} -> {diagnose(werte)}")

ok = dict(link=True, ip="192.168.1.20", gateway=True, internet_ip=True, dns=True, web=True)
print(f"{'Alles ok':18} -> {diagnose({**ok, 'verlust': 0})}")
print(f"{'Verlust 8 %':18} -> {diagnose({**ok, 'verlust': 8})}")
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Kabel gezogen      -> Schicht 1/2: Kein Link - Kabel, WLAN, Adapter pruefen
DHCP faellt aus    -> Schicht 3: Keine gueltige IP (APIPA) - DHCP-Server erreichbar?
DNS-Server defekt  -> Namensaufloesung: Ping per IP klappt, per Name nicht - DNS pruefen
Seite blockiert    -> Schicht 7: Netz in Ordnung - Browser, Proxy, Zertifikat pruefen
Alles ok           -> Alle Pruefungen bestanden - Problem zeitweilig oder serverseitig
Verlust 8 %        -> Paketverlust ueber 5 Prozent - WLAN-Signal, Kanal, Kabel pruefen
```

So unterscheidest du WLAN und Kabel: Schließe das Gerät testweise per Kabel an oder miss den Ping zum Gateway über beide Wege. Tritt der Verlust nur über WLAN auf, liegen Signal, Störungen oder Kanalwahl nahe; tritt er auch am Kabel auf, prüfe Leitung, Switch-Port oder Provider.

*Kontrolle:* Du nennst die Reihenfolge der Prüfungen in `diagnose` und warum sie von unten nach oben (Schicht 1 bis 7) geht.

## Hinweise

- Aufgabe 2 prüft nur `127.0.0.1`. Scanne keine fremden Rechner.
- Ergebnisse offener Ports hängen von den Diensten deines Rechners ab.
- Die Namen der Dienste sind eine feste Zuordnung im Programm, keine Abfrage.

## Kontrollfragen

1. Wie viele nutzbare Adressen hat ein /22-Netz?
2. Welche Schicht ist bei einem losen Kabel betroffen?
3. Was bedeutet die Adresse 169.254.12.7?
4. Warum scannt man keine fremden Netze?

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** Vier Zeilen für `.0/26`, `.64/26`, `.128/26`, `.192/26`; für `172.16.8.0/22` Maske `255.255.252.0`, 1022 nutzbare Adressen, Netz `172.16.8.0`, Broadcast `172.16.11.255`, die Adresse liegt im Netz und ist privat.

**Aufgabe 2:** Port 8080 ist offen, die anderen geschlossen (sofern auf deinem Rechner nichts lauscht).

**Aufgabe 3:** Beim Fall „Alles ok“ meldet die Funktion, dass alle Prüfungen bestanden sind; bei 8 Prozent Verlust den Hinweis auf WLAN, Kanal und Kabel.

**Kontrollfragen:** (1) 1022. (2) Schicht 1. (3) Das Gerät hat keinen DHCP-Server erreicht. (4) Es kann rechtlich problematisch sein und gilt als Angriffsvorbereitung.

</details>

## Erweiterungen

- Teile ein /24-Netz in Teilnetze unterschiedlicher Größe (zum Beispiel /25 und zwei /26).
- Ergänze `diagnose` um eine Prüfung der Latenz.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 04.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
