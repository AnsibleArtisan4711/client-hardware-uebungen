# Übung Modul 08: Cloud, Virtualisierung und moderne Plattformen

| | |
|---|---|
| **Geschätzte Zeit** | 2 bis 3 Stunden (Schätzung) |
| **Umgebung** | siehe [werkzeuge-einrichten.md](../werkzeuge-einrichten.md) |

> [!WARNING]
> **Entwurf.** Nur in einer Übungsumgebung (VM oder Container) mit erfundenen Daten ausführen. Die Übungen laufen in einem Testordner unter `~/uebungNN` und ändern nur diesen. Sie dienen dem Verständnis des Lernstoffs und enthalten keine Prüfungsfragen.

## Lernziele

- Die Kapazität eines Virtualisierungsclusters nach Ausfall eines Hosts prüfen.
- Zugriffsrichtlinien mit ausdrücklichem Verbot nachvollziehen.
- Verfügbarkeiten berechnen.
- Redundanz und Abhängigkeit unterscheiden.

## Voraussetzungen

Python ab 3.10; Skript Modul 08 gelesen (besonders 8.5).

## Hintergrund

Virtualisierung teilt Hardware in Maschinen; Überbuchung ist bei der CPU üblich, beim RAM nicht. In der Cloud steuern **Richtlinien**, wer was darf: Ein ausdrückliches Verbot schlägt jede Erlaubnis. Verfügbarkeit wird aus Prozentwerten berechnet; Redundanz erhöht sie, wenn Ausfälle unabhängig sind.

## Grundbegriffe

| Begriff | Bedeutung |
|---|---|
| **Überbuchung** | mehr zugeteilte als vorhandene Ressourcen |
| **Richtlinie** | Regel für erlaubten oder verbotenen Zugriff |
| **Verfügbarkeit** | Anteil der Zeit, in der ein Dienst läuft |
| **Reihenschaltung** | alle Teile müssen laufen |

## Material

Terminal und Texteditor; Python 3.

## Aufgabe

### Aufgabe 1: Kapazität

Prüfe RAM und CPU nach einem Hostausfall.

### Aufgabe 2: Löschrecht

Ergänze eine Richtlinie mit Verbot.

### Aufgabe 3: Verfügbarkeit

Rechne Reihen- und Parallelschaltung.

## Schritt für Schritt

*Erstellt am 14.12.2026. Programme im Container (Ubuntu 24.04, Python 3.13.18) ausgeführt, Ausgaben mit den Erwartungen verglichen; Wortlaut, Zeiten und Pfade können auf deinem System abweichen. Alle Aufgaben liefen wie beschrieben.*

### Vorbereitung

```bash
mkdir -p ~/uebung08 && cd ~/uebung08
python3 --version
```

*Erwartet:* `Python 3.13.x` (getestet mit 3.13.18; ab Python 3.10 laufen die meisten Aufgaben). Alle Dateien dieser Übung liegen in `~/uebung08`; die Aufgaben bauen aufeinander auf.

### Aufgabe 1: Passen alle VMs nach dem Ausfall eines Hosts?

Drei Hosts mit je 24 Kernen und 128 GB RAM. Nach dem Ausfall eines Hosts bleiben zwei. RAM darf nicht überbucht werden, die CPU höchstens 4:1. Zwei Fälle: 60 vCPUs mit 210 GB und 60 vCPUs mit 300 GB.

Speichere als `a1.py`:

```python
def passt_nach_ausfall(hosts, vms, max_verhaeltnis=4):
    rest = hosts[:-1]
    cpu = sum(h[0] for h in rest)
    ram = sum(h[1] for h in rest)
    vcpu = sum(v[1] for v in vms)
    vram = sum(v[2] for v in vms)
    return vram <= ram, vcpu / cpu <= max_verhaeltnis


hosts = [(24, 128)] * 3
vms_a = [("a", 30, 100), ("b", 30, 110)]
vms_b = [("a", 30, 150), ("b", 30, 150)]
print("Fall A (RAM ok, CPU ok):", passt_nach_ausfall(hosts, vms_a))
print("Fall B (RAM ok, CPU ok):", passt_nach_ausfall(hosts, vms_b))
```

Starte:

```bash
python3 a1.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
Fall A (RAM ok, CPU ok): (True, True)
Fall B (RAM ok, CPU ok): (False, True)
```

*Kontrolle:* Du erklärst, warum der RAM der Engpass ist (er lässt sich nicht überbuchen).

### Aufgabe 2: Löschen nur für die Gruppe „admins“

Die Zugriffsprüfung aus Abschnitt 8.5 kennt nur Benutzernamen. Hier wird die Gruppe `admins` als Liste von Benutzern eingetragen; der Praktikant ist Mitglied, wird aber **ausdrücklich** verweigert. Ein ausdrückliches Verbot gewinnt.

Speichere als `a2.py`:

