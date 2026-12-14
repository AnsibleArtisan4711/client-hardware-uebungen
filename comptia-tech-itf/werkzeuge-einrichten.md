# Labor und Werkzeuge einrichten

*Erstellt am 14.12.2026. Getestet mit Python 3.13.18 unter Ubuntu 24.04 im Container.*

## Übungssystem

- Linux (Ubuntu 24.04 LTS oder ähnlich), WSL oder macOS; unter Windows ist das Vorgehen nicht getestet. **Python ab 3.10** (`statistics.linear_regression` in Modul 09 braucht 3.10, `graphlib` in Modul 12 mindestens 3.9).
- Ein normaler Benutzer, ein Texteditor und ein Terminal.

## Pakete

Alle Übungen kommen mit der **Standardbibliothek** aus (`sqlite3`, `ipaddress`, `socket`, `http.server`, `statistics`, `graphlib` und andere). Es sind keine zusätzlichen Pakete nötig.

Installation unter Debian und Ubuntu zum Beispiel mit `sudo apt install python3`.

## Vorgehen

1. Jede Übung beginnt mit einer **Vorbereitung**: Sie legt `~/uebungNN` an und arbeitet nur dort.
2. Die Aufgaben eines Moduls liegen im selben Ordner. Die Übungen nutzen teils Programme aus dem Skript; deren Code steht dann in der Übung.
3. Modul 01 (Port 8081) und Modul 04 (Port 8080) öffnen kurzzeitig einen Port auf `127.0.0.1`. Ist er belegt, wähle einen anderen.

## Testdaten

Namen, Adressen (`example.at`, `192.168.x.x`, `10.x.x.x`, `203.0.113.x`), Gehälter, Messwerte und Passwörter sind erfunden.

## Aufräumen

`rm -r ~/uebungNN` für jedes Modul, das du ausprobiert hast.
