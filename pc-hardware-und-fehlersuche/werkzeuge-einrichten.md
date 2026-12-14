# Labor und Werkzeuge einrichten

*Erstellt am 14.12.2026, nicht ausgeführt.*

## Was du brauchst

| Was | Wofür | Hinweis |
|---|---|---|
| Hyper-V-Host (Windows 10/11 Pro oder Enterprise) | Module 02 bis 07 | Hyper-V-Funktion muss eingeschaltet sein |
| VM `WIN11-TEST` | Module 02 bis 07 | Generation 2, 4 vCPUs, 4 GB, 64 GB, vTPM, Secure Boot; Windows 11 Enterprise Evaluation; lokales Konto `labadmin` |
| VM `LINUX-LIVE` | Modul 06 | wird in Modul 06 angelegt; Ubuntu-24.04-Desktop-ISO vom Kursleiter |
| Python 3 | Skripte `bandbreiten.py`, `ram-bandbreite.py`, `mbr-gpt-grenzen.py`, `backup-mengen.py` | auf dem Host oder im Gast; nur Standardbibliothek |
| Altgerät oder Bildmaterial | Module 01 und 02 | stromlos, ohne Netzkabel |
| ESD-Armband, Schraubendreher | Modul 01 | nur am stromlosen Gerät |

## Vorbereiten

1. Hyper-V-Manager öffnen und prüfen, dass `WIN11-TEST` startet. Ist die Funktion nicht eingeschaltet, schaltest du sie in den Windows-Funktionen ein (Menüwege der deutschen Oberfläche nicht bestätigt).
2. Prüfpunkte anlegen: `M2-Start` vor Modul 02, `M7-Start` vor Modul 07. Rechtsklick auf die VM → *Prüfpunkt* (Menüname nicht bestätigt).
3. PowerShell als Administrator auf dem Host öffnen; Ausführungsrichtlinie nur für die Sitzung lockern, wenn ein Skript blockiert wird:
   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
   ```
4. Python prüfen: `python3 --version` (unter Windows oft `python --version`).

## Testdaten

Alle Daten sind erfunden: die Textdateien `a.txt` bis `d.txt` in Modul 07, die Fälle in Modul 08. Kennwörter vergibt der Kursleiter; sie stehen nicht in den Dateien.

## Aufräumen

- Modul 02: Prüfpunkt `M2-Start` wiederherstellen.
- Module 04 und 07: Das Laufwerk `Z:` bleibt bis Modul 07 bestehen und wird dort entfernt (Volume löschen, Platte aus der VM entfernen, `DatenTest.vhdx` löschen).
- Modul 06: `LINUX-LIVE` löschen, wenn du sie nicht mehr brauchst.
