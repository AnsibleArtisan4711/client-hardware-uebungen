# Übung Modul 11: Governance, Datenschutz, Compliance und Standards

| | |
|---|---|
| **Geschätzte Zeit** | 2 bis 3 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Aufbewahrungsfristen mit einer Sperre (Legal Hold) prüfen.
- Geräte nach Patch-Stand auswerten.
- Eine Hash-Kette für Protokolle bauen und ihre Grenzen zeigen.
- Nachweise als Teil von Compliance verstehen.

## Voraussetzungen

Python ab 3.10; Skript Modul 11 gelesen (besonders 11.4 und 11.7). Die Hinweise zu Datenschutz sind Orientierung, keine Rechtsberatung.

## Hintergrund

Governance legt Ziele, Rollen und Regeln fest; Compliance weist die Einhaltung nach. **Aufbewahrung** und **Löschung** folgen Fristen, die durch eine Sperre ausgesetzt werden können. **Nachweise** müssen manipulationssicher sein: Eine Hash-Kette erkennt Änderungen, ein extern gesicherter Endhash schützt auch gegen eine Neuberechnung.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **Legal Hold** | Sperre, die Löschen trotz abgelaufener Frist verhindert |
| **Hash** | Prüfsumme eines Inhalts |
| **Hash-Kette** | jeder Eintrag enthält den Hash des vorherigen |
| **Nachweis** | dokumentierter Beleg für eine Maßnahme |

## Material

Terminal und Texteditor; Python 3.

## Aufgabe

### Aufgabe 1: Aufbewahrung

Ergänze eine Sperre.

### Aufgabe 2: Patch-Stand

Melde veraltete Geräte.

### Aufgabe 3: Protokollkette

Zeige die Wirkung des Endhashs.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen wie beschrieben.*

### Vorbereitung

```bash
mkdir -p ~/uebung11 && cd ~/uebung11
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung11`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: Aufbewahrungsfristen mit Legal Hold

Die Aufbewahrungsprüfung aus Abschnitt 11.4 wird um einen Merker `sperre` ergänzt: Ein gesperrter Datensatz (Legal Hold) wird nie als löschbar gemeldet. **Die Prüfung der Sperre steht vor der Fristprüfung**, sonst würde sie nie greifen.

Speichere als `a1.py`:

```python
from datetime import date

heute = date(2026, 10, 24)
REGELN = {"oeffentlich": None, "intern": 3, "vertraulich": 7, "streng vertraulich": 10}
daten = [
    ("Pressemitteilung", "oeffentlich", date(2020, 1, 10)),
    ("Protokoll Teamsitzung", "intern", date(2022, 5, 3)),
    ("Rechnung Lieferant", "vertraulich", date(2019, 6, 30)),
    ("Gehaltsliste", "streng vertraulich", date(2015, 12, 31)),
    ("Lohnkonto", "vertraulich", date(2021, 3, 1)),
]

def ende(d, jahre):
    try:
        return d.replace(year=d.year + jahre)
    except ValueError:
        return d.replace(year=d.year + jahre, day=28)

for name, klasse, erstellt in daten:
    jahre = REGELN[klasse]
    if jahre is None:
        print(f"{name:24} {klasse:19} keine feste Frist")
        continue
    e = ende(erstellt, jahre)
    status = "LOESCHEN/PRUEFEN" if e < heute else "aufbewahren"
    print(f"{name:24} {klasse:19} Frist bis {e.isoformat()} -> {status}")

print()
neu = [("Vertrag A", "vertraulich", date(2019, 1, 1), False),
       ("Vertrag B", "vertraulich", date(2019, 1, 1), True)]
for name, klasse, erstellt, sperre in neu:
    if sperre:
        print(f"{name:10} gesperrt (Legal Hold), nicht loeschen")
    elif ende(erstellt, REGELN[klasse]) < heute:
        print(f"{name:10} Frist abgelaufen -> LOESCHEN/PRUEFEN")
    else:
        print(f"{name:10} aufbewahren")
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Pressemitteilung         oeffentlich         keine feste Frist
Protokoll Teamsitzung    intern              Frist bis 2025-05-03 -> LOESCHEN/PRUEFEN
Rechnung Lieferant       vertraulich         Frist bis 2026-06-30 -> LOESCHEN/PRUEFEN
Gehaltsliste             streng vertraulich  Frist bis 2025-12-31 -> LOESCHEN/PRUEFEN
Lohnkonto                vertraulich         Frist bis 2028-03-01 -> aufbewahren

Vertrag A  Frist abgelaufen -> LOESCHEN/PRUEFEN
Vertrag B  gesperrt (Legal Hold), nicht loeschen
```

*Kontrolle:* Du erklärst, was ein Legal Hold ist und wer ihn anordnet (siehe Skript).

### Aufgabe 2: Geräte ohne aktuelles Update

Eine Geräteliste (Kennung, Betriebssystem, letztes Update) wird ausgewertet: gemeldet werden Geräte, deren letztes Update mehr als 90 Tage vor dem 24. 10. 2026 liegt, sortiert nach Alter. Die Daten sind erfunden.

Speichere als `a2.py`:

