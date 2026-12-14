# Übung Modul 02: Hardware, Komponenten und Peripherie

| | |
|---|---|
| **Geschätzte Zeit** | 2 bis 3 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Hersteller- und Betriebssystemangaben bei Speichergrößen unterscheiden (GB und GiB).
- Datenraten von Schnittstellen vergleichen.
- Eine Fehlersuche nach einem Prüfplan ordnen.
- Akku-Kapazität in Wh berechnen.

## Voraussetzungen

Python ab 3.10; Skript Modul 02 gelesen (besonders 2.6 und 2.8).

## Hintergrund

Hardware wird nach **Komponenten** (Mainboard, CPU, RAM, Speicher) und **Schnittstellen** beschrieben. Zahlen auf Verpackungen und im Betriebssystem folgen unterschiedlichen Konventionen (GB und GiB). Fehlersuche ordnet Schritte nach Aufwand und Risiko; bei Datenträgern steht der Schutz der Daten vor der Reparatur.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **GB und GiB** | 10^9 und 2^30 Byte |
| **Wh** | Wattstunde, Energie eines Akkus |
| **Nutzdatenrate** | Anteil der Rate, der Nutzdaten trägt (hier etwa 80 Prozent) |
| **Prüfplan** | geordnete Schritte vom einfachsten zum aufwendigsten |

## Material

Terminal und Texteditor; Python 3.

## Aufgabe

### Aufgabe 1: GB und GiB

Rechne Größen und Akku-Laufzeiten.

### Aufgabe 2: Schnittstellen

Ergänze zwei Schnittstellen und prüfe einen Videostrom.

### Aufgabe 3: Troubleshooting

Ergänze ein Symptom mit Prüfschritten.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen wie beschrieben.*

### Vorbereitung

```bash
mkdir -p ~/uebung02 && cd ~/uebung02
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung02`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: GB und GiB

Eine Festplatte mit 1 000 GB (1 GB = 10^9 Byte) zeigt das Betriebssystem in GiB (1 GiB = 1 024^3 Byte). Dazu die Akku-Rechnung: 48 Wh bei 12 W und eine Powerbank mit 20 000 mAh bei 3,7 V.

Speichere als `a1.py`:

```python
gb = 1000
byte = gb * 10**9
gib = byte / 1024**3
print(f"{gb} GB entsprechen {gib:.1f} GiB")

print("Laufzeit:", 48 / 12, "Stunden")
wh = 20 * 3.7
print(f"Powerbank: {wh:.0f} Wh,", "unter 100 Wh" if wh < 100 else "ab 100 Wh")
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
1000 GB entsprechen 931.3 GiB
Laufzeit: 4.0 Stunden
Powerbank: 74 Wh, unter 100 Wh
```

*Kontrolle:* Du erklärst die Differenz (1 GiB hat 1 073 741 824 Byte) und nennst die Wh-Grenze, die du im Skript für Powerbanks im Handgepäck gelesen hast.

### Aufgabe 2: Schnittstellen und 4K-Videostrom

Das Programm aus Abschnitt 2.6 des Skripts wird um HDMI 2.0 und DisplayPort 1.4 ergänzt. Danach wird geprüft, ob die Schnittstelle einen Strom von etwa 12 Gbit/s trägt (nutzbar etwa 80 Prozent).

Speichere als `a2.py`:

```python
SCHNITTSTELLEN = {
    "USB 2.0":          0.48,
    "USB 3.2 Gen 1":    5,
    "USB 3.2 Gen 2":    10,
    "USB 3.2 Gen 2x2":  20,
    "USB4 (40)":        40,
    "Gigabit-Ethernet": 1,
}
datei_gb = 20
wirkungsgrad = 0.7

print(f"Uebertragung von {datei_gb} GB (Wirkungsgrad {wirkungsgrad:.0%})")
for name, gbit in SCHNITTSTELLEN.items():
    sekunden = datei_gb * 8 / (gbit * wirkungsgrad)
    print(f"{name:17} {gbit:6.2f} Gbit/s -> {sekunden/60:6.1f} min ({sekunden:7.0f} s)")

SCHNITTSTELLEN["HDMI 2.0"] = 18
SCHNITTSTELLEN["DisplayPort 1.4"] = 32.4
STROM_GBIT = 12
print()
for name in ("HDMI 2.0", "DisplayPort 1.4"):
    nutzbar = SCHNITTSTELLEN[name] * 0.8
    print(f"{name:16} nutzbar {nutzbar:5.1f} Gbit/s:", "reicht" if nutzbar >= STROM_GBIT else "reicht nicht")
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Uebertragung von 20 GB (Wirkungsgrad 70%)
USB 2.0             0.48 Gbit/s ->    7.9 min (    476 s)
USB 3.2 Gen 1       5.00 Gbit/s ->    0.8 min (     46 s)
USB 3.2 Gen 2      10.00 Gbit/s ->    0.4 min (     23 s)
USB 3.2 Gen 2x2    20.00 Gbit/s ->    0.2 min (     11 s)
USB4 (40)          40.00 Gbit/s ->    0.1 min (      6 s)
Gigabit-Ethernet    1.00 Gbit/s ->    3.8 min (    229 s)

HDMI 2.0         nutzbar  14.4 Gbit/s: reicht
DisplayPort 1.4  nutzbar  25.9 Gbit/s: reicht
```

