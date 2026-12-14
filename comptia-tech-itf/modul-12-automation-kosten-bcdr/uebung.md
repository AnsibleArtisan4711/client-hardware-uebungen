# Übung Modul 12: Automation, Kosten, Migration und BCDR-Grundlagen

| | |
|---|---|
| **Geschätzte Zeit** | 2 bis 3 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Gesamtkosten (TCO) berechnen und vergleichen.
- Abhängigkeiten ordnen und Zyklen erkennen.
- Sicherungsarten nach Speicherbedarf und Wiederherstellung vergleichen.
- RPO und RTO einordnen.

## Voraussetzungen

Python ab 3.10 (`graphlib` ab 3.9); Skript Modul 12 gelesen (besonders 12.6).

## Hintergrund

Entscheidungen im Betrieb brauchen Zahlen: **TCO** zeigt Gesamtkosten, **Abhängigkeitsgraphen** ordnen Migrationen, und **Sicherungsarten** tauschen Speicher gegen Wiederherstellungszeit. RPO beschreibt den tolerierbaren Datenverlust, RTO die tolerierbare Wiederherstellungszeit.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **TCO** | Gesamtkosten über die Nutzungsdauer |
| **RPO** | tolerierbarer Datenverlust in Zeit |
| **RTO** | tolerierbare Zeit bis zum Wiederanlauf |
| **Zyklus** | Abhängigkeiten, die sich im Kreis bedingen |

## Material

Terminal und Texteditor; Python 3.

## Aufgabe

### Aufgabe 1: TCO

Vergleiche zwei Geräte.

### Aufgabe 2: Umzug

Ordne Abhängigkeiten und finde einen Kreis.

### Aufgabe 3: Sicherung

Vergleiche differenzielle und inkrementelle Sicherung.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen wie beschrieben.*

### Vorbereitung

```bash
mkdir -p ~/uebung12 && cd ~/uebung12
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung12`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: Gesamtkosten (TCO) vergleichen

Zwei Geräte über vier Jahre: A (Anschaffung 800, Energie 120 und Wartung 80 pro Jahr) und B (600, 200 und 150 pro Jahr). Die Anschaffung allein täuscht.

Speichere als `a1.py`:

```python
def tco(anschaffung, energie, wartung, jahre):
    return anschaffung + (energie + wartung) * jahre


a = tco(800, 120, 80, 4)
b = tco(600, 200, 150, 4)
print("A:", a, "pro Jahr", a / 4)
print("B:", b, "pro Jahr", b / 4)
print("Guenstiger:", "A" if a < b else "B")
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
A: 1600 pro Jahr 400.0
B: 2000 pro Jahr 500.0
Guenstiger: A
```

*Kontrolle:* Du nennst mindestens fünf Posten der TCO.

### Aufgabe 2: Umzugsreihenfolge und Zyklus

Mit `graphlib.TopologicalSorter` wird aus Abhängigkeiten eine Umzugsreihenfolge bestimmt. Eine zusätzliche Abhängigkeit „Storage braucht App“ erzeugt einen Kreis. Weil die Reihenfolge von Elementen gleicher Ebene nicht festgelegt ist, prüft das Programm die Gültigkeit, statt eine feste Reihenfolge zu erwarten.

Speichere als `a2.py`:

```python
from graphlib import CycleError, TopologicalSorter


def gueltig(reihenfolge, abhaengig):
    pos = {n: i for i, n in enumerate(reihenfolge)}
    return all(pos[v] < pos[n] for n, vs in abhaengig.items() for v in vs)


g = {"App": {"DB", "Cache"}, "DB": {"Storage"}, "Cache": set(), "Storage": set()}
reihenfolge = list(TopologicalSorter(g).static_order())
print("Reihenfolge gueltig:", gueltig(reihenfolge, g), "| letzter Schritt:", reihenfolge[-1])

g["Storage"] = {"App"}
try:
    list(TopologicalSorter(g).static_order())
except CycleError as e:
    print("Zirkulaere Abhaengigkeit unter:", sorted(set(e.args[1])))
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Reihenfolge gueltig: True | letzter Schritt: App
Zirkulaere Abhaengigkeit unter: ['App', 'DB', 'Storage']
```

*Kontrolle:* Du erklärst, was ein Kreis für die Planung bedeutet (Abhängigkeiten klären oder gemeinsam umziehen).

### Aufgabe 3: Speicherbedarf der Sicherungsarten

