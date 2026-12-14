# Übung Modul 01: IT-Grundlagen, Terminologie und Prüfungslandkarte

| | |
|---|---|
| **Geschätzte Zeit** | 2 bis 3 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Größen und Übertragungszeiten sicher umrechnen (SI-Einheiten).
- Ein Programm um eine Regel erweitern und die Wirkung prüfen.
- Client und Server an einem kleinen Beispiel unterscheiden.
- Einen Lernplan nach Gewichtung der Themen berechnen.

## Voraussetzungen

Python ab 3.10; Skript Modul 01 gelesen (besonders 1.5 und 1.7).

## Hintergrund

Dieses Modul legt die Begriffe: **Daten, Information, Wissen**, die drei Säulen **Mensch, Prozess, Technik**, Geräteklassen und die Landkarte der Themen. Die Übungen machen Rechenwege (Byte und Bit) und einfache Programme greifbar. Sie ersetzen nicht das Lesen des Kapitels.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **SI-Einheit** | Faktor 1 000: KB, MB, GB |
| **Bit und Byte** | 1 Byte = 8 Bit; Netzraten in Bit/s, Dateigrößen in Byte |
| **Client und Server** | Client fragt an, Server antwortet |
| **Stichwortsuche** | einfaches Zuordnen von Text zu einer Kategorie |

## Material

Terminal und Texteditor; Python 3.

## Aufgabe

### Aufgabe 1: Größen

Rechne eine Dateigröße und eine Übertragungszeit um.

### Aufgabe 2: Routing

Ergänze die Rolle „Datenbank“.

### Aufgabe 3: Webserver

Starte einen Server und rufe ihn auf.

### Aufgabe 4: Lernplan

Berechne die Stunden je Themenbereich für 30 Stunden.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen. Aufgabe 3 startet einen Server auf Port 8081 (muss frei sein).*

### Vorbereitung

```bash
mkdir -p ~/uebung01 && cd ~/uebung01
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung01`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: Dateigrößen umrechnen

Ein Programm rechnet eine Größe in Byte in KB, MB und GB um (SI-Einheiten, Faktor 1 000). Dazu die Übertragungsrechnung: 200 Mbit/s sind höchstens 25 MB/s.

Speichere als `a1.py`:

```python
groesse = 3_500_000
print(f"{groesse / 1000:.2f} KB")
print(f"{groesse / 1000**2:.2f} MB")
print(f"{groesse / 1000**3:.2f} GB")

mbit = 200
mb_pro_s = mbit / 8
print(f"{mbit} Mbit/s = {mb_pro_s:.0f} MB/s; 1,5 GB dauern mindestens {1500 / mb_pro_s:.0f} s")
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
3500.00 KB
3.50 MB
0.00 GB
200 Mbit/s = 25 MB/s; 1,5 GB dauern mindestens 60 s
```

*Kontrolle:* Du erklärst, warum die Datei im Beispiel `0.00 GB` ergibt und warum ein Download in der Praxis länger dauert als berechnet.

### Aufgabe 2: Ticket-Routing um eine Rolle erweitern

Das Programm aus Abschnitt 1.5 des Skripts verteilt Tickets anhand von Stichworten auf Rollen. Hier ist es um die Rolle „Datenbank“ ergänzt (eingefügt vor „Administration“, also hinter „Support“). Zwei neue Tickets zeigen die Wirkung, ein drittes enthält Stichworte aus zwei Rollen („passwort“ gehört zu Support, „abfrage“ zu Datenbank).

Speichere als `a2.py`:

```python
ROUTING = {
    "Support":        ["passwort", "drucker", "outlook", "bildschirm"],
    "Datenbank":      ["sql", "tabelle", "abfrage"],
    "Administration": ["server", "backup", "netzwerk", "berechtigung"],
    "Entwicklung":    ["fehler in der app", "neue funktion", "schnittstelle"],
    "Security":       ["phishing", "virus", "verdaechtig", "datenleck"],
}

def zustaendig(meldung):
    text = meldung.lower()
    for rolle, stichworte in ROUTING.items():
        if any(wort in text for wort in stichworte):
            return rolle
    return "Support"

tickets = [
    "Ich habe mein Passwort vergessen",
    "Verdaechtige Mail mit Anhang erhalten",
    "Neue Funktion fuer das Kundenportal gewuenscht",
    "Backup von gestern Nacht ist fehlgeschlagen",
]
for t in tickets:
    print(f"{zustaendig(t):15} <- {t}")

for t in ["Die SQL-Abfrage laeuft sehr langsam",
          "Tabelle kaputt nach dem Backup",
          "Server meldet falsches Passwort fuer die Abfrage"]:
    print(f"{zustaendig(t):15} <- {t}")
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Support         <- Ich habe mein Passwort vergessen
Security        <- Verdaechtige Mail mit Anhang erhalten
Entwicklung     <- Neue Funktion fuer das Kundenportal gewuenscht
Administration  <- Backup von gestern Nacht ist fehlgeschlagen
Datenbank       <- Die SQL-Abfrage laeuft sehr langsam
Datenbank       <- Tabelle kaputt nach dem Backup
Support         <- Server meldet falsches Passwort fuer die Abfrage
```

