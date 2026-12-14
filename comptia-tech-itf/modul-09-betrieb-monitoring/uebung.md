# Übung Modul 09: Betrieb, Monitoring, Logging und Supportprozesse

| | |
|---|---|
| **Geschätzte Zeit** | 2 bis 3 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Logs nach Stufe und Quelle auswerten.
- Ein einfaches Risikomodell für Änderungen erweitern.
- Belegungswerte hochrechnen.
- Verfügbarkeitszusagen in Ausfallzeit umrechnen.

## Voraussetzungen

Python ab 3.10 (`statistics.linear_regression` ab 3.10); Skript Modul 09 gelesen (besonders 9.6).

## Hintergrund

Betrieb heißt beobachten, auswerten und vorausschauen. **Logs** und **Metriken** zeigen den Zustand, ein **Risikomodell** ordnet Änderungen ein, und **Prognosen** sagen, wann ein Engpass droht. Ein SLA nennt die erlaubte Ausfallzeit.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **SLA** | vereinbarte Dienstgüte, zum Beispiel Verfügbarkeit |
| **Metrik** | gemessene Größe, zum Beispiel Füllgrad |
| **Change** | geplante Änderung mit Bewertung |
| **Alarmmüdigkeit** | zu viele folgenlose Alarme |

## Material

Terminal und Texteditor; Python 3.

## Aufgabe

### Aufgabe 1: Log

Zähle Fehler je Quelle.

### Aufgabe 2: Risiko

Erweitere die Bewertung um die Reichweite.

### Aufgabe 3: Prognose

Rechne die Füllung hoch.

### Aufgabe 4: SLA

Rechne Verfügbarkeit in Ausfallzeit um.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen wie beschrieben.*

### Vorbereitung

```bash
mkdir -p ~/uebung09 && cd ~/uebung09
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung09`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: Fehler je Quelle zählen

Aus einem Log mit Zeilen im Format `ZEIT STUFE QUELLE: TEXT` werden die Zeilen der Stufe ERROR gefiltert und je Quelle gezählt. Die Beispielzeilen sind erfunden.

Speichere als `a1.py`:

```python
import re
from collections import Counter

LOG = """08:00 INFO app: Start
08:05 ERROR db: Verbindung verloren
08:06 ERROR db: Wiederholung fehlgeschlagen
08:07 WARNING web: langsame Antwort
08:09 ERROR web: 500 Interner Fehler
08:10 INFO app: Weiter
"""
muster = re.compile(r"^(\S+) (\w+)\s+(\w+): (.*)$")
je_quelle = Counter()
for zeile in LOG.splitlines():
    zeit, stufe, quelle, text = muster.match(zeile).groups()
    if stufe == "ERROR":
        je_quelle[quelle] += 1
print(dict(je_quelle))
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
{'db': 2, 'web': 1}
```

*Kontrolle:* Du erklärst, was `\S+`, `\w+` und `(.*)` im Muster erfassen.

### Aufgabe 2: Change-Risiko mit betroffenen Personen

Die Funktion `risiko` aus Abschnitt 9.6 bewertet eine Änderung mit Punkten. Neu: die Zahl der betroffenen Personen (bis 10: 0 Punkte, bis 100: 1 Punkt, darüber 2 Punkte). Weil die Fälle des Skripts diesen Wert nicht haben, wird er mit `.get(..., 0)` gelesen.

Speichere als `a2.py`:

```python
def risiko(aenderung):
    punkte = 0
    n = aenderung.get("anwender_betroffen", 0)
    punkte += 0 if n <= 10 else (1 if n <= 100 else 2)
    punkte += {"niedrig": 1, "mittel": 2, "hoch": 4}[aenderung["kritikalitaet"]]
    punkte += 0 if aenderung["getestet"] else 3
    punkte += 0 if aenderung["rollback"] else 3
    punkte += 0 if aenderung["im_wartungsfenster"] else 2
    punkte += 0 if aenderung["informiert"] else 1
    if punkte <= 2:
        art = "Standardaenderung (vorab freigegeben)"
    elif punkte <= 6:
        art = "Normale Aenderung (Freigabe durch Change-Verantwortliche)"
    else:
        art = "Hohes Risiko (nachbessern oder Notfallverfahren pruefen)"
    return punkte, art

faelle = {
    "Monatliches Windows-Update Testgruppe":
        dict(kritikalitaet="niedrig", getestet=True, rollback=True,
             im_wartungsfenster=True, informiert=True),
    "Firewall-Regel fuer neuen Dienst":
        dict(kritikalitaet="hoch", getestet=True, rollback=True,
             im_wartungsfenster=True, informiert=True),
    "Datenbank-Upgrade ohne Test, tagsueber":
        dict(kritikalitaet="hoch", getestet=False, rollback=False,
             im_wartungsfenster=False, informiert=False),
}
for name, a in faelle.items():
    punkte, art = risiko(a)
    print(f"{punkte:2} Punkte | {art} | {name}")

neu = dict(kritikalitaet="niedrig", getestet=True, rollback=True,
           im_wartungsfenster=True, informiert=True, anwender_betroffen=250)
punkte, art = risiko(neu)
print(f"{punkte:2} Punkte | {art} | 250 Betroffene, sonst alles abgesichert")
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
 1 Punkte | Standardaenderung (vorab freigegeben) | Monatliches Windows-Update Testgruppe
 4 Punkte | Normale Aenderung (Freigabe durch Change-Verantwortliche) | Firewall-Regel fuer neuen Dienst
13 Punkte | Hohes Risiko (nachbessern oder Notfallverfahren pruefen) | Datenbank-Upgrade ohne Test, tagsueber
 3 Punkte | Normale Aenderung (Freigabe durch Change-Verantwortliche) | 250 Betroffene, sonst alles abgesichert
```