Die Simulation aus Abschnitt 12.6 wird mit den Werten der Aufgabe aufgerufen: 7 Tage, 200 GB Daten, 8 GB Änderung pro Tag, Vollsicherung am Tag 0.

Speichere als `a3.py`:

```python
def simuliere(modus, tage=7, vollsicherung_tag=0, daten_gb=100, aenderung_gb=5):
    belegt = 0
    letzter_voll = None
    liste = []
    for tag in range(tage):
        if tag == vollsicherung_tag:
            groesse, art = daten_gb, "voll"
            letzter_voll = tag
        elif modus == "differenziell":
            groesse, art = aenderung_gb * (tag - letzter_voll), "diff"
        else:
            groesse, art = aenderung_gb, "inkr"
        belegt += groesse
        liste.append((tag, art, groesse))
    return belegt, liste

for modus in ("differenziell", "inkrementell"):
    belegt, liste = simuliere(modus)
    print(modus, "gesamt", belegt, "GB:", [f"{t}:{a}{g}" for t, a, g in liste])

def wiederherstellung(modus, tag):
    if modus == "differenziell":
        return ["Vollsicherung Tag 0"] + ([f"Differenz Tag {tag}"] if tag > 0 else [])
    return ["Vollsicherung Tag 0"] + [f"Inkrement Tag {t}" for t in range(1, tag + 1)]

for modus in ("differenziell", "inkrementell"):
    print("Restore Tag 6 mit", modus, "->", len(wiederherstellung(modus, 6)), "Teile")

print()
for modus in ("differenziell", "inkrementell"):
    belegt, liste = simuliere(modus, tage=7, daten_gb=200, aenderung_gb=8)
    print(f"{modus:14} {belegt} GB | Restore Tag 6: {len(wiederherstellung(modus, 6))} Teile")
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
differenziell gesamt 205 GB: ['0:voll100', '1:diff5', '2:diff10', '3:diff15', '4:diff20', '5:diff25', '6:diff30']
inkrementell gesamt 130 GB: ['0:voll100', '1:inkr5', '2:inkr5', '3:inkr5', '4:inkr5', '5:inkr5', '6:inkr5']
Restore Tag 6 mit differenziell -> 2 Teile
Restore Tag 6 mit inkrementell -> 7 Teile

differenziell  368 GB | Restore Tag 6: 2 Teile
inkrementell   248 GB | Restore Tag 6: 7 Teile
```

Bei sehr kurzem RTO ist das differenzielle Verfahren günstiger: weniger Teile müssen nacheinander eingespielt werden. Der Preis ist der höhere Speicherbedarf.

*Kontrolle:* Du erklärst den Zusammenhang von RPO und RTO mit der Wahl der Sicherungsart.

## Hinweise

- Die Zahlen sind Beispielwerte.
- Die Reihenfolge innerhalb einer Ebene ist bei `graphlib` nicht festgelegt; deshalb wird sie nur auf Gültigkeit geprüft.
- Die Simulation berücksichtigt keine Komprimierung und keine Aufbewahrungsdauer.

## Kontrollfragen

1. Welche Posten gehören zur TCO?
2. Was bedeutet ein Kreis in den Abhängigkeiten?
3. Wie viele Teile braucht eine Wiederherstellung am Tag 6 differenziell, wie viele inkrementell?
4. Wie wird die Sicherung nach RPO und RTO gewählt?

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** A kostet 1 600 (400 pro Jahr), B 2 000 (500 pro Jahr); A ist günstiger, obwohl B in der Anschaffung 200 billiger ist.

**Aufgabe 2:** Die Reihenfolge ist gültig, der letzte Schritt ist `App`. Mit „Storage braucht App“ meldet das Programm den Kreis unter `App`, `DB` und `Storage`.

**Aufgabe 3:** Differenziell 368 GB mit 2 Teilen, inkrementell 248 GB mit 7 Teilen (siehe Ausgabe).

**Kontrollfragen:** (1) Anschaffung, Energie und Kühlung, Lizenzen, Support und Wartung, Personal, Schulung, Entsorgung, abzüglich Restwert. (2) Die Systeme bedingen sich im Kreis; sie müssen gemeinsam oder nach Auflösung der Abhängigkeit umziehen. (3) 2 und 7. (4) Das RPO bestimmt die Häufigkeit, das RTO die Wiederherstellungsdauer und damit die Sicherungsart.

</details>

## Erweiterungen

- Rechne die TCO für 6 statt 4 Jahre und finde den Umkehrpunkt.
- Ergänze die Simulation um eine wöchentliche Vollsicherung.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 12.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
