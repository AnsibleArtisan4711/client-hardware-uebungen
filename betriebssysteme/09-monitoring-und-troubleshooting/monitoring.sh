#!/usr/bin/env bash
# Modul 9: Monitoring, Logging und Troubleshooting. rsyslog im Arbeitsordner (Facility/Severity, Filter, Rotation), Messwerte aus /proc mit Basislinie und Schwellwerten, Log-Auswertung, Ursachensuche an einem absichtlich defekten Dienst, Ereignisprotokoll von Windows als Text.
. "$(dirname "$0")/../lab.sh"
lab_up
step "1. Logging mit rsyslog: Facility, Severity, Filter, eigene Zieldatei"
cat > rsyslog.conf <<R
module(load="imuxsock" SysSock.Use="off")
input(type="imuxsock" Socket="$W/log.sock")
global(workDirectory="$W")
template(name="Zeile" type="string" string="%timegenerated:1:19:date-rfc3339% %HOSTNAME% %syslogfacility-text%.%syslogseverity-text% %syslogtag%%msg%\n")
if \$syslogseverity <= 3 then { action(type="omfile" file="$W/fehler.log" template="Zeile") }
if \$programname == 'webapp' then { action(type="omfile" file="$W/webapp.log" template="Zeile") }
*.* action(type="omfile" file="$W/alles.log" template="Zeile")
R
run "rsyslogd -N1 -f rsyslog.conf 2>&1 | tail -1"
(rsyslogd -n -f rsyslog.conf -i $W/rsyslog.pid >$W/rsyslogd.out 2>&1 &); sleep 1
L() { logger -u $W/log.sock "$@"; }
L -p user.info -t webapp "Anfrage /index 200 12ms"
L -p user.warning -t webapp "Antwortzeit 950ms ueber Schwelle"
L -p user.err -t webapp "Datenbank nicht erreichbar"
L -p auth.notice -t sshd "Accepted publickey for anna from 10.20.1.5"
L -p auth.warning -t sshd "Failed password for invalid user admin from 203.0.113.9"
L -p daemon.crit -t backup "Zielvolume voll"
sleep 1
run "cat alles.log | cut -c1-110"
echo "--- nur Severity err und schlimmer (<= 3), in eigener Datei:"
run "cat fehler.log | cut -c1-110"
run "wc -l < webapp.log | sed 's/^/Zeilen in webapp.log: /'"
echo "Severity-Stufen: 0 emerg, 1 alert, 2 crit, 3 err, 4 warning, 5 notice, 6 info, 7 debug (RFC 5424). Prioritaet = Facility*8 + Severity, z. B. auth.warning = 4*8+4 = 36."
run "python3 -c \"print('auth.warning ->', 4*8+4, '| user.err ->', 1*8+3)\""
step "2. Rotation: logrotate verhindert volle Platten"
for i in $(seq 1 3000); do echo "$i Zeile $(printf '%050d' $i)" >> app.log; done
cat > lr.conf <<R
$W/app.log {
  size 100k
  rotate 3
  compress
  missingok
  su root root
  create 0640 root root
}
R
run "ls -l app.log | awk '{print \$5, \$9}'"
run "logrotate -s lr.state lr.conf; ls app.log* | tr '\\n' ' '; echo"
run "zcat app.log.1.gz | head -1; zcat app.log.1.gz | wc -l | sed 's/^/Zeilen in app.log.1.gz: /'"
echo "Merke: Ohne Rotation und ohne Ueberwachung des freien Platzes fuellt ein Log irgendwann das Dateisystem und zieht den Dienst mit."
step "3. Messwerte aus /proc: Basislinie und Schwellwerte"
cat > messen.py <<'P'
import time, os
def cpu():
    a = [int(x) for x in open('/proc/stat').readline().split()[1:]]
    return sum(a), a[3] + a[4]
def probe():
    t0, i0 = cpu(); time.sleep(0.5); t1, i1 = cpu()
    cpu_pct = 100 * (1 - (i1 - i0) / (t1 - t0))
    m = {l.split(':')[0]: int(l.split()[1]) for l in open('/proc/meminfo')}
    mem_pct = 100 * (1 - m['MemAvailable'] / m['MemTotal'])
    s = os.statvfs('/')
    disk_pct = 100 * (1 - s.f_bavail / s.f_blocks)
    return cpu_pct, mem_pct, disk_pct
