# Übung Modul 06: Daten, Datenbanken und Analytik-Grundlagen

| | |
|---|---|
| **Geschätzte Zeit** | 2 bis 3 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- SQL-Abfragen mit WHERE, JOIN, GROUP BY und HAVING formulieren und ausführen.
- Daten in CSV mit regulären Ausdrücken prüfen.
- Mittelwert und Median unterscheiden.
- Gleitkommafehler bei Geld vermeiden.

## Voraussetzungen

Python ab 3.10 (SQLite ist enthalten); Skript Modul 06 gelesen (besonders 6.3 und 6.4).

## Hintergrund

Daten haben **Typen**, Datenbanken verknüpfen sie über **Schlüssel**. SQL fragt Daten ab; Prüfungen (zum Beispiel `CHECK`, `UNIQUE`, Fremdschlüssel) halten sie sauber. Zur Beschreibung von Werten nimmt man Kennzahlen, die zur Verteilung passen.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **Primärschlüssel** | eindeutige Kennung einer Zeile |
| **Fremdschlüssel** | Verweis auf eine Zeile einer anderen Tabelle |
| **`LEFT JOIN`** | behält auch Zeilen ohne Gegenstück |
| **Median** | mittlerer Wert der sortierten Liste |

## Material

Terminal und Texteditor; Python 3 mit `sqlite3` (im Standardumfang).

## Aufgabe

### Aufgabe 1: SQL

Formuliere drei Abfragen.

### Aufgabe 2: Telefonnummern

Prüfe CSV-Zeilen.

### Aufgabe 3: Statistik

Vergleiche Mittelwert und Median.

### Aufgabe 4: Geld

Rechne mit `float`, `Decimal` und Cent.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen wie beschrieben.*

### Vorbereitung

```bash
mkdir -p ~/uebung06 && cd ~/uebung06
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung06`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: SQL-Abfragen mit SQLite

Mit dem Datenmodell aus Abschnitt 6.3 des Skripts (Kunden und Bestellungen) werden drei Abfragen gestellt: Kunden mit E-Mail auf `example.at`, Bestellungen je Kunde (auch 0) und der Durchschnittswert je Ort über 100.

Speichere als `a1.py`:

```python
import sqlite3

db = sqlite3.connect(":memory:")
db.execute("PRAGMA foreign_keys = ON")
db.executescript("""
CREATE TABLE kunde (
    kunde_id INTEGER PRIMARY KEY,
    name     TEXT NOT NULL,
    ort      TEXT,
    email    TEXT UNIQUE
);
CREATE TABLE bestellung (
    bestell_id INTEGER PRIMARY KEY,
    kunde_id   INTEGER NOT NULL REFERENCES kunde(kunde_id),
    datum      TEXT NOT NULL,
    betrag     REAL CHECK (betrag >= 0)
);
INSERT INTO kunde VALUES (1, 'Anna Berger', 'Graz', 'anna@example.at');
INSERT INTO kunde VALUES (2, 'Bernd Huber', 'Wien', 'bernd@example.at');
INSERT INTO kunde VALUES (3, 'Clara Moser', 'Linz', NULL);
INSERT INTO bestellung VALUES (101, 1, '2026-09-03', 120.50);
INSERT INTO bestellung VALUES (102, 1, '2026-10-01', 80.00);
INSERT INTO bestellung VALUES (103, 2, '2026-10-12', 310.00);
""")
for fehler_sql in ("INSERT INTO bestellung VALUES (104, 99, '2026-10-20', 10)",
                   "INSERT INTO bestellung VALUES (105, 1, '2026-10-20', -5)",
                   "INSERT INTO kunde VALUES (4, 'Dora', 'Wien', 'anna@example.at')",
                   "INSERT INTO kunde VALUES (5, NULL, 'Wien', 'x@example.at')"):
    try:
        db.execute(fehler_sql)
    except sqlite3.IntegrityError as e:
        print("abgelehnt:", e)

print()
for titel, sql in [
    ("a) E-Mail auf example.at", "SELECT name FROM kunde WHERE email LIKE '%@example.at'"),
    ("b) Bestellungen je Kunde", "SELECT k.name, COUNT(b.bestell_id) FROM kunde k LEFT JOIN bestellung b ON b.kunde_id = k.kunde_id GROUP BY k.name ORDER BY k.name"),
    ("c) Durchschnitt je Ort über 100", "SELECT k.ort, AVG(b.betrag) FROM kunde k JOIN bestellung b ON b.kunde_id = k.kunde_id GROUP BY k.ort HAVING AVG(b.betrag) > 100 ORDER BY k.ort"),
]:
    print("--", titel)
    for zeile in db.execute(sql):
        print("  ", zeile)
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
abgelehnt: FOREIGN KEY constraint failed
abgelehnt: CHECK constraint failed: betrag >= 0
abgelehnt: UNIQUE constraint failed: kunde.email
abgelehnt: NOT NULL constraint failed: kunde.name

-- a) E-Mail auf example.at
   ('Anna Berger',)
   ('Bernd Huber',)
-- b) Bestellungen je Kunde
   ('Anna Berger', 2)
   ('Bernd Huber', 1)
   ('Clara Moser', 0)
-- c) Durchschnitt je Ort über 100
   ('Graz', 100.25)
   ('Wien', 310.0)
```

