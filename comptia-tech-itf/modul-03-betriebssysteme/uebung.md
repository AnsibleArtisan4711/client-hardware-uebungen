# Übung Modul 03: Betriebssysteme, Dateisysteme und lokale Verwaltung

| | |
|---|---|
| **Geschätzte Zeit** | 2 bis 3 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Dateien nach Größe mit `pathlib` auswerten.
- Zugriffsrechte in Oktal- und Symboldarstellung lesen.
- Ein Log nach Fehlern und Zeiträumen auswerten.
- Aus Messwerten eine Hypothese und einen Prüfschritt ableiten.

## Voraussetzungen

Python ab 3.10; Linux oder WSL für Aufgabe 2 (Dateirechte); Skript Modul 03 gelesen (besonders 3.8).

## Hintergrund

Ein Betriebssystem verwaltet Prozesse, Speicher, Dateien und Geräte. Dateirechte werden unter Linux als drei Gruppen (Besitzer, Gruppe, andere) mit je drei Bits (lesen 4, schreiben 2, ausführen 1) beschrieben. Logs sind der erste Anhaltspunkt bei Störungen.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **Oktalrechte** | Rechte als Zahl, zum Beispiel 640 |
| **`pathlib`** | Python-Modul für Pfade und Dateien |
| **Log** | Protokoll von Ereignissen mit Zeit und Stufe |
| **Hypothese** | begründete Vermutung zur Ursache |

## Material

Terminal und Texteditor; Python 3. Aufgabe 2 setzt Unix-Dateirechte voraus (unter Windows nicht getestet).

## Aufgabe

### Aufgabe 1: Größte Dateien

Finde die fünf größten Dateien.

### Aufgabe 2: Oktalrechte

Wandle Rechtezahlen um und vergleiche.

### Aufgabe 3: Log

Bestimme den Zeitraum der Fehler.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen unter Linux. Aufgabe 2 setzt Unix-Dateirechte voraus und ist unter Windows nicht getestet.*

### Vorbereitung

```bash
mkdir -p ~/uebung03 && cd ~/uebung03
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung03`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: Die fünf größten Dateien

Mit `pathlib` werden die fünf größten Dateien eines Ordners gesucht. Damit das Ergebnis bei jedem gleich ist, legt das Programm zuerst einen Testordner mit Dateien bekannter Größe an.

Speichere als `a1.py`:

```python
from pathlib import Path

ordner = Path("testordner")
(ordner / "unter").mkdir(parents=True, exist_ok=True)
for name, kb in [("a.bin", 5), ("b.bin", 120), ("unter/c.bin", 800), ("unter/d.bin", 40), ("e.bin", 2500), ("f.bin", 15), ("g.bin", 300)]:
    (ordner / name).write_bytes(b"x" * kb * 1000)

dateien = [(p.stat().st_size, p) for p in ordner.rglob("*") if p.is_file()]
for groesse, pfad in sorted(dateien, reverse=True)[:5]:
    print(f"{groesse / 1000**2:8.3f} MB  {pfad}")
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
   2.500 MB  testordner/e.bin
   0.800 MB  testordner/unter/c.bin
   0.300 MB  testordner/g.bin
   0.120 MB  testordner/b.bin
   0.040 MB  testordner/unter/d.bin
```

*Kontrolle:* Du erklärst, was `rglob("*")` und `sorted(..., reverse=True)[:5]` tun.

### Aufgabe 2: Oktalrechte lesen

`pruefe_oktal(zahl)` wandelt eine Rechtezahl wie 640 in die Darstellung `rw-r-----` um, ohne `stat.filemode`. Danach vergleichst du mit echten Dateien: Rechte setzen und mit `stat.filemode` prüfen.

Speichere als `a2.py`:

```python
import os
import stat
from pathlib import Path


def pruefe_oktal(zahl):
    text = ""
    for z in str(zahl):
        wert = int(z)
        text += "r" if wert & 4 else "-"
        text += "w" if wert & 2 else "-"
        text += "x" if wert & 1 else "-"
    return text


for z in (755, 644, 600, 640):
    print(z, pruefe_oktal(z))

print("--- Vergleich mit einer echten Datei:")
p = Path("probe.txt")
p.write_text("x")
for z in (755, 644, 600):
    os.chmod(p, int(str(z), 8))
    echt = stat.filemode(p.stat().st_mode)[1:]
    print(z, echt, echt == pruefe_oktal(z))
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
755 rwxr-xr-x
644 rw-r--r--
600 rw-------
640 rw-r-----
--- Vergleich mit einer echten Datei:
755 rwxr-xr-x True
644 rw-r--r-- True
600 rw------- True
```

*Kontrolle:* Du erklärst, warum `int(str(z), 8)` nötig ist (die Zahl wird als Oktalzahl gelesen) und was die Bits 4, 2 und 1 bedeuten.

