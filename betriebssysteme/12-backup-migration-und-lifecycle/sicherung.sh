#!/usr/bin/env bash
# Modul 12: Backup, Migration, Recovery und Lifecycle. Inkrementelles tar, rsync mit Hardlink-Schnappschuessen, konsistente SQLite-Sicherung, Restore-Test mit Pruefsummen, RPO/RTO-Rechnung, Migration mit Abgleich und Rueckweg. Herstellerfristen werden nicht angegeben (aendern sich); Windows-Werkzeuge als Text.
. "$(dirname "$0")/../lab.sh"
lab_up
mkdir -p quelle/docs quelle/bilder
for i in $(seq 1 20); do echo "Dokument $i" > quelle/docs/d$i.txt; done
head -c 2000000 /dev/urandom > quelle/bilder/foto1.bin
step "1. Voll- und inkrementelle Sicherung mit tar"
run "tar --listed-incremental=snap.snar -czf voll.tgz -C quelle . && tar -tzf voll.tgz | grep -c -v '/$' | sed 's/^/Dateien in der Vollsicherung: /'"
echo "Dokument neu" > quelle/docs/d21.txt; echo "Dokument 3 geaendert" > quelle/docs/d3.txt; unlink quelle/docs/d5.txt
run "tar --listed-incremental=snap.snar -czf inkr1.tgz -C quelle . && tar -tzf inkr1.tgz | grep -v '/$' | sort"
echo "Die inkrementelle Sicherung enthaelt nur Neues und Geaendertes (d3, d21); die Loeschung von d5 steht im Verzeichnisverzeichnis und wird beim Wiederherstellen nachgezogen."
mkdir -p wieder
run "tar --listed-incremental=/dev/null -xzf voll.tgz -C wieder && tar --listed-incremental=/dev/null -xzf inkr1.tgz -C wieder && ls wieder/docs | wc -l | sed 's/^/Dateien in docs nach Wiederherstellung: /'; test -e wieder/docs/d5.txt && echo 'd5 vorhanden' || echo 'd5 geloescht wie im Original'"
run "diff -r quelle wieder && echo 'Wiederherstellung identisch zur Quelle'"
step "2. rsync-Schnappschuesse mit Hardlinks (--link-dest)"
mkdir -p snap
rsync -a quelle/ snap/t1/
echo "Dokument 3 noch einmal" > quelle/docs/d3.txt
rsync -a --link-dest=$W/snap/t1 quelle/ snap/t2/
run "du -sm snap/t1 snap/t2 snap | sed 's/^/MB: /'"
run "stat -c '%i %h %n' snap/t1/bilder/foto1.bin snap/t2/bilder/foto1.bin snap/t1/docs/d3.txt snap/t2/docs/d3.txt"
echo "Gleiche Inode-Nummer und Linkzaehler 2: das unveraenderte Foto liegt nur einmal auf der Platte; geaenderte Dateien (d3) sind getrennte Kopien. Jeder Schnappschuss wirkt wie eine Vollsicherung. Hardlinks schuetzen nicht vor Plattenausfall; die Sicherung muss auf anderen Datentraeger/Ort."
step "3. Konsistente Datenbanksicherung: Dateikopie gegen Online-Backup"
python3 - <<'P'
import sqlite3
c = sqlite3.connect('db.sqlite'); c.execute('create table t(id integer primary key, v text)')
c.executemany('insert into t(v) values (?)', [('x'*200,)]*20000); c.commit(); c.close()
P
cat > schreiber.py <<'P'
import sqlite3, time
c = sqlite3.connect('db.sqlite', timeout=30, isolation_level=None)
c.execute('PRAGMA journal_mode=WAL')
for i in range(300):
    c.execute('begin'); c.execute("insert into t(v) values ('neu')"); c.execute("update t set v='geaendert' where id=?", (i+1,)); c.execute('commit'); time.sleep(0.005)
P
python3 schreiber.py &
sleep 0.3
cp db.sqlite kopie.sqlite
sqlite3 db.sqlite ".backup 'online.sqlite'"
wait
run "sqlite3 online.sqlite 'PRAGMA integrity_check; select count(*) from t;' | tr '\\n' ' '; echo"
run "sqlite3 kopie.sqlite 'select count(*) from t;' 2>&1 | head -1"
echo "Die reine Dateikopie unter Last ignoriert den WAL-Teil (db.sqlite-wal): sie zeigt einen aelteren Stand oder ist inkonsistent. Das Online-Backup (.backup) liefert einen in sich stimmigen Stand. Entsprechend nutzt man unter Windows VSS-faehige Sicherung, bei Datenbanken deren eigenes Werkzeug."
step "4. Restore-Test: Sicherung ohne Wiederherstellung ist keine Sicherung"
( cd quelle && find . -type f -print0 | sort -z | xargs -0 sha256sum ) > manifest.sha256
tar -czf test.tgz -C quelle .
unlink quelle/docs/d1.txt; echo kaputt > quelle/docs/d2.txt
run "(cd quelle && sha256sum -c ../manifest.sha256 2>&1 | grep -v ': OK')"
run "tar -xzf test.tgz -C quelle && (cd quelle && sha256sum -c ../manifest.sha256 | grep -vc ': OK' | sed 's/^/Abweichungen nach Restore: /')"
head -c 300 test.tgz > defekt.tgz
run "gzip -t defekt.tgz; echo defekt.tgz exit=\$?; gzip -t test.tgz && echo 'test.tgz: Archiv in Ordnung'"
step "5. RPO und RTO rechnen und die Wiederherstellungszeit messen"
python3 - <<'P'
import time, subprocess, os
# Wiederherstellungsrate messen: 200 MB schreiben, tar, entpacken
os.makedirs('rt/q', exist_ok=True)
with open('rt/q/blob.bin','wb') as f:
    for _ in range(200): f.write(os.urandom(1<<20))
