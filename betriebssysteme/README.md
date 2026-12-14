# Betriebssysteme (A01)

Übungsreihe zu Betriebssystemen (Windows und Linux): Architektur, Bootprozess, Installation und Dateisysteme, Prozesse, Speicher und I/O, Benutzer und Zugriffskontrolle, Dienste und Pakete, Netzwerk im Betriebssystem, Monitoring, Härtung, Automation sowie Backup, Migration und Lifecycle. 12 Module, 106 Unterrichtseinheiten zu 45 Minuten, davon 3 Module mit Priorität 2 (Vertiefung). Keine Prüfungsfragen. Die Aufgabentexte und Kontrollfragen stammen aus dem Lehrplan A01 (Reihe „Lehrplan-Prompts“, Datei `A01-betriebssysteme.md`) und sind unverändert; Hinweise, Musterlösungen und Ergänzungen sind Teil der Ausarbeitung und gekennzeichnet.

> **Prüfstand, ehrlich:** **Im Cloud-Container ausgeführt (Ubuntu 24.04.5), nicht unter Windows.** Es lief **kein Windows**; die Skripte zeigen die Konzepte an Linux-Werkzeugen und Python-Modellen. Die Ausgaben in den Ordnern `beispiele/` stammen von echten Läufen dieser Werkzeuge; Windows-Befehle sind Fachwissen und nicht bestätigt. Es wurde keine externe Quelle gelesen, nur der Excel-Lehrplan. Offene Punkte: [`befehle-nicht-bestaetigt.md`](befehle-nicht-bestaetigt.md); Anmerkungen zum Lehrplan: [`lehrplan-korrekturen.md`](lehrplan-korrekturen.md).

## Umgebung

Windows-11-Client-VM und Windows-Server-VM auf einem privaten Hyper-V-Switch ohne Heimnetz, Snapshots vor jeder Übung. Das Labor wurde **nicht** aufgebaut. Die Skripte arbeiten als root unter `/tmp/os01`.

## Module

| Nr. | Modul | Zeit | Prüfstand |
|---|---|---|---|
| 01 | [Einordnung und Architektur von Betriebssystemen](01-einordnung-und-architektur/) | 6 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 02 | [Hardwarebezug, Bootprozess und Startumgebung](02-boot-und-startumgebung/) | 6 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 03 | [Installation, Partitionierung und Dateisysteme](03-installation-und-dateisysteme/) | 7,5 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 04 | [Prozesse, Threads und CPU-Scheduling](04-prozesse-und-scheduling/) | 6 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 05 | [Speicherverwaltung und I/O](05-speicher-und-io/) | 6 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 06 | [Benutzer, Gruppen und Zugriffskontrolle](06-benutzer-und-zugriffskontrolle/) | 6 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 07 | [Dienste, Pakete und Software-Lifecycle](07-dienste-und-pakete/) (Priorität 2) | 6 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 08 | [Netzwerkgrundlagen im Betriebssystem](08-netzwerk-im-betriebssystem/) (Priorität 2) | 6 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 09 | [Monitoring, Logging und Troubleshooting](09-monitoring-und-troubleshooting/) | 7,5 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 10 | [Security, Hardening und Compliance](10-security-und-hardening/) | 7,5 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 11 | [Automation, Scripting und Konfigurationsmanagement](11-automation-und-konfigurationsmanagement/) (Priorität 2) | 7,5 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |
| 12 | [Backup, Migration, Recovery und Lifecycle](12-backup-migration-und-lifecycle/) | 7,5 h | Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut. |

Summe 79,5 Stunden.

## Weitere Dateien

- [werkzeuge-einrichten.md](werkzeuge-einrichten.md): Labor und Werkzeuge.
- [befehle-nicht-bestaetigt.md](befehle-nicht-bestaetigt.md) und [lehrplan-korrekturen.md](lehrplan-korrekturen.md).
- Seit dem 14.12.2026 hat jedes Modul „Hintergrund“ und „Schritt für Schritt“.

## Aufbau eines Moduls

Ordner `NN-kurzname/` mit `README.md`, der Übung `NN.1-….md` (Lernziele, Voraussetzungen, Grundbegriffe, Aufgaben, Hinweise, Kontrollfragen, einklappbare Musterlösung, Erweiterungen, Quellen), den Skripten und Beispieldaten des Moduls und einem Ordner `beispiele/` mit den echten Ausgaben der Läufe. Die Skripte der Module liegen im jeweiligen Modulordner und binden `../lab.sh` ein. Benötigt: Bash, GCC, strace, QEMU (qemu-system-x86), OVMF, GRUB (grub-efi-amd64-bin), BusyBox (busybox-static), mtools, gdisk, nasm, e2fsprogs, xfsprogs, btrfs-progs, ntfs-3g, cloud-init, dnsmasq, apt-utils, gnupg, openssh-server, iproute2, tshark/tcpdump, rsyslog, logrotate, AIDE, cryptsetup, ACL-Werkzeuge, ansible-core, shellcheck, git, rsync, sqlite3, Python 3 (siehe `befehle-nicht-bestaetigt.md`). Nur im Testlabor ausführen. Windows, PowerShell und Hyper-V sind Marken der Microsoft Corporation; dieses Dokument steht in keiner Verbindung zu Microsoft.

## Hinweise

- Alle Namen, Adressen und Kennwörter sind erfunden (Laborwerte).
- Die Skripte arbeiten unter `/tmp/os01` und räumen am Ende auf; nie auf einem Produktivsystem ausführen.
- Die Ausgaben stammen aus dem Cloud-Container; Adressen, Zähler und Zeiten weichen ab.

## Lizenz

- Skripte: MIT, siehe [`LICENSE`](LICENSE)
- Texte: CC BY 4.0, siehe [`LICENSE-DOCS.md`](LICENSE-DOCS.md)

*Lizenz: Text CC BY 4.0, Skripte MIT, siehe `LICENSE-DOCS.md` und `LICENSE` im Kursordner. Alle Personen, Firmen, Zahlen und Termine sind frei erfunden. Windows, PowerShell und Hyper-V sind Marken der Microsoft Corporation; Ubuntu ist eine Marke von Canonical Ltd.; Linux ist eine Marke von Linus Torvalds; dieses Dokument steht in keiner Verbindung zu diesen Herstellern und enthält keine Prüfungsfragen.*
