# Labor und Werkzeuge einrichten

*Erstellt am 14.12.2026, nicht ausgeführt.*

## Rechner und Netz

| Name | Rolle | Adresse |
|---|---|---|
| Host | Windows 11 Pro oder Enterprise mit Hyper-V, mindestens 16 GB RAM, 150 GB frei (Annahme des Lehrplans) | beliebig |
| `DC01` | Domain Controller (Windows Server, Evaluation), AD DS und DNS, Domäne `lab.example.internal` (NetBIOS `LAB`) | 10.50.0.10/24 |
| `CL01` | Windows 11 Enterprise (Evaluation), Generation 2, vTPM, Secure Boot | 10.50.0.21/24 |

Switch: privat, `vSwitch-Lab`, Netz `10.50.0.0/24`, ohne Gateway und ohne Internet. Alle Namen sind erfunden.

## Vorbereiten

1. Hyper-V auf dem Host aktivieren (Windows-Funktionen; Menüname der deutschen Oberfläche nicht bestätigt) und neu starten.
2. ISO-Dateien bereitlegen: Windows 11 Enterprise (Evaluation) und Windows Server (Evaluation) aus dem Microsoft Evaluation Center. Version und Laufzeit sind nicht geprüft; notiere, was du verwendest.
3. `DC01` bereitstellen und den Prüfpunkt `DC-Basis` anlegen: OU `Clients` und `Benutzer`, Benutzer `anna.muster` und `ben.beispiel`, Domänenadministrator `LAB\labadmin`. Aufbau und Betrieb von Active Directory gehören zu den Kursen der Gruppe Windows Server.
4. `CL01` entsteht in Modul 02. Das Windows ADK für Modul 03 braucht einmalig Internet am Host; das Labor bleibt ohne Internet.
5. Verwende Windows PowerShell 5.1 (`powershell.exe`) als Administrator, wo die Übung es verlangt (Modul 10).

## Testdaten

Konten (`lokal.eins`, `lokal.zwei`, `anna.muster`, `ben.beispiel`), Ordner (`C:\Daten\Projekt`) und Zahlen sind erfunden. Kennwörter vergibst du selbst, trägst sie nur am Prompt ein und legst sie in deiner Kennwortablage ab; sie stehen in keiner Übung. Die EICAR-Testdatei in Modul 08 beziehst du selbst vom Anbieter.

## Aufräumen

Prüfpunkte: `CL01-M2-Ende`, `CL01-M5-Join` (nur vorübergehend), `CL01-M5-Ende` und `DC-M5-Ende` (nur gemeinsam zurücksetzen), `CL01-M7-Ende` und `DC-M7-Ende`. Das LAPS-Schema-Update (Modul 06) lässt sich nur durch Zurücksetzen der Umgebung rückgängig machen. Ein Prüfpunkt ist keine Datensicherung.
