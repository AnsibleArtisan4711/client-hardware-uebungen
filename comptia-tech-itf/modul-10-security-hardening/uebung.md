# Übung Modul 10: Security, Hardening und Secure-by-Design

| | |
|---|---|
| **Geschätzte Zeit** | 2 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Passwortstärke als Entropie berechnen.
- Eine Firewall-Regelliste ergänzen und die Wirkung der Reihenfolge zeigen.
- Mindestanforderungen an Passwörter prüfen.
- Die Grenzen einfacher Rechnungen benennen.

## Voraussetzungen

Python ab 3.10; Skript Modul 10 gelesen (besonders 10.5).

## Hintergrund

Sicherheit beruht auf **Schutzzielen** (Vertraulichkeit, Integrität, Verfügbarkeit) und Maßnahmen in Schichten. Regeln werden **von oben nach unten** ausgewertet, die erste passende gewinnt; „alles andere verboten“ ist die sichere Voreinstellung. Passwortstärke beschreibt man als Entropie, solange die Wahl zufällig ist.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **Entropie** | Maß für die Zahl der möglichen Passwörter, in Bit |
| **Firewall-Regel** | Erlaubnis oder Sperre für Quelle, Ziel und Port |
| **Standardregel** | Wirkung, wenn keine Regel passt |
| **Beanstandung** | Meldung einer nicht erfüllten Anforderung |

## Material

Terminal und Texteditor; Python 3.

## Aufgabe

### Aufgabe 1: Entropie

Vergleiche drei Passwortarten.

### Aufgabe 2: Firewall

Ergänze eine Regel und prüfe die Reihenfolge.

### Aufgabe 3: Passwörter

Prüfe vier Passwörter.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen wie beschrieben.*

### Vorbereitung

```bash
mkdir -p ~/uebung10 && cd ~/uebung10
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung10`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: Passwortstärke als Entropie

Die Entropie in Bit ist Länge mal log2(Zeichenvorrat). Verglichen werden 10 Ziffern, 12 Kleinbuchstaben und eine Passphrase aus 5 zufälligen Wörtern einer Liste mit 7 776 Wörtern.

Speichere als `a1.py`:

```python
import math

print(round(10 * math.log2(10), 1), "Bit  (10 Ziffern)")
print(round(12 * math.log2(26), 1), "Bit  (12 Kleinbuchstaben)")
print(round(5 * math.log2(7776), 1), "Bit  (5 Zufallswörter)")
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
33.2 Bit  (10 Ziffern)
56.4 Bit  (12 Kleinbuchstaben)
64.6 Bit  (5 Zufallswörter)
```

*Kontrolle:* Du erklärst, wann die Rechnung nicht gilt (nicht zufällig gewählte Passwörter wie „Sommer2026“).

### Aufgabe 2: Firewall-Regel und Reihenfolge

Die Regelliste aus Abschnitt 10.5 bekommt eine Regel: aus `192.168.10.0/24` ist Port 3389 auf `10.0.5.10` erlaubt. Danach wird gezeigt, **warum die Reihenfolge zählt**: Gäbe es eine allgemeine Sperre für Port 3389, müsste die Erlaubnis davor stehen.

Speichere als `a2.py`:

```python
import ipaddress

REGELN = [
    ("erlaube",   "10.0.0.0/24", "10.0.5.10", 443, "tcp"),
    ("erlaube",   "10.0.0.0/24", "10.0.5.10", 22,  "tcp"),
    ("blockiere", "0.0.0.0/0",   "10.0.5.10", 22,  "tcp"),
    ("erlaube",   "0.0.0.0/0",   "10.0.5.10", 443, "tcp"),
]

def entscheide(quelle, ziel, port, proto):
    for aktion, qnetz, zielip, zport, zproto in REGELN:
        if (ipaddress.ip_address(quelle) in ipaddress.ip_network(qnetz)
                and ziel == zielip and port == zport and proto == zproto):
            return aktion, (aktion, qnetz, zielip, zport)
    return "blockiere", "Standardregel (alles andere verboten)"

for quelle, port in [("10.0.0.7", 22), ("203.0.113.9", 22),
                     ("203.0.113.9", 443), ("203.0.113.9", 3389)]:
    print(quelle, "->10.0.5.10:" + str(port), "=>", entscheide(quelle, "10.0.5.10", port, "tcp"))

print()
ERLAUBE = ("erlaube", "192.168.10.0/24", "10.0.5.10", 3389, "tcp")
REGELN.insert(0, ERLAUBE)
print("mit neuer Regel:")
print(" 192.168.10.7 ->", entscheide("192.168.10.7", "10.0.5.10", 3389, "tcp")[0])
print(" 203.0.113.9  ->", entscheide("203.0.113.9", "10.0.5.10", 3389, "tcp")[0])

SPERRE = ("blockiere", "0.0.0.0/0", "10.0.5.10", 3389, "tcp")
REGELN = [SPERRE, ERLAUBE]
print("Sperre vor Erlaubnis:   ", entscheide("192.168.10.7", "10.0.5.10", 3389, "tcp")[0])
REGELN = [ERLAUBE, SPERRE]
print("Erlaubnis vor Sperre:   ", entscheide("192.168.10.7", "10.0.5.10", 3389, "tcp")[0])
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
10.0.0.7 ->10.0.5.10:22 => ('erlaube', ('erlaube', '10.0.0.0/24', '10.0.5.10', 22))
203.0.113.9 ->10.0.5.10:22 => ('blockiere', ('blockiere', '0.0.0.0/0', '10.0.5.10', 22))
203.0.113.9 ->10.0.5.10:443 => ('erlaube', ('erlaube', '0.0.0.0/0', '10.0.5.10', 443))
203.0.113.9 ->10.0.5.10:3389 => ('blockiere', 'Standardregel (alles andere verboten)')

mit neuer Regel:
 192.168.10.7 -> erlaube
 203.0.113.9  -> blockiere
Sperre vor Erlaubnis:    blockiere
Erlaubnis vor Sperre:    erlaube
```