```python
def erlaubt(richtlinien, nutzer, aktion, ressource):
    ergebnis = "implizit verweigert"
    for r in richtlinien:
        if nutzer in r["fuer"] and aktion in r["aktionen"] and ressource.startswith(r["ressource"]):
            if r["wirkung"] == "verweigern":
                return "verweigert (explizit)"
            ergebnis = "erlaubt"
    return ergebnis

richtlinien = [
    {"fuer": ["anna", "bernd"], "aktionen": ["lesen"],
     "ressource": "speicher/projekt-a/", "wirkung": "erlauben"},
    {"fuer": ["anna"], "aktionen": ["lesen", "schreiben"],
     "ressource": "speicher/projekt-a/", "wirkung": "erlauben"},
    {"fuer": ["anna"], "aktionen": ["lesen"],
     "ressource": "speicher/projekt-a/vertraulich/", "wirkung": "verweigern"},
]
tests = [("anna", "schreiben", "speicher/projekt-a/plan.txt"),
         ("bernd", "schreiben", "speicher/projekt-a/plan.txt"),
         ("anna", "lesen", "speicher/projekt-a/vertraulich/gehalt.xlsx"),
         ("carla", "lesen", "speicher/projekt-a/plan.txt")]
for t in tests:
    print(t, "->", erlaubt(richtlinien, *t))

print()
GRUPPEN = {"admins": ["anna", "praktikant"]}
richtlinien = [
    {"fuer": GRUPPEN["admins"], "aktionen": ["loeschen"],
     "ressource": "speicher/", "wirkung": "erlauben"},
    {"fuer": ["praktikant"], "aktionen": ["loeschen"],
     "ressource": "speicher/", "wirkung": "verweigern"},
]
for t in [("anna", "loeschen", "speicher/a.txt"),
          ("praktikant", "loeschen", "speicher/a.txt"),
          ("bernd", "loeschen", "speicher/a.txt")]:
    print(t, "->", erlaubt(richtlinien, *t))
```

Starte:

```bash
python3 a2.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
('anna', 'schreiben', 'speicher/projekt-a/plan.txt') -> erlaubt
('bernd', 'schreiben', 'speicher/projekt-a/plan.txt') -> implizit verweigert
('anna', 'lesen', 'speicher/projekt-a/vertraulich/gehalt.xlsx') -> verweigert (explizit)
('carla', 'lesen', 'speicher/projekt-a/plan.txt') -> implizit verweigert

('anna', 'loeschen', 'speicher/a.txt') -> erlaubt
('praktikant', 'loeschen', 'speicher/a.txt') -> verweigert (explizit)
('bernd', 'loeschen', 'speicher/a.txt') -> implizit verweigert
```

*Kontrolle:* Du erklärst die drei Ergebnisse (erlaubt, ausdrücklich verweigert, implizit verweigert) und warum das Verbot die Erlaubnis schlägt.

### Aufgabe 3: Verfügbarkeit in Reihe und parallel

Zwei in Reihe geschaltete Dienste (99,95 % und 99,9 %) und zwei parallele Instanzen mit je 99,9 %. Gerechnet wird die Ausfallzeit pro Jahr in Minuten.

Speichere als `a3.py`:

```python
def minuten(v):
    return (1 - v) * 365 * 24 * 60


serie = 0.9995 * 0.999
parallel = 1 - (1 - 0.999) ** 2
print(f"in Reihe: {serie:.7f} -> {minuten(serie):.0f} min/Jahr")
print(f"parallel: {parallel:.6f} -> {minuten(parallel):.2f} min/Jahr")
```

Starte:

```bash
python3 a3.py
```

*Erwartet (Ausgabe aus dem Testlauf im Container):*

```text
in Reihe: 0.9985005 -> 788 min/Jahr
parallel: 0.999999 -> 0.53 min/Jahr
```

*Kontrolle:* Du nennst die Voraussetzung, unter der die Parallelschaltung so gut ist (unabhängige Ausfälle).

## Hinweise

- Die Werte sind erfundene Beispielzahlen und keine Auslegung einer realen Umgebung.
- In Aufgabe 2 wird die Gruppe als Liste von Benutzern aufgelöst; die Prüffunktion des Skripts kennt Gruppen nicht.
- Die Parallelrechnung gilt nur bei unabhängigen Ausfällen.

## Kontrollfragen

1. Warum lässt sich RAM nicht überbuchen?
2. Was heißt „implizit verweigert“?
3. Wie viele Minuten Ausfall sind 99,9 % im Jahr (ungefähr)?
4. Was unterscheidet Hybrid- von Multi-Cloud?

## Musterlösung

<details>
<summary>Musterlösung anzeigen</summary>

**Aufgabe 1:** Fall A `(True, True)`, Fall B `(False, True)` (300 GB sind mehr als die verbleibenden 256 GB).

**Aufgabe 2:** Nach den vier Zeilen der Skript-Prüfung: Anna erlaubt, der Praktikant verweigert (explizit), Bernd implizit verweigert.

**Aufgabe 3:** In Reihe rund 788 Minuten Ausfall pro Jahr, parallel rund 0,53 Minuten.

**Kontrollfragen:** (1) Weil ein Arbeitsspeicher, der einmal belegt ist, nicht gleichzeitig anderem dienen kann. (2) Es gibt keine passende Erlaubnis. (3) Etwa 526 Minuten (8,8 Stunden). (4) Multi-Cloud nutzt mehrere Anbieter, Hybrid verbindet verschiedene Betriebsarten.

</details>

## Erweiterungen

- Teste einen Host-Ausfall mit zwei Hosts statt einem.
- Ergänze `erlaubt` um echte Gruppen statt Benutzerlisten.

## Quellen

- Skript: [skript.md](skript.md), Kapitel zu Modul 08.
- Skript dieses Kurses (Abschnitte der jeweiligen Kapitel), Python-Dokumentation (docs.python.org); Python 3.13.18 im Test.