```python
from datetime import date

heute = date(2026, 10, 24)
geraete = [("PC-001", "Windows 11", date(2026, 10, 1)),
           ("PC-002", "Windows 11", date(2026, 5, 20)),
           ("PC-003", "Windows 10", date(2025, 12, 1)),
           ("SRV-01", "Server 2022", date(2026, 7, 1))]
alt = [(n, os_, (heute - d).days) for n, os_, d in geraete if (heute - d).days > 90]
for n, os_, tage in sorted(alt, key=lambda x: -x[2]):
    print(f"{n} {os_:12} letztes Update vor {tage} Tagen")
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
PC-003 Windows 10   letztes Update vor 327 Tagen
PC-002 Windows 11   letztes Update vor 157 Tagen
SRV-01 Server 2022  letztes Update vor 115 Tagen
```

*Kontrolle:* Du erklärst, was `key=lambda x: -x[2]` bewirkt.

### Aufgabe 3: Protokollkette und extern gesicherter Endhash

Die Hash-Kette aus Abschnitt 11.7 erkennt Änderungen an einem Eintrag. Ein Angreifer, der **alle** folgenden Hashes neu berechnet, erzeugt aber eine in sich stimmige Kette. Erkannt wird das erst, wenn der **letzte Hash** extern gesichert wurde.

Speichere als `a3.py`:

```python
import hashlib, json

def eintrag_bauen(kette, wer, was, zeit):
    vor = kette[-1]["hash"] if kette else "0" * 64
    inhalt = {"wer": wer, "was": was, "zeit": zeit, "vorher": vor}
    h = hashlib.sha256(json.dumps(inhalt, sort_keys=True).encode()).hexdigest()
    kette.append({**inhalt, "hash": h})

def pruefen(kette):
    vor = "0" * 64
    for i, e in enumerate(kette):
        inhalt = {k: e[k] for k in ("wer", "was", "zeit", "vorher")}
        if e["vorher"] != vor:
            return f"Kette gebrochen bei Eintrag {i}"
        if hashlib.sha256(json.dumps(inhalt, sort_keys=True).encode()).hexdigest() != e["hash"]:
            return f"Eintrag {i} veraendert"
        vor = e["hash"]
    return "Kette intakt"

k = []
eintrag_bauen(k, "anna", "Konto bernd angelegt", "2026-10-20T09:00")
eintrag_bauen(k, "admin", "Rolle Buchhaltung vergeben", "2026-10-20T09:05")
eintrag_bauen(k, "admin", "Konto bernd gesperrt", "2026-10-21T17:30")
print(pruefen(k))


def endhash(kette):
    return kette[-1]["hash"]


gesichert = endhash(k)  # extern ablegen, zum Beispiel ausdrucken oder getrennt speichern
k[1]["was"] = "nichts passiert"
print("nach Aenderung:", pruefen(k))

vor = k[0]["hash"]  # Angreifer berechnet alle Hashes ab Eintrag 1 neu
for e in k[1:]:
    e["vorher"] = vor
    inhalt = {x: e[x] for x in ("wer", "was", "zeit", "vorher")}
    e["hash"] = hashlib.sha256(json.dumps(inhalt, sort_keys=True).encode()).hexdigest()
    vor = e["hash"]
print("nach Neuberechnung:", pruefen(k))
print("Endhash wie extern gesichert:", endhash(k) == gesichert)
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Kette intakt
nach Aenderung: Eintrag 1 veraendert
nach Neuberechnung: Kette intakt
Endhash wie extern gesichert: False
```

*Kontrolle:* Du erklärst, warum die externe Ablage des Endhashs den Schutz erst bewirkt.

## Hinweise

- Alle Daten sind erfunden.
- Die Fristen im Beispiel sind Lernwerte; reale Fristen richten sich nach der Rechtslage und müssen geprüft werden.
- Die Hash-Kette ist ein Lernmodell. Echte Protokollsysteme nutzen weitere Schutzmaßnahmen.

## Kontrollfragen

1. Warum steht die Prüfung der Sperre vor der Fristprüfung?
2. Was erkennt die Hash-Kette, und was nicht?
3. Welchen Unterschied macht ein extern gesicherter Endhash?
4. Was bedeutet Funktionstrennung? (siehe Skript)

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** Nach den fünf Zeilen der Skript-Prüfung: Vertrag A wird zur Prüfung auf Löschung gemeldet, Vertrag B bleibt trotz abgelaufener Frist gesperrt.

**Aufgabe 2:** PC-003 (327 Tage), PC-002 (157 Tage), SRV-01 (115 Tage); PC-001 ist mit 23 Tagen unauffällig.

**Aufgabe 3:** Nach der Änderung `Eintrag 1 veraendert`; nach der Neuberechnung `Kette intakt`; der Endhash weicht vom extern gesicherten ab (`False`).

**Kontrollfragen:** (1) Sonst würde die Sperre nie greifen. (2) Sie erkennt Änderungen einzelner Einträge, aber keine vollständige Neuberechnung. (3) Dann fällt die Fälschung am abweichenden Endhash auf. (4) Eine kritische Aufgabe wird nicht von einer Person allein beantragt, genehmigt und umgesetzt.

</details>

## Erweiterungen

- Schreibe die Hash-Kette in eine Datei und lies sie wieder ein.
- Ergänze in Aufgabe 2 eine Spalte „Ampel“ (grün bis 30, gelb bis 90, rot darüber).

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 11.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
