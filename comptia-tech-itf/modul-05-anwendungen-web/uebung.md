# Übung Modul 05: Anwendungen, Web, Konten und Produktivität

| | |
|---|---|
| **Geschätzte Zeit** | 2 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Cookie-Attribute lesen und bewerten.
- Eine Namenskonvention automatisch prüfen und alle Verstöße melden.
- Kosten zweier Vertragsformen vergleichen.
- Entscheidungen mit Zahlen begründen.

## Voraussetzungen

Python ab 3.10; Skript Modul 05 gelesen (besonders 5.5).

## Hintergrund

Anwendungen laufen als Desktop-, Web- oder mobile App. Im Web speichern **Cookies** Sitzungen; ihre Attribute entscheiden über die Sicherheit. Gemeinsame Arbeit gelingt mit **Namenskonventionen** und einer klaren Ablage.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **Cookie** | kleine Textmarke, die der Browser an den Server zurückschickt |
| **`HttpOnly`** | Cookie ist für JavaScript nicht lesbar |
| **`Secure`** | Cookie wird nur über HTTPS gesendet |
| **`SameSite`** | schränkt den Versand bei fremden Seiten ein |

## Material

Terminal und Texteditor; Python 3.

## Aufgabe

### Aufgabe 1: Cookies

Prüfe zwei Cookie-Zeilen.

### Aufgabe 2: Namen

Sammle alle Verstöße gegen die Konvention.

### Aufgabe 3: Abo

Vergleiche monatliche und jährliche Zahlung.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen wie beschrieben.*

### Vorbereitung

```bash
mkdir -p ~/uebung05 && cd ~/uebung05
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung05`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: Cookie-Attribute prüfen

`http.cookies.SimpleCookie` zerlegt eine `Set-Cookie`-Zeile. Das Programm meldet, ob `Secure`, `HttpOnly` und `SameSite` gesetzt sind.

Speichere als `a1.py`:

```python
from http.cookies import SimpleCookie


def pruefe(zeile):
    c = SimpleCookie()
    c.load(zeile)
    for name, m in c.items():
        print(name, "Secure:", bool(m["secure"]), "HttpOnly:", bool(m["httponly"]),
              "SameSite:", m["samesite"] or "-")


pruefe("sid=xyz; Path=/; Secure; HttpOnly; SameSite=Strict")
pruefe("theme=dark; Path=/")
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
sid Secure: True HttpOnly: True SameSite: Strict
theme Secure: False HttpOnly: False SameSite: -
```

*Kontrolle:* Du erklärst, wofür `Secure`, `HttpOnly` und `SameSite` gut sind und warum das Cookie `theme` unkritisch, ein Sitzungscookie ohne diese Attribute aber falsch gesetzt wäre.

### Aufgabe 2: Namenskonvention mit allen Verstößen

Die Namensprüfung aus Abschnitt 5.5 meldet nur einen Fehler. Die neue Funktion `verstoesse` sammelt **alle** Verstöße in einer Liste und verbietet zusätzlich das Wort „final“ im Thema.

Speichere als `a2.py`:

