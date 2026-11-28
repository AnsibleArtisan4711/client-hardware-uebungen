# 02 Bootprozess

Übung **02.1** (Priorität 1). Geschätzte Zeit: 5 bis 6 Stunden (Schätzung; Lehrplan: 8 UE zu 45 Minuten = 6 Stunden).

> Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut.

| Datei | Zweck |
|---|---|
| `02.1-boot-und-startumgebung.md` | Die Übung mit Aufgaben, Kontrollfragen und Musterlösung |
| `boot.sh` | Modul 2: Hardwarebezug und Bootprozess. Eigener Bootsektor unter BIOS (SeaBIOS), UEFI-Start mit GPT, ESP und GRUB (OVMF), Secure-Boot-Ablehnung, Kernel-Start mit BusyBox-Init, Boot-Modi und Startfehler. Alles in QEMU mit Software-Emulation (ohne KVM). |
| `beispiele/boot.ausgabe.txt` | Echte Ausgabe des Laufs von `boot` |
