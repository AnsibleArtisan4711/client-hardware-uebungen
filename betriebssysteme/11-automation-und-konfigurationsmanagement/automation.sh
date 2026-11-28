#!/usr/bin/env bash
# Modul 11: Automation, Scripting und Konfigurationsmanagement. Robustes Bash (set -euo pipefail, trap), Idempotenz, Zeitplan (cron, systemd-Kalender), Ansible lokal (Check-Modus, Idempotenz, Diff), Git als Aenderungsverlauf mit Rollback, Geheimnis-Suche. PowerShell und DSC als Text.
. "$(dirname "$0")/../lab.sh"
lab_up
step "1. Robustes Skript: ohne und mit Schutzschaltern"
cat > fragil.sh <<'S'
#!/bin/bash
cd /gibt/es/nicht
echo "loesche Arbeitsdaten in $(pwd)"
S
cat > robust.sh <<'S'
#!/bin/bash
set -euo pipefail
cleanup() { echo "aufgeraeumt (trap EXIT, Status $?)"; }
trap cleanup EXIT
cd /gibt/es/nicht
echo "loesche Arbeitsdaten in $(pwd)"
S
chmod +x fragil.sh robust.sh
run "./fragil.sh; echo exit=\$?"
run "./robust.sh; echo exit=\$?"
run "bash -c 'false | true; echo ohne pipefail: \$?'; bash -c 'set -o pipefail; false | true; echo mit pipefail: \$?'"
run "bash -c 'set -u; echo \$UNGESETZT' 2>&1; true"
run "bash -n fragil.sh && echo 'Syntaxpruefung bash -n: ok'"
run "shellcheck fragil.sh | head -8; shellcheck --version | sed -n 2p"
step "2. Idempotenz: zweimal ausfuehren, gleiches Ergebnis"
cat > nicht_idempotent.sh <<'S'
#!/bin/bash
echo "PermitRootLogin no" >> $1
S
cat > idempotent.sh <<'S'
#!/bin/bash
# setzt eine Zeile genau einmal
f=$1; z="PermitRootLogin no"
grep -qxF "$z" "$f" || echo "$z" >> "$f"
S
chmod +x *.sh; : > a.conf; : > b.conf
for i in 1 2 3; do ./nicht_idempotent.sh a.conf; ./idempotent.sh b.conf; done
run "wc -l < a.conf | sed 's/^/ohne Idempotenz nach 3 Laeufen: Zeilen = /'; wc -l < b.conf | sed 's/^/mit Idempotenz nach 3 Laeufen: Zeilen = /'"
step "3. Zeitplan: cron und systemd-Kalenderausdruecke"
run "systemd-analyze calendar 'Mon..Fri *-*-* 02:30:00' 2>&1 | grep -E 'Normalized|Next elapse' | sed 's/^ *//'"
run "systemd-analyze calendar 'weekly' 2>&1 | grep -E 'Normalized' | sed 's/^ *//'"
run "systemd-analyze calendar '*-*-31 10:00' --iterations=3 2>&1 | grep -E 'Next|Iter' | sed 's/^ *//'"
echo '30 2 * * 1-5 /usr/local/bin/backup.sh >> /var/log/backup.log 2>&1' > cron.txt
run "cat cron.txt"
echo "cron-Felder: Minute Stunde Tag-im-Monat Monat Wochentag; hier werktags 02:30. Fallen: cron hat eine minimale Umgebung (PATH), meldet Fehler nur per Mail oder Log, kennt keine Abhaengigkeit zwischen Jobs."
cat > lock.sh <<'S'
#!/bin/bash
# verhindert parallelen Lauf desselben Jobs
exec 9>"$1"; flock -n 9 || { echo "Job laeuft bereits, Abbruch"; exit 1; }
echo "Job startet (PID $$)"; sleep 2; echo "Job fertig"
S
chmod +x lock.sh
(./lock.sh lock.file &) ; sleep 0.5
run "./lock.sh lock.file; echo exit=\$?"
wait; sleep 2
step "4. Konfigurationsmanagement mit Ansible (lokal, Check-Modus)"
export W ANSIBLE_CONFIG=$W/ansible.cfg ANSIBLE_NOCOLOR=1
printf '[lab]\nlocalhost ansible_connection=local\n' > inventar.ini
cat > ansible.cfg <<C
[defaults]
inventory = $W/inventar.ini
interpreter_python = auto_silent
retry_files_enabled = False
C
cat > playbook.yml <<'Y'
- hosts: lab
  gather_facts: false
  tasks:
    - name: Verzeichnis anlegen
      ansible.builtin.file:
        path: "{{ lookup('env','W') }}/zielsystem"
        state: directory
        mode: "0750"
    - name: SSH-Haertung als Zeile setzen
      ansible.builtin.lineinfile:
        path: "{{ lookup('env','W') }}/zielsystem/sshd_config"
        line: "PermitRootLogin no"
        regexp: '^#?PermitRootLogin'
        create: true
        mode: "0640"
