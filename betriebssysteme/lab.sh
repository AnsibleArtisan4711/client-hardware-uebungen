#!/usr/bin/env bash
# Gemeinsame Hilfen der Übungsreihe Betriebssysteme. Nur im Testlabor als root ausführen (virtuelle Maschine, nicht auf einem Produktivsystem).
# Alle Dateien liegen unter /tmp/os01; Einhängepunkte, Loop-Geräte, Namensräume (Präfix os), Hintergrunddienste und Dateien werden am Ende wieder entfernt.
# Hinweis: Das sind Linux-Werkzeuge. Windows-Befehle (PowerShell, icacls, chkdsk usw.) stehen nur in den Aufgaben und sind nicht ausgeführt.
W=/tmp/os01
step() { echo; echo "## $*"; }
cmd() { echo "\$ $*"; "$@" 2>&1; return $?; }             # einzelner Befehl, Ausgabe samt Fehlermeldung
run() { echo "\$ $1"; bash -c "$1" 2>&1; return $?; }       # Zeile mit Pipe oder Umleitung als Text
lab_down() {
  for f in "$W"/*.pid; do [ -f "$f" ] && kill "$(cat "$f")" 2>/dev/null; done   # Hintergrunddienste mit PID-Datei beenden
  for m in $(awk -v w="$W/" 'index($2,w)==1{print $2}' /proc/mounts | sort -r); do umount "$m" 2>/dev/null; done
  for s in $(awk -v w="$W/" 'index($1,w)==1 {print $1}' /proc/swaps); do swapoff "$s" 2>/dev/null; done
  rmdir /sys/fs/cgroup/memory/os01 2>/dev/null
  for l in $(losetup -a 2>/dev/null | grep "$W/" | cut -d: -f1); do losetup -d "$l" 2>/dev/null; done
  for p in /proc/[0-9]*; do c=$(readlink "$p/cwd" 2>/dev/null); case $c in "$W"|"$W"/*|"$W (deleted)"|"$W"/*" (deleted)") [ "${p#/proc/}" != "$$" ] && kill "${p#/proc/}" 2>/dev/null;; esac; done   # Prozesse beenden, die im Arbeitsordner laufen
  for n in $(ip netns list 2>/dev/null | awk '{print $1}' | grep '^os'); do ip netns pids "$n" 2>/dev/null | xargs -r kill 2>/dev/null; ip netns del "$n" 2>/dev/null; done
  rm -rf "$W"
}
lab_up() { lab_down >/dev/null 2>&1; mkdir -p "$W"; chmod 777 "$W"; cd "$W" || exit 1; }
trap 'lab_down >/dev/null 2>&1' EXIT
