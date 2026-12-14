# Labor und Werkzeuge einrichten

*Erstellt am 14.12.2026. Das Hyper-V-Labor wurde nicht aufgebaut; die Skripte laufen unter Linux, Windows-Befehle stehen nur als Text.*

## Rechner

| Name | Rolle |
|---|---|
| Windows-11-Client-VM | Windows-Gegenstücke der Aufgaben (Befehle nicht ausgeführt) |
| Windows-Server-VM | Windows-Gegenstücke für Dienste und Rechte (nicht ausgeführt) |
| Linux-VM (Ubuntu 24.04) | alle Skripte der Module 01 bis 12, als root |

Switch: privat, ohne Heimnetz. Vor jeder Übung einen Prüfpunkt (Snapshot) anlegen. Alle Namen sind erfunden.

## Vorbereiten

1. Linux-VM mit Ubuntu 24.04 anlegen und Prüfpunkt erstellen. Kursordner bereitstellen (zum Beispiel `git clone`); die Skripte binden `../lab.sh` ein.
2. Pakete installieren (Namen für Ubuntu 24.04, nicht alle im Container geprüft): `sudo apt install gcc strace util-linux python3 gdisk fdisk e2fsprogs xfsprogs btrfs-progs ntfs-3g qemu-system-x86 ovmf grub-efi-amd64-bin busybox-static mtools nasm cloud-init dnsmasq-base dnsmasq dnsutils iproute2 isc-dhcp-client nftables tshark curl openssl openssh-server apt-utils gnupg rsyslog logrotate acl sudo whois libpam-pwquality aide cryptsetup shellcheck git rsync sqlite3 gawk sysstat ansible-core`. Beim Einrichten von `tshark` und `aide` erscheinen Rückfragen; mit den Vorgaben bestätigen.
3. `python3 --version` prüfen.
4. Module mit QEMU (02) brauchen mehrere Minuten, weil ohne KVM emuliert wird; Module 05 (cgroup v1) und 08 (Namensräume) brauchen ein System, das diese Funktionen erlaubt.

## Testdaten

Die Skripte arbeiten unter `/tmp/os01`, hängen Loop-Geräte, Swap, Namensräume und Dienste am Ende wieder ab und löschen den Ordner (`lab_down`). Alle Daten sind erfunden. Nie auf einem Produktivsystem ausführen.

## Aufräumen

Nach jedem Skript: `ls /tmp/os01` (soll fehlen), `losetup -a`, `findmnt | grep os01`, `ip netns list`, `pgrep -a sleep`. Wurde ein Skript abgebrochen: `sudo bash -c '. ./lab.sh; lab_down'` im Kursordner (aus der Hilfsdatei abgeleitet, nicht getestet).