Y
run "ansible-playbook playbook.yml --syntax-check 2>&1 | tail -1"
run "ansible-playbook playbook.yml --check --diff 2>&1 | grep -E 'TASK|changed|ok=|^\\+|^-' | sed 's#$W#WORK#g'"
run "ansible-playbook playbook.yml 2>&1 | grep -E 'PLAY RECAP|localhost'"
run "ansible-playbook playbook.yml 2>&1 | grep -E 'PLAY RECAP|localhost'"
echo "Zweiter Lauf: changed=0, das System ist schon im Sollzustand (Idempotenz). Der Check-Modus zeigt vorab, was sich aendern wuerde."
echo "#PermitRootLogin yes" > zielsystem/sshd_config
echo "--- Drift: jemand hat die Datei von Hand zurueckgesetzt"
run "ansible-playbook playbook.yml --check 2>&1 | grep -E 'localhost'"
run "ansible-playbook playbook.yml 2>&1 | grep -E 'localhost'; cat zielsystem/sshd_config"
step "5. Git als Aenderungsverlauf und Rollback"
mkdir repo && cd repo && git init -q -b main . && git config user.name Lab && git config user.email lab@example.invalid
echo "PermitRootLogin no" > sshd_config; git add .; git commit -q -m "Basis: Root-Login aus"
echo "PasswordAuthentication yes" >> sshd_config; git commit -qam "Passwort-Anmeldung erlaubt (Fehler)"
run "git log --oneline"
run "git diff HEAD~1 HEAD --stat | tail -1"
run "git revert --no-edit HEAD >/dev/null && git log --oneline && cat sshd_config"
echo "Revert erzeugt eine neue Aenderung statt den Verlauf umzuschreiben; Konfiguration im Repository bedeutet: wer, wann, warum ist nachvollziehbar, und jede Aenderung ist umkehrbar."
cd ..
step "6. Geheimnisse im Skript finden (einfache Suche)"
cat > deploy.sh <<'S'
#!/bin/bash
API_KEY="abcd1234abcd1234abcd1234abcd1234"
curl -H "Authorization: Bearer $API_KEY" https://example.invalid/api
DB_PASSWORD='Sommer2026!'
S
run "grep -nEi '(password|passwd|secret|token|api_?key)[A-Za-z_]*=[\"'\\'']?[^\"'\\''[:space:]\\$]{6,}' deploy.sh | sed -E 's/=([\"'\\''])?.{4}.*/=\\1****/'"
echo "Gefundene Stellen werden ersetzt durch Umgebungsvariablen oder einen Secret-Speicher; bereits eingecheckte Werte gelten als kompromittiert und werden rotiert, ein spaeteres Loeschen im Verlauf genuegt nicht."
step "7. PowerShell und DSC (nicht ausgefuehrt)"
cat <<'T'
PowerShell-Gegenstuecke (Fachwissen, in diesem Lauf nicht ausgefuehrt; PowerShell ist im Container nicht installiert):
  Set-StrictMode -Version Latest ; $ErrorActionPreference = 'Stop'   # entspricht set -eu
  try { ... } catch { ... } finally { ... }                           # entspricht trap
  Register-ScheduledTask / Get-ScheduledTask                          # entspricht cron/systemd-Timer
  Desired State Configuration (DSC), Intune oder Gruppenrichtlinien beschreiben den Sollzustand deklarativ; Ansible kann Windows-Hosts per WinRM verwalten.
T