*Kontrolle:* Du erklärst, warum die Reichweite in die Bewertung gehört.

### Aufgabe 3: Wann ist der Datenträger voll?

Mit einer linearen Regression wird aus den wöchentlichen Belegungswerten (GB) abgeschätzt, wann 90 Prozent von 600 GB erreicht sind.

Speichere als `a3.py`:

```python
import statistics

wochen = [1, 2, 3, 4, 5, 6]
belegt = [300, 312, 325, 340, 352, 366]
steigung, achse = statistics.linear_regression(wochen, belegt)
ziel = 0.9 * 600
woche = (ziel - achse) / steigung
print(f"Wachstum: {steigung:.1f} GB/Woche")
print(f"90 Prozent ({ziel:.0f} GB) in Woche {woche:.1f}, also {woche - 6:.1f} Wochen nach Woche 6")
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Wachstum: 13.3 GB/Woche
90 Prozent (540 GB) in Woche 19.1, also 13.1 Wochen nach Woche 6
```

Empfehlung (Beispiel): innerhalb von etwa acht Wochen aufräumen oder erweitern, damit noch Reserve für Lieferzeit und Umsetzung bleibt, und die Prognose laufend prüfen.

*Kontrolle:* Du nennst Grenzen der Prognose (gleichbleibendes Wachstum wird angenommen).

### Aufgabe 4: Erlaubte Ausfallzeit nach SLA

Wie viele Stunden Ausfall pro Jahr erlauben 99,9 und 99,99 Prozent Verfügbarkeit?

Speichere als `a4.py`:

```python
for v in (99.9, 99.99):
    stunden = 8760 * (1 - v / 100)
    print(f"{v} %: {stunden:.3f} Stunden = {stunden * 60:.1f} Minuten pro Jahr")
```

Starte:

```bash
python3 a4.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
99.9 %: 8.760 Stunden = 525.6 Minuten pro Jahr
99.99 %: 0.876 Stunden = 52.6 Minuten pro Jahr
```

*Kontrolle:* Du erklärst, warum jede weitere „Neun“ den Betrieb verteuert (Redundanz, automatische Umschaltung, mehr Personal).

## Hinweise

- Die Logzeilen und Messwerte sind erfunden.
- Die lineare Prognose nimmt gleichbleibendes Wachstum an; sie ist eine Orientierung.
- Ein Jahr wird mit 8 760 Stunden gerechnet.

## Kontrollfragen

1. Was ist der Unterschied zwischen Incident und Problem?
2. Warum nimmt Alarmmüdigkeit zu, wenn viele Alarme folgenlos sind?
3. Wie lange dauert der erlaubte Ausfall bei 99,99 Prozent?
4. Was gehört in ein Ticket, das ohne Befund geschlossen wird?

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** `{'db': 2, 'web': 1}`.

**Aufgabe 2:** Die neue Änderung (niedrig, voll abgesichert, 250 Betroffene) erhält 3 Punkte und ist damit eine normale Änderung; ohne die Reichweite wäre sie eine Standardänderung geblieben.

**Aufgabe 3:** Wachstum rund 13,3 GB pro Woche; 540 GB werden in Woche 19,1 erreicht, also 13,1 Wochen nach Woche 6.

**Aufgabe 4:** 99,9 %: 8,76 Stunden; 99,99 %: 0,876 Stunden (52,6 Minuten).

**Kontrollfragen:** (1) Ein Incident ist eine ungeplante Unterbrechung, ein Problem die Ursache wiederkehrender Incidents. (2) Die wichtigen Meldungen gehen unter. (3) Etwa 52,6 Minuten pro Jahr. (4) Das Prüfergebnis, die Beobachtung und die Bitte um Rückmeldung bei Wiederholung („No Fault Found“).

</details>

## Erweiterungen

- Zähle zusätzlich die Zeitspanne der Fehler je Quelle.
- Gib in Aufgabe 3 die Prognose für 95 Prozent aus.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 09.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