### Aufgabe 3: Log auswerten, Zeitraum bestimmen

Das Log-Programm aus Abschnitt 3.8 wird um die Zeitspanne zwischen erstem und letztem Fehler ergänzt. Danach formulierst du eine Hypothese und einen ersten Prüfschritt.

Speichere als `a3.py`:

```python
import re
from collections import Counter

LOG = """2026-10-24 08:01:12 INFO  Dienst gestartet: Spooler
2026-10-24 08:03:40 WARN  Datentraeger C: 91 Prozent belegt
2026-10-24 08:15:02 ERROR Anwendung buero.exe abgestuerzt (Code 0xC0000005)
2026-10-24 08:15:09 INFO  Anwendung buero.exe neu gestartet
2026-10-24 09:42:31 ERROR Treiber nvlddmkm antwortet nicht mehr
2026-10-24 09:42:40 ERROR Anwendung buero.exe abgestuerzt (Code 0xC0000005)
2026-10-24 10:05:00 WARN  Windows-Update wartet auf Neustart
2026-10-24 11:30:11 ERROR Anwendung buero.exe abgestuerzt (Code 0xC0000005)
"""
muster = re.compile(r"^(\S+ \S+) (INFO|WARN|ERROR)\s+(.*)$")
stufen = Counter()
fehler = Counter()
zeiten = {}
for zeile in LOG.splitlines():
    m = muster.match(zeile)
    if not m:
        continue
    zeit, stufe, text = m.groups()
    stufen[stufe] += 1
    if stufe == "ERROR":
        fehler[text] += 1
        zeiten.setdefault(text, []).append(zeit[11:16])

print("Stufen:", dict(stufen))
text, anzahl = fehler.most_common(1)[0]
print(f"Haeufigster Fehler ({anzahl}x): {text}")
print("Zeitpunkte:", ", ".join(zeiten[text]))

from datetime import datetime
zeitpunkte = []
for zeile in LOG.splitlines():
    m = muster.match(zeile)
    if m and m.group(2) == "ERROR":
        zeitpunkte.append(datetime.strptime(m.group(1), "%Y-%m-%d %H:%M:%S"))
erster, letzter = min(zeitpunkte), max(zeitpunkte)
print("Erster Fehler:", erster.strftime("%H:%M"), "Letzter:", letzter.strftime("%H:%M"))
print("Zeitraum:", int((letzter - erster).total_seconds() // 60), "Minuten")
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Stufen: {'INFO': 2, 'WARN': 2, 'ERROR': 4}
Haeufigster Fehler (3x): Anwendung buero.exe abgestuerzt (Code 0xC0000005)
Zeitpunkte: 08:15, 09:42, 11:30
Erster Fehler: 08:15 Letzter: 11:30
Zeitraum: 195 Minuten
```

Hypothese (Beispiel): Ein bestimmtes Programm (`buero.exe`) stürzt wiederholt ab, möglicherweise zusammen mit dem Grafiktreiber. Erster Prüfschritt: auf Updates für Programm und Treiber prüfen und **eine** Änderung auf einmal testen.

*Kontrolle:* Du begründest, warum du nur eine Änderung auf einmal testest.

## Hinweise

- Aufgabe 1 legt eigene Testdateien an; sie fasst keine echten Ordner an.
- Aufgabe 2 funktioniert nur auf einem Dateisystem mit Unix-Rechten.
- Aufgabe 3 nutzt das Beispiel-Log aus dem Skript.

## Kontrollfragen

1. Was bedeutet 640?
2. Warum sortiert man mit `reverse=True`?
3. Warum wertet man bei einem Log nicht nur die Anzahl, sondern auch die Zeitpunkte aus?
4. Welche Dateisysteme kennt Linux, welche Windows? (siehe Skript)

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** Die Ausgabe zeigt `e.bin` (2,5 MB), `c.bin`, `g.bin`, `b.bin`, `d.bin`.

**Aufgabe 2:** `755 rwxr-xr-x`, `644 rw-r--r--`, `600 rw-------`, `640 rw-r-----`; der Vergleich mit echten Dateien ergibt jeweils `True`.

**Aufgabe 3:** Erster Fehler 08:15, letzter 11:30, 195 Minuten.

**Kontrollfragen:** (1) Besitzer lesen und schreiben, Gruppe lesen, andere nichts. (2) Damit die größten Werte vorne stehen. (3) Zeitpunkte zeigen Häufung und Zusammenhänge. (4) Siehe Skript, Abschnitt 3.3.

</details>

## Erweiterungen

- Gib in Aufgabe 1 zusätzlich die Summe aller Dateien aus.
- Werte das Log nach `WARN` aus und vergleiche die Zeitpunkte mit den Fehlern.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 03.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