```python
import re

MUSTER = re.compile(r"^(\d{4})-(\d{2})-(\d{2})_([A-Za-z0-9]+)_([A-Za-z0-9-]+)_v(\d{2})\.(docx|xlsx|pptx|pdf)$")

def pruefe(name):
    m = MUSTER.match(name)
    if not m:
        return "entspricht nicht JJJJ-MM-TT_Projekt_Thema_vNN.endung"
    monat, tag = int(m.group(2)), int(m.group(3))
    if not (1 <= monat <= 12 and 1 <= tag <= 31):
        return "ungueltiges Datum"
    return "ok"



def verstoesse(name):
    liste = []
    m = MUSTER.match(name)
    if not m:
        liste.append("Form entspricht nicht der Konvention")
    else:
        if not (1 <= int(m.group(2)) <= 12 and 1 <= int(m.group(3)) <= 31):
            liste.append("ungueltiges Datum")
        if "final" in m.group(5).lower():
            liste.append("Thema enthaelt 'final'")
    return liste


for n in ["2026-10-26_Alpha_Plan-final_v02.docx", "plan.docx",
          "2026-10-26_Alpha_Plan_v01.pdf", "2026-13-01_Alpha_Final-Plan_v01.xlsx"]:
    print(f"{n:42}", verstoesse(n) or "ok")
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
2026-10-26_Alpha_Plan-final_v02.docx       ["Thema enthaelt 'final'"]
plan.docx                                  ['Form entspricht nicht der Konvention']
2026-10-26_Alpha_Plan_v01.pdf              ok
2026-13-01_Alpha_Final-Plan_v01.xlsx       ['ungueltiges Datum', "Thema enthaelt 'final'"]
```

*Kontrolle:* Du erklärst, warum Namenskonventionen die Zusammenarbeit erleichtern (Sortierung nach Datum, Versionen erkennbar).

### Aufgabe 3: Abo-Kosten vergleichen

`abo_kosten` wählt zwischen monatlicher und jährlicher Zahlung; angefangene Jahre werden voll bezahlt. Getestet wird für 10 Nutzer, 12,50 Euro pro Monat und 125 Euro pro Jahr.

Speichere als `a3.py`:

```python
import math


def abo_kosten(nutzer, monat, jahr, monate_nutzung):
    monatlich = nutzer * monat * monate_nutzung
    jaehrlich = nutzer * jahr * math.ceil(monate_nutzung / 12)
    return ("monatlich", monatlich) if monatlich <= jaehrlich else ("jaehrlich", jaehrlich)


for monate in (6, 12, 18):
    print(monate, abo_kosten(10, 12.5, 125.0, monate))
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
6 ('monatlich', 750.0)
12 ('jaehrlich', 1250.0)
18 ('monatlich', 2250.0)
```

*Kontrolle:* Du nennst den Umkehrpunkt und erklärst, warum ein Jahresvertrag nur bei voller Nutzung günstiger ist.

## Hinweise

- Die Cookie-Zeilen sind erfundene Beispiele.
- `SameSite` kann `Strict`, `Lax` oder `None` sein; im Beispiel steht `Strict`.
- Die Preise der Aufgabe 3 sind erfunden.

## Kontrollfragen

1. Wofür dient `HttpOnly`?
2. Was ist ein Verstoß gegen die Namenskonvention?
3. Wann ist ein Jahresvertrag günstiger?
4. Warum prüft SPF allein nicht, ob eine Mail echt ist? (siehe Skript)

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** Das erste Cookie `sid`: `Secure: True`, `HttpOnly: True`, `SameSite: Strict`; das zweite `theme`: `False`, `False`, `-`.

**Aufgabe 2:** Der erste Name verletzt nur die Regel „final“, `plan.docx` die Form, der dritte ist in Ordnung, der vierte hat ein ungültiges Datum **und** „final“ im Thema.

**Aufgabe 3:** 6 Monate: monatlich 750,0; 12 Monate: jährlich 1250,0; 18 Monate: monatlich 2250,0.

**Kontrollfragen:** (1) Das Cookie ist für JavaScript nicht lesbar und schützt die Sitzung vor Diebstahl durch Schadcode. (2) Eine Abweichung von der festgelegten Form, zum Beispiel ein ungültiges Datum. (3) Bei voller Nutzung des Jahres; bei 12 Monaten kostet das Jahr 1 250, monatlich 1 500. (4) SPF prüft nur den Sendeweg, nicht den sichtbaren Absender.

</details>

## Erweiterungen

- Lies die Namen aus einem Ordner (`Path.iterdir()`) und gib die Verstöße aus.
- Berechne den Umkehrpunkt (Monate) für andere Preise.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 05.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