*Kontrolle:* Du erklärst, warum Clara in b) mit 0 erscheint (LEFT JOIN) und in c) fehlt (JOIN), und warum die vier Einfügeversuche abgelehnt werden.

### Aufgabe 2: Telefonnummern in einer CSV prüfen

Eine Telefonnummer ist gültig, wenn sie mit `+43` oder `0` beginnt und danach nur Ziffern und Leerzeichen enthält. Ungültige Zeilen werden mit Zeilennummer ausgegeben (die Kopfzeile ist Zeile 1).

Speichere als `a2.py`:

```python
import csv
import io
import re

TEXT = "name,telefon\nAnna,+43 316 123456\nBernd,0316/998877\nClara,0664 1234567\nDora,12345\n"
muster = re.compile(r"^(\+43|0)[0-9 ]+$")
for nr, zeile in enumerate(csv.DictReader(io.StringIO(TEXT)), start=2):
    if not muster.match(zeile["telefon"]):
        print(f"Zeile {nr}: ungueltig -> {zeile['telefon']}")
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Zeile 3: ungueltig -> 0316/998877
Zeile 5: ungueltig -> 12345
```

*Kontrolle:* Du erklärst, warum die Zählung bei 2 beginnt und warum `0316/998877` durchfällt.

### Aufgabe 3: Mittelwert oder Median?

Eine Gehaltsliste enthält einen Ausreißer. `statistics` berechnet Mittelwert und Median.

Speichere als `a3.py`:

```python
import statistics

gehaelter = [2800, 3000, 3100, 3200, 3000, 30000]
print("Mittelwert:", round(statistics.mean(gehaelter), 2))
print("Median:    ", statistics.median(gehaelter))
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Mittelwert: 7516.67
Median:     3050.0
```

*Kontrolle:* Du begründest, welcher Wert das typische Gehalt besser beschreibt, und nennst eine passende Diagrammart (Histogramm).

### Aufgabe 4: Geld und Gleitkomma

Warum man Geldbeträge nicht als `float` rechnet: derselbe Betrag mit `float`, `Decimal` und in Cent.

Speichere als `a4.py`:

```python
from decimal import Decimal

print("float:  ", 0.1 + 0.2, 0.1 + 0.2 == 0.3)
print("Decimal:", Decimal("0.1") + Decimal("0.2"), Decimal("0.1") + Decimal("0.2") == Decimal("0.3"))
print("Cent:   ", 10 + 20, 10 + 20 == 30)
```

Starte:

```bash
python3 a4.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
float:   0.30000000000000004 False
Decimal: 0.3 True
Cent:    30 True
```

*Kontrolle:* Du nennst zwei richtige Wege für Geldbeträge (Decimal, ganze Cent).

## Hinweise

- Aufgabe 1 enthält die Beispieldatenbank des Skripts; sie läuft im Arbeitsspeicher (`:memory:`).
- In Aufgabe 2 gelten nur die genannten Regeln, keine echte Telefonnummernprüfung.
- Die Namen und Gehälter sind erfunden.

## Kontrollfragen

1. Was liefert `HAVING` im Unterschied zu `WHERE`?
2. Warum ist `NULL <> 'x'` nicht wahr? (siehe Skript, 6.4)
3. Wann nimmt man den Median?
4. Warum rechnet man Geld nicht mit `float`?

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** Zuerst vier Ablehnungen der fehlerhaften Einfügeversuche, danach a) Anna und Bernd, b) Anna 2, Bernd 1, Clara 0, c) Graz 100,25 und Wien 310,0 (Linz fehlt).

**Aufgabe 2:** Zeile 3 (`0316/998877`) und Zeile 5 (`12345`).

**Aufgabe 3:** Mittelwert 7516,67, Median 3050,0.

**Aufgabe 4:** `float` ergibt `0.30000000000000004` und `False`; `Decimal` und Cent ergeben genau 0,3 beziehungsweise 30 und `True`.

**Kontrollfragen:** (1) `HAVING` filtert nach der Gruppierung, `WHERE` davor. (2) Der Vergleich mit `NULL` ergibt weder wahr noch falsch. (3) Bei Ausreißern. (4) Weil Dezimalzahlen binär nicht exakt gespeichert werden.

</details>

## Erweiterungen

- Ergänze eine Abfrage: Kunden, die im Oktober 2026 bestellt haben.
- Berechne in Aufgabe 3 den Median ohne den Ausreißer und vergleiche.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 06.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