print('%-8s %6s %6s %6s' % ('probe', 'cpu%', 'mem%', 'disk%'))
rows = [probe() for _ in range(5)]
for i, r in enumerate(rows): print('%-8d %6.1f %6.1f %6.1f' % ((i,) + r))
base = [sum(r[k] for r in rows) / len(rows) for k in range(3)]
print('Basislinie (Mittel): cpu %.1f mem %.1f disk %.1f' % tuple(base))
P
run "python3 messen.py"
cat > last.py <<'P'
import time
end = time.time() + 2
while time.time() < end: pass
P
(python3 last.py & python3 last.py & wait) &
sleep 0.3
run "python3 -c \"exec(open('messen.py').read().split('print(')[0]); r=probe(); print('unter Last: cpu %.1f%%' % r[0]); print('Schwelle 85%%: %s' % ('ALARM' if r[0]>85 else 'ok'))\""
wait
echo "Schwellwerte ohne Basislinie sind Raten; sinnvoll sind Werte relativ zum Normalbetrieb, mit Dauerbedingung (z. B. 5 Minuten ueber Schwelle), damit kurze Spitzen keinen Alarm ausloesen."
run "cat /proc/loadavg | awk '{print \"loadavg 1/5/15 min:\", \$1, \$2, \$3, \"| CPUs:\", $(nproc)}' 2>/dev/null || cat /proc/loadavg"
step "4. Log-Auswertung: Haeufigkeiten und Zeitachse"
cat > access.log <<'A'
10.0.0.5 - - [28/Nov/2026:10:00:01] "GET /index HTTP/1.1" 200 512
10.0.0.5 - - [28/Nov/2026:10:00:02] "GET /api/items HTTP/1.1" 200 2048
10.0.0.7 - - [28/Nov/2026:10:00:05] "GET /api/items HTTP/1.1" 500 120
10.0.0.7 - - [28/Nov/2026:10:00:06] "GET /api/items HTTP/1.1" 500 120
203.0.113.9 - - [28/Nov/2026:10:00:07] "POST /login HTTP/1.1" 401 80
203.0.113.9 - - [28/Nov/2026:10:00:08] "POST /login HTTP/1.1" 401 80
203.0.113.9 - - [28/Nov/2026:10:00:09] "POST /login HTTP/1.1" 401 80
10.0.0.5 - - [28/Nov/2026:10:01:10] "GET /index HTTP/1.1" 200 512
10.0.0.7 - - [28/Nov/2026:10:01:11] "GET /api/items HTTP/1.1" 500 120
A
run "awk '{print \$8}' access.log | sort | uniq -c | sort -rn"
run "awk '\$8==401 {print \$1}' access.log | sort | uniq -c | awk '\$1>=3 {print \"Verdacht Anmeldeversuche:\", \$2, \"(\"\$1\"x 401)\"}'"
run "awk '\$8>=500 {split(\$4,t,\":\"); print t[2]\":\"t[3], \$6}' access.log | sort | uniq -c"
step "5. Troubleshooting nach Methode: Dienst startet nicht"
cat > dienst.sh <<'D'
#!/bin/sh
# Dienst, der eine Konfiguration, ein Datenverzeichnis und einen freien Port braucht
CONF=${CONF:-/nonexistent/app.conf}
[ -r "$CONF" ] || { echo "FEHLER: Konfiguration $CONF nicht lesbar" >&2; exit 2; }
. "$CONF"
[ -d "$DATA" ] && [ -w "$DATA" ] || { echo "FEHLER: Datenverzeichnis $DATA fehlt oder nicht beschreibbar" >&2; exit 3; }
python3 -c "import socket,sys; s=socket.socket(); s.bind(('127.0.0.1',$PORT)); print('lauscht auf',$PORT)" || exit 4
D
chmod +x dienst.sh
echo "Methode: 1. Symptom beschreiben, 2. Aenderungen erfragen, 3. Hypothese, 4. mit einem Test pruefen, 5. eine Aenderung, 6. verifizieren, 7. dokumentieren."
run "./dienst.sh; echo exit=\$?"
printf 'DATA=%s/daten\nPORT=7071\n' $W > app.conf
run "CONF=$W/app.conf ./dienst.sh; echo exit=\$?"
mkdir daten
python3 -c "import socket;s=socket.socket();s.bind(('127.0.0.1',7071));s.listen(1);import time;time.sleep(5)" &
sleep 0.5
run "CONF=$W/app.conf ./dienst.sh 2>&1 | tail -1; echo exit=\${PIPESTATUS[0]}"
run "ss -tlnp 2>/dev/null | grep ':7071 ' | grep -o 'users:.*' | cut -c1-40"
wait
run "CONF=$W/app.conf ./dienst.sh; echo exit=\$?"
echo "Jeder Fehler war an einer eigenen Stelle (Konfiguration, Verzeichnis, Port); der Exit-Code (2, 3, 4) grenzt ein. Nach der Behebung wird verifiziert (Ausgabe 'lauscht auf') und dokumentiert."
run "strace -f -e trace=%file ./dienst.sh 2>&1 | grep nonexistent | cut -c1-100 | head -2"
step "6. Windows-Ereignisprotokoll und Leistungsdaten (nicht ausgefuehrt)"
cat <<'T'
Windows-Gegenstuecke (Fachwissen, in diesem Lauf nicht ausgefuehrt):
  Ereignisanzeige (eventvwr.msc): Protokolle Anwendung, Sicherheit, System; Stufen Information, Warnung, Fehler, Kritisch.
  PowerShell: Get-WinEvent -LogName System -MaxEvents 20 ; Get-WinEvent -FilterHashtable @{LogName='System'; Level=2}
  Leistung: perfmon, Get-Counter '\Processor(_Total)\% Processor Time'; Ressourcenmonitor (resmon); Task-Manager.
  Zuverlaessigkeitsverlauf (perfmon /rel) zeigt Abstuerze und Installationen auf einer Zeitachse.
T
