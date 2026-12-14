# Übung Modul 07: Softwareentwicklung, Logik und Scripting-Grundlagen

| | |
|---|---|
| **Geschätzte Zeit** | 2 bis 3 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Kleine Funktionen mit Schleifen und Verzweigungen schreiben und mit Grenzwerten testen.
- Einen Trockenlauf einbauen.
- Datentypen unterscheiden.
- Kommazahlen richtig vergleichen.

## Voraussetzungen

Python ab 3.10; Skript Modul 07 gelesen.

## Hintergrund

Programme bestehen aus **Sequenz, Verzweigung und Schleife**. Gute Skripte sind klein, getestet und sicher voreingestellt: Vor dem Löschen steht ein Trockenlauf. Die häufigsten Fehler sind Grenzfehler und Typfehler.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **Trockenlauf** | zeigt, was geschehen würde, ohne es zu tun |
| **Grenzwert** | Wert genau an einer Schwelle, hier 70 und 90 |
| **Typ** | Art eines Wertes, etwa `int`, `float`, `str` |
| **Toleranz** | erlaubte kleine Abweichung beim Vergleich |

## Material

Terminal und Texteditor; Python 3.

## Aufgabe

### Aufgabe 1: Maximum

Finde die größte Zahl ohne `max()`.

### Aufgabe 2: Ampel

Gib eine Ampelfarbe aus.

### Aufgabe 3: Aufräumen

Baue einen Trockenlauf.

### Aufgabe 4: Typen

Prüfe Typen und Kommazahlen.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen wie beschrieben.*

### Vorbereitung

```bash
mkdir -p ~/uebung07 && cd ~/uebung07
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung07`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: Die größte Zahl ohne `max()`

`groesste_zahl` liefert die größte Zahl einer Liste, bei einer leeren Liste `None`. Beginne mit dem ersten Element, nicht mit 0.

Speichere als `a1.py`:

```python
def groesste_zahl(zahlen):
    if not zahlen:
        return None
    groesste = zahlen[0]
    for z in zahlen[1:]:
        if z > groesste:
            groesste = z
    return groesste


print(groesste_zahl([3, 9, 2]), groesste_zahl([-5, -1, -9]), groesste_zahl([]))
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
9 -1 None
```

*Kontrolle:* Du erklärst, was bei Start mit 0 für lauter negative Zahlen passieren würde.

### Aufgabe 2: Eine Ampel für die Speicherauslastung

`ampel` liefert „gruen“ (unter 70), „gelb“ (70 bis unter 90) oder „rot“ (ab 90). Die Grenzwerte werden mit getestet.

Speichere als `a2.py`:

```python
def ampel(prozent):
    if prozent >= 90:
        return "rot"
    elif prozent >= 70:
        return "gelb"
    return "gruen"


for wert in (12, 70, 89.9, 90, 95):
    print(wert, ampel(wert))
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
12 gruen
70 gelb
89.9 gelb
90 rot
95 rot
```

*Kontrolle:* Du begründest, warum die Grenzen 70 und 90 mit getestet werden.

### Aufgabe 3: Aufräumen mit Trockenlauf

Das Skript findet `.tmp`-Dateien. Mit `trocken=True` (Standard) wird **nichts** gelöscht; erst `trocken=False` löscht. Es arbeitet in einem eigenen Testordner.

Speichere als `a3.py`:

```python
import pathlib


def aufraeumen(ordner, trocken=True):
    for p in sorted(pathlib.Path(ordner).glob("*.tmp")):
        print(("WUERDE LOESCHEN: " if trocken else "LOESCHE: ") + p.name)
        if not trocken:
            p.unlink()


d = pathlib.Path("testordner")
d.mkdir(exist_ok=True)
for n in ("a.tmp", "b.tmp", "c.txt"):
    (d / n).write_text("x")
aufraeumen(d)
print("vorhanden:", sorted(p.name for p in d.iterdir()))
aufraeumen(d, trocken=False)
print("vorhanden:", sorted(p.name for p in d.iterdir()))
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
WUERDE LOESCHEN: a.tmp
WUERDE LOESCHEN: b.tmp
vorhanden: ['a.tmp', 'b.tmp', 'c.txt']
LOESCHE: a.tmp
LOESCHE: b.tmp
vorhanden: ['c.txt']
```

*Kontrolle:* Du erklärst, warum `trocken=True` die sichere Voreinstellung ist.

### Aufgabe 4: Typen und der Vergleich von Kommazahlen

Typen und Verhalten der Werte aus der Übungsaufgabe 2 des Skripts, dazu der Vergleich mit Toleranz.

Speichere als `a4.py`:

```python
import math

for w in ("42", 42, 4.2, True, [4, 2]):
    print(repr(w), type(w).__name__)
print("42" + "42", int("42") + int("42"))
print(0.1 + 0.2, 0.1 + 0.2 == 0.3, math.isclose(0.1 + 0.2, 0.3))
```

Starte:

```bash
python3 a4.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
'42' str
42 int
4.2 float
True bool
[4, 2] list
4242 84
0.30000000000000004 False True
```

*Kontrolle:* Du erklärst, warum man Kommazahlen mit Toleranz vergleicht.

## Hinweise

- Aufgabe 3 löscht nur Dateien im eigenen Testordner `testordner`.
- `89.9` ist eine Kommazahl; Grenzwerte werden auch mit ganzen Zahlen geprüft.
- In Aufgabe 4 steht der Wert `True` für den Typ `bool`.

## Kontrollfragen

1. Was liefert `groesste_zahl([])`?
2. Warum prüfst du die Grenzen?
3. Was bewirkt `trocken=True`?
4. Warum ist `0.1 + 0.2 == 0.3` falsch?

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** `9 -1 None`.

**Aufgabe 2:** 12 gruen, 70 gelb, 89.9 gelb, 90 rot, 95 rot.

**Aufgabe 3:** Zuerst `WUERDE LOESCHEN: a.tmp` und `b.tmp`, alle drei Dateien bleiben; dann `LOESCHE:`, danach bleibt nur `c.txt`.

**Aufgabe 4:** Typen `str`, `int`, `float`, `bool`, `list`; `"42" + "42"` ergibt `4242`, die Zahlen ergeben `84`; `0.1 + 0.2` ist `0.30000000000000004` und `False`, mit `math.isclose` `True`.

**Kontrollfragen:** (1) `None`. (2) Weil dort die Fehler am häufigsten sind. (3) Es wird nichts gelöscht. (4) Weil Dezimalzahlen binär nicht exakt gespeichert werden.

</details>

## Erweiterungen

- Ergänze `aufraeumen` um eine Altersgrenze (nur Dateien über 7 Tage).
- Schreibe zu `ampel` Tests mit `assert`.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 07.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