*Kontrolle:* Du nennst Faktoren, die in der Praxis zusätzlich zählen (Auflösung, Bildwiederholrate, Farbtiefe).

### Aufgabe 3: Troubleshooting um ein Symptom erweitern

Das Programm aus Abschnitt 2.8 bekommt das Symptom „Festplatte klickt, Rechner startet nicht“. Die Schritte sind so geordnet, dass **zuerst die Daten geschützt** werden.

Speichere als `a3.py`:

```python
SYMPTOME = {
    "Festplatte klickt, Rechner startet nicht": [
        "Rechner ausschalten, um weitere Schaeden zu vermeiden",
        "Daten sichern, falls moeglich (Festplatte ausbauen, an anderes System anschliessen)",
        "Kabel und Stromanschluss der Festplatte pruefen",
        "Festplatte in einem anderen Rechner testen",
        "Bei Defekt Festplatte ersetzen und aus dem Backup wiederherstellen"],
    "kein Bild, keine Luefter": [
        "Netzkabel und Steckdosenleiste pruefen",
        "Netzteilschalter auf I (Ein)",
        "Frontpanel-Kabel am Mainboard pruefen"],
    "Luefter drehen, kein Bild": [
        "Monitorkabel und Eingang pruefen",
        "RAM neu stecken",
        "Grafikkarte neu stecken"],
    "Neustarts unter Last": [
        "CPU-Temperatur pruefen",
        "Staub aus Luefter und Kuehlkoerper entfernen",
        "Netzteil-Leistung pruefen"],
}

def pruefplan(symptom):
    schritte = SYMPTOME.get(symptom)
    if schritte is None:
        return ["Symptom genauer beschreiben (Wann? Seit wann? Was wurde geaendert?)"]
    return schritte

for s in ["Festplatte klickt, Rechner startet nicht", "Blauer Bildschirm"]:
    print(f"Symptom: {s}")
    for nr, schritt in enumerate(pruefplan(s), start=1):
        print(f"  {nr}. {schritt}")
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Symptom: Festplatte klickt, Rechner startet nicht
  1. Rechner ausschalten, um weitere Schaeden zu vermeiden
  2. Daten sichern, falls moeglich (Festplatte ausbauen, an anderes System anschliessen)
  3. Kabel und Stromanschluss der Festplatte pruefen
  4. Festplatte in einem anderen Rechner testen
  5. Bei Defekt Festplatte ersetzen und aus dem Backup wiederherstellen
Symptom: Blauer Bildschirm
  1. Symptom genauer beschreiben (Wann? Seit wann? Was wurde geaendert?)
```

*Kontrolle:* Du begründest, warum die Datensicherung vor der Reparatur steht.

## Hinweise

- Die Wh-Grenzen für Powerbanks hängen von Land und Fluggesellschaft ab; prüfe sie vor einer Reise.
- Die Datenraten sind Rechenwerte mit einem pauschalen Wirkungsgrad.
- Prüfschritte am Laufwerk sind eine Orientierung, kein Ersatz für die Anleitung des Herstellers.

## Kontrollfragen

1. Warum zeigt das Betriebssystem 931,3 GiB bei einer 1-TB-Platte?
2. Wie lange läuft ein 48-Wh-Akku bei 12 W?
3. Warum steht „Daten sichern“ vor „Kabel prüfen“?
4. Welche Angabe fehlt, um einen Videostrom sicher zu beurteilen?

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** `1000 GB entsprechen 931.3 GiB`, Laufzeit 4,0 Stunden, Powerbank 74 Wh.

**Aufgabe 2:** HDMI 2.0 nutzbar 14,4 Gbit/s (reicht), DisplayPort 1.4 nutzbar 25,9 Gbit/s (reicht).

**Aufgabe 3:** Fünf nummerierte Schritte für das neue Symptom, für „Blauer Bildschirm“ die Aufforderung, das Symptom genauer zu beschreiben.

**Kontrollfragen:** (1) Weil ein GiB größer ist als ein GB. (2) 4 Stunden. (3) Weitere Zugriffe können ein mechanisch beschädigtes Laufwerk weiter schädigen. (4) Auflösung, Bildwiederholrate und Farbtiefe.

</details>

## Erweiterungen

- Rechne die Übertragungszeit für 20 GB über die ergänzten Schnittstellen aus.
- Ergänze ein weiteres Symptom mit mindestens vier Prüfschritten.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 02.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