*Kontrolle:* Du erklärst, warum die Reihenfolge der Rollen im Dictionary wie eine unsichtbare Priorität wirkt (erster Treffer gewinnt).

### Aufgabe 3: Kleiner Webserver (Client und Server)

Ein Server auf Port 8081 antwortet auf jede Anfrage mit „Willkommen“; der Client ruft ihn mit `urllib.request` auf. Der Server läuft in einem Thread und wird am Ende beendet. Ist Port 8081 bei dir belegt, nimm einen anderen.

Speichere als `a3.py`:

```python
import threading, urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer


class H(BaseHTTPRequestHandler):
    def do_GET(self):
        text = "Willkommen".encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Length", str(len(text)))
        self.end_headers()
        self.wfile.write(text)

    def log_message(self, *args):
        pass


s = HTTPServer(("127.0.0.1", 8081), H)
threading.Thread(target=s.serve_forever, daemon=True).start()
print(urllib.request.urlopen("http://127.0.0.1:8081/").read().decode())
s.shutdown()
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Willkommen
```

*Kontrolle:* Du nennst Client (`urlopen`) und Server (Klasse `H`) und erklärst, warum das Beispiel keine echte Drei-Schichten-Architektur ist.

### Aufgabe 4: Lernplan für 30 Stunden

Das Lernplan-Programm aus Abschnitt 1.7 mit `lernstunden = 30`. Danach überlegst du, wie du die Zeit bei Vorwissen verschieben würdest.

Speichere als `a4.py`:

```python
DOMAENEN = {
    "Tech-Konzepte und Terminologie": 13,
    "Infrastruktur": 24,
    "Anwendungen und Software": 18,
    "Softwareentwicklung": 13,
    "Daten und Datenbanken": 13,
    "Sicherheit": 19,
}
assert sum(DOMAENEN.values()) == 100

lernstunden = 30
print(f"Lernplan fuer {lernstunden} Stunden")
for name, prozent in sorted(DOMAENEN.items(), key=lambda x: -x[1]):
    print(f"{name:32} {prozent:3d} %  ->  {lernstunden * prozent / 100:5.1f} h")
```

Starte:

```bash
python3 a4.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Lernplan fuer 30 Stunden
Infrastruktur                     24 %  ->    7.2 h
Sicherheit                        19 %  ->    5.7 h
Anwendungen und Software          18 %  ->    5.4 h
Tech-Konzepte und Terminologie    13 %  ->    3.9 h
Softwareentwicklung               13 %  ->    3.9 h
Daten und Datenbanken             13 %  ->    3.9 h
```

*Kontrolle:* Du nennst, wie viele Stunden auf Infrastruktur und Sicherheit entfallen, und begründest, warum man auch bei Vorwissen einen Testdurchlauf macht.

## Hinweise

- Die Zahl `3_500_000` ist nur wegen der Lesbarkeit mit Unterstrichen geschrieben.
- In Aufgabe 3 muss Port 8081 frei sein.
- Die Stunden in Aufgabe 4 sind Rechenwerte, kein Prüfungsversprechen.

## Kontrollfragen

1. Was ist der Unterschied zwischen Daten, Information und Wissen?
2. Wie viele MB pro Sekunde sind 200 Mbit/s höchstens?
3. Was passiert, wenn ein Ticket Stichworte aus zwei Rollen enthält?
4. Welche Rolle hat der Server im Webbeispiel?

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** `3500.00 KB`, `3.50 MB`, `0.00 GB`; 200 Mbit/s sind 25 MB/s, 1,5 GB dauern mindestens 60 s.

**Aufgabe 2:** Die ersten beiden Tickets gehen an „Datenbank“. Das dritte enthält „Passwort“ (Support) und „Abfrage“ (Datenbank): Es geht an „Support“, weil diese Rolle im Dictionary **zuerst** steht.

**Aufgabe 3:** Ausgabe `Willkommen`.

**Aufgabe 4:** Infrastruktur 7,2 h, Sicherheit 5,7 h (siehe Ausgabe).

**Kontrollfragen:** (1) Daten sind Zahlen oder Zeichen ohne Kontext, Information ist Daten mit Kontext, Wissen ist daraus abgeleitete Handlungsregel. (2) 25 MB/s. (3) Die Rolle, die im Dictionary zuerst steht, gewinnt. (4) Er beantwortet die Anfrage.

</details>

## Erweiterungen

- Gib bei Tickets ohne Treffer eine Meldung statt der Standardrolle aus.
- Schreibe den Lernplan so um, dass die Stunden eines Bereichs, für den du Vorwissen hast, halbiert werden und der Rest neu verteilt wird.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 01.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