subprocess.run(['tar','-cf','rt/a.tar','-C','rt/q','.'],check=True)
os.makedirs('rt/z', exist_ok=True)
t=time.time(); subprocess.run(['tar','-xf','rt/a.tar','-C','rt/z'],check=True); d=time.time()-t
rate=200/d
print('gemessene Wiederherstellungsrate (lokal): %.0f MB/s' % rate)
daten_gb=500; netz_mbs=110   # Annahme: 1-Gbit-Netz, rund 110 MB/s
print('Modell: %d GB ueber %d MB/s = %.1f h (nur Datenuebertragung, ohne Installation, Pruefung, Abstimmung)' % (daten_gb, netz_mbs, daten_gb*1024/netz_mbs/3600))
print('RPO = hoechster tolerierter Datenverlust = Sicherungsabstand: nachts 1x taeglich -> bis 24 h; stuendlich -> bis 1 h')
print('RTO = tolerierte Ausfallzeit; Messwert + Aufbau + Pruefung muss darunter liegen')
P
step "6. Migration: Daten verschieben, abgleichen, Rueckweg offen halten"
mkdir -p alt/home/anna alt/daten; echo anna > alt/home/anna/profil.txt; chmod 640 alt/home/anna/profil.txt; echo geheim > alt/daten/projekt.dat; ln alt/daten/projekt.dat alt/daten/projekt.hart
setfacl -m u:nobody:r alt/home/anna/profil.txt
run "rsync -aHAX alt/ neu/ && echo 'rsync -aHAX fertig'"
run "getfacl -p alt/home/anna/profil.txt | grep -E 'user:nobody'; getfacl -p neu/home/anna/profil.txt | grep -E 'user:nobody'"
run "stat -c '%i %h %n' neu/daten/projekt.dat neu/daten/projekt.hart"
run "diff -r alt neu && echo 'Inhalt identisch'"
run "rsync -aHAXn --delete --itemize-changes alt/ neu/ | wc -l | sed 's/^/Unterschiede im Trockenlauf: /'"
echo "Ohne -A -X gehen ACLs und erweiterte Attribute verloren, ohne -H werden Hardlinks zu zwei getrennten Dateien. Das alte System bleibt bis zur Abnahme unveraendert (Rueckweg); Cutover erst nach Abgleich, danach nur lesend aufbewahren."
rsync -a alt/ neu_ohne/
run "getfacl -p neu_ohne/home/anna/profil.txt | grep -c 'user:nobody' | sed 's/^/ACL-Eintraege ohne -A: /'"
step "7. Lifecycle: Stand des eigenen Systems und Methode"
run "grep -E '^(PRETTY_NAME|VERSION_ID)=' /etc/os-release"
run "dpkg-query -W -f='\${Status}\\n' | grep -c 'install ok installed' | sed 's/^/installierte Pakete: /'"
run "apt list --upgradable 2>/dev/null | tail -n +2 | wc -l | sed 's/^/ausstehende Updates im Container: /'"
cat <<'T'
Lifecycle-Methode (Fachwissen): Bestand erfassen (Version, Rolle, Verantwortlicher), Herstellersupport-Ende je Version aus der offiziellen Lifecycle-Seite entnehmen und mit Datum notieren (Fristen aendern sich; hier bewusst keine Daten), Risiko und Migrationsfenster planen, Alternativen: In-Place-Upgrade (schnell, Altlasten bleiben), Neuinstallation mit Datenmigration (sauber, mehr Aufwand), Ersatz durch Container/Dienst.
Windows-Gegenstuecke (nicht ausgefuehrt): Windows-Sicherung/wbadmin, Schattenkopien (VSS), robocopy /MIR /COPYALL /R:1 /W:1, USMT oder OneDrive-Ordnerumleitung fuer Profile, Wiederherstellungspunkte, Windows RE (Starthilfe, Eingabeaufforderung), Systemabbild.
Nach der Migration: Abnahmeliste (Dienste laufen, Rechte geprueft, Monitoring und Backup auf dem neuen System aktiv, Altsystem zeitlich begrenzt aufbewahrt, dann sicher ausser Betrieb genommen und Datentraeger bereinigt).
T