*Kontrolle:* Du erklärst, warum die erste passende Regel entscheidet und was die Standardregel „alles andere verboten“ bewirkt.

### Aufgabe 3: Mindestanforderungen an Passwörter prüfen

`passwort_ok` prüft vorab festgelegte Mindestanforderungen und gibt eine Liste von Beanstandungen zurück. Die Liste häufiger Passwörter ist hier eine kleine Beispielliste.

Speichere als `a3.py`:

```python
HAEUFIG = {"passwort", "123456", "qwertz", "sommer2026", "willkommen"}


def passwort_ok(pw, benutzer=""):
    probleme = []
    if len(pw) < 12:
        probleme.append("kuerzer als 12 Zeichen")
    if pw.lower() in HAEUFIG:
        probleme.append("steht auf der Liste haeufiger Passwoerter")
    if benutzer and pw.lower() == benutzer.lower():
        probleme.append("entspricht dem Benutzernamen")
    return probleme


for pw in ["Passwort", "anna", "Kaffee-Tasse-7-Wolke", "willkommen"]:
    print(f"{pw:22}", passwort_ok(pw, "anna") or "ok")
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Passwort               ['kuerzer als 12 Zeichen', 'steht auf der Liste haeufiger Passwoerter']
anna                   ['kuerzer als 12 Zeichen', 'entspricht dem Benutzernamen']
Kaffee-Tasse-7-Wolke   ok
willkommen             ['kuerzer als 12 Zeichen', 'steht auf der Liste haeufiger Passwoerter']
```

*Kontrolle:* Du erklärst, warum eine echte Prüfung große Listen bekannter Passwörter nutzt und keine Zusammensetzungsregeln.

## Hinweise

- Alle Passwörter, Adressen und Netze sind erfunden (`192.168.x.x`, `10.x.x.x`, `203.0.113.x`).
- Das Regelwerk ist ein Lernmodell, keine echte Firewall.
- Echte Prüfungen von Passwörtern nutzen Listen bekannter Passwörter (siehe Skript).

## Kontrollfragen

1. Was misst die Entropie, und wann gilt sie nicht?
2. Warum steht die Erlaubnis vor der Sperre?
3. Was ist die Standardregel?
4. Warum zählt „Passwort plus Sicherheitsfrage“ nicht als Multi-Faktor?

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** 33,2 Bit; 56,4 Bit; 64,6 Bit. Die Passphrase aus fünf Zufallswörtern ist am stärksten.

**Aufgabe 2:** Nach den vier Zeilen der Skript-Regeln: `192.168.10.7` wird mit `erlaube` zugelassen, `203.0.113.9` mit `blockiere` abgelehnt (Standardregel). Steht eine allgemeine Sperre vor der Erlaubnis, ist der Zugriff `blockiere`; steht die Erlaubnis davor, `erlaube`.

**Aufgabe 3:** „Passwort“ zu kurz und häufig; „anna“ zu kurz und gleich dem Benutzernamen; die lange Passphrase ist in Ordnung; „willkommen“ ist zu kurz und steht auf der Liste.

**Kontrollfragen:** (1) Die Zahl der möglichen Passwörter, nur bei zufälliger Wahl. (2) Weil die erste passende Regel entscheidet. (3) Alles andere ist verboten. (4) Beide sind „Wissen“, also derselbe Faktor.

</details>

## Erweiterungen

- Ergänze eine Regel für Port 443 aus einem weiteren Netz und teste sie.
- Prüfe zusätzlich auf Wiederholungen wie „aaaaaaaaaaaa“.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 10.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
