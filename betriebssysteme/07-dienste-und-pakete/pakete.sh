#!/usr/bin/env bash
# Benötigt zusätzlich: apt-utils (apt-ftparchive), gnupg, systemd (systemd-analyze), openssh-server (sshd), gcc.
# Modul 7: Dienste, Pakete und Software-Lifecycle. dpkg/apt-Abfragen, eigenes signiertes Paket-Archiv mit Abhängigkeitskonflikt, Signatur- und Hash-Prüfung, Installation und Rollback in einer Sandbox, systemd-Unit prüfen, Daemon-Signale, Konfigurationsvorrang (sshd), Bibliotheksversionen, Inventar und Lizenzen.
. "$(dirname "$0")/../lab.sh"
lab_up
step "1. Paketverwaltung unter Linux: Abfragen (Paket, Datei, Version, Quelle)"
run "dpkg -S /usr/bin/ls"
run "dpkg-query -W -f='\${Package} \${Version} \${Architecture} \${Status}\\n' coreutils"
run "apt-cache policy coreutils | sed -n '1,4p'"
run "dpkg -L coreutils | head -4"
echo "Entsprechungen (Fachwissen, nicht ausgeführt): apt install ↔ dnf install ↔ zypper install; apt-cache policy ↔ dnf info; dpkg -L ↔ rpm -ql; dpkg -S ↔ rpm -qf."
step "2. Eigenes signiertes Archiv: zwei Bibliotheksversionen und zwei Programme mit widersprüchlichen Abhängigkeiten"
mkp() { local n=$1 v=$2 dep=$3 d=pkg/$1_$2; mkdir -p $d/DEBIAN $d/usr/share/$n; printf 'Package: %s\nVersion: %s\nArchitecture: all\nMaintainer: Lab <lab@example>\nDescription: Übungspaket %s\n%s' $n $v $n "${dep:+Depends: $dep
}" > $d/DEBIAN/control; echo "$n $v" > $d/usr/share/$n/version.txt; dpkg-deb --build -Zgzip $d archiv/${n}_${v}_all.deb >/dev/null; }
mkdir -p archiv pkg
mkp lab-lib 1.0 ""; mkp lab-lib 2.0 ""; mkp lab-app 1.0 "lab-lib (>= 2.0)"; mkp lab-altapp 1.0 "lab-lib (<< 2.0)"
export GNUPGHOME=$W/gnupg; mkdir -m 700 $GNUPGHOME
gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key "Lab Archiv <lab@example>" ed25519 sign never >/dev/null 2>&1
(cd archiv && apt-ftparchive packages . > Packages && apt-ftparchive release . > Release && gpg --batch --pinentry-mode loopback --passphrase '' --clearsign -o InRelease Release && gpg --batch --pinentry-mode loopback --passphrase '' -abs -o Release.gpg Release)
gpg --export > lab-key.gpg
run "ls archiv | tr '\\n' ' '; echo"
mkdir -p apt/state/lists/partial apt/cache/archives/partial; : > apt/status
echo "deb [signed-by=$W/lab-key.gpg] file://$W/archiv ./" > apt/sources.list
cat > apt.conf <<A
Dir::Etc::sourcelist "$W/apt/sources.list";
Dir::Etc::sourceparts "$W/apt/leer";
Dir::State "$W/apt/state";
Dir::State::status "$W/apt/status";
Dir::Cache "$W/apt/cache";
APT::Sandbox::User "root";
Debug::NoLocking "true";
A
mkdir -p apt/leer; export APT_CONFIG=$W/apt.conf
run "apt-get update 2>&1 | grep -v 'Error connecting' | sed 's#$W#W#g' | cut -c1-110"
run "apt-cache policy lab-lib | sed -n '1,3p;/Version table/,\$p' | head -6"
echo "--- Auflösung: lab-app braucht lab-lib (>= 2.0), lab-altapp braucht lab-lib (<< 2.0)"
run "apt-get -s install lab-app | grep -E '^(Inst|Conf|E:)'"
run "apt-get -s install lab-app lab-altapp 2>&1 | grep -vE '^(Reading|Building|The following|  )' | head -6 | cut -c1-120"
step "3. Vertrauenskette: Signatur, Hash, Schlüssel – drei Manipulationen"
cp -r archiv archiv-ok
echo "--- a) Release verändert (Signatur passt nicht mehr)"
cp archiv/InRelease InRelease.bak; sed -i 's/^Date: .*/Date: Mon, 01 Jan 2001 00:00:00 UTC/' archiv/InRelease
run "apt-get update 2>&1 | grep -v 'Error connecting' | grep -E 'BADSIG|invalid|signature|E:' | head -2 | sed 's#$W#W#g' | cut -c1-120"
cp InRelease.bak archiv/InRelease
echo "--- b) Paketdatei verändert (Hash aus Packages passt nicht mehr)"
apt-get update >/dev/null 2>&1
printf 'x' >> archiv/lab-lib_2.0_all.deb
run "cd $W/apt/cache/archives && apt-get download lab-lib=2.0 2>&1 | grep -E 'Hash|Size|E:' | head -2 | sed 's#$W#W#g' | cut -c1-130"
cp archiv-ok/lab-lib_2.0_all.deb archiv/
echo "--- c) Archiv ohne Signatur (kein signed-by, keine Signaturdateien)"
mkdir -p archiv-unsigned; cp archiv/*.deb archiv-unsigned/; (cd archiv-unsigned && apt-ftparchive packages . > Packages && apt-ftparchive release . > Release)
echo "deb file://$W/archiv-unsigned ./" > apt/sources.list
run "apt-get update 2>&1 | grep -v 'Error connecting' | grep -E 'not signed|E:|Err' | head -2 | sed 's#$W#W#g' | cut -c1-130"
echo "deb [signed-by=$W/lab-key.gpg] file://$W/archiv ./" > apt/sources.list; apt-get update >/dev/null 2>&1
echo "--- Der Ubuntu-Archivschlüssel dieses Systems (Fingerabdruck als Vergleichswert, nicht geprüft gegen die Ubuntu-Webseite)"
run "gpg --show-keys --with-fingerprint --with-colons /usr/share/keyrings/ubuntu-archive-keyring.gpg 2>/dev/null | awk -F: '/^fpr/ {print \$10}' | head -2"
step "4. Installation, Update und Rollback in einer Sandbox (dpkg --root)"
R=$W/sys; mkdir -p $R/var/lib/dpkg; : > $R/var/lib/dpkg/status
D="dpkg --root=$R --force-not-root --force-script-chrootless"
run "$D -i archiv/lab-lib_1.0_all.deb 2>&1 | grep -E 'Setting up|Selecting|E:' | head -2; cat $R/usr/share/lab-lib/version.txt"
run "$D -i archiv/lab-lib_2.0_all.deb 2>&1 | grep -E 'Preparing|Unpacking|Setting' | head -3 | cut -c1-90; cat $R/usr/share/lab-lib/version.txt"
run "$D -i archiv/lab-altapp_1.0_all.deb 2>&1 | grep -iE 'depends|error|dependency' | head -2 | cut -c1-140"
echo "--- Rollback auf die alte Version"
run "$D -i archiv/lab-lib_1.0_all.deb 2>&1 | grep -E 'downgrad|Unpacking|Preparing' | head -2 | cut -c1-90; cat $R/usr/share/lab-lib/version.txt"
run "dpkg --compare-versions 2.0 gt 1.0 && echo '2.0 ist neuer als 1.0'; dpkg --compare-versions 1.0-1ubuntu0.1 gt 1.0-1 && echo '1.0-1ubuntu0.1 ist neuer als 1.0-1 (Sicherheitsaktualisierungen erhöhen oft nur den Zusatz)'"
echo "Patchfenster (Fachwissen): erst Testsystem, dann Produktion in Wellen; vor dem Update Sicherung oder Snapshot; Rückfallweg wie oben vorbereiten. Windows (nicht ausgeführt): MSI per 'msiexec /i paket.msi /qn', winget per 'winget install --id <Kennung> --silent', zentral über WSUS oder Intune."
step "5. Dienste: Unit-Datei prüfen, Reihenfolge der Abhängigkeiten, Signale an einen Daemon"
mkdir -p units; cat > units/lab-web.service <<'U'
[Unit]
Description=Lab-Webdienst (Beispiel)
After=network-online.target lab-db.service
Wants=network-online.target
Requires=lab-db.service
[Service]
Type=simple
ExecStart=/usr/bin/python3 -m http.server 8088
Restart=on-failure
RestartSec=2
User=nobody
NoNewPrivileges=true
[Install]
WantedBy=multi-user.target
U
cat > units/lab-db.service <<'U'
[Unit]
Description=Lab-Datenbank (Beispiel)
[Service]
Type=simple
ExecStart=/usr/bin/sleep infinity
[Install]
WantedBy=multi-user.target
U
sed 's/^ExecStart=.*/ExecStart=python3 -m http.server/' units/lab-web.service > units/relativ.service
run "systemd-analyze verify units/lab-db.service units/lab-web.service 2>&1 | grep -v 'Binding to IPv6' | sed 's#$W#W#g'; echo \"Ende-Status von verify: \${PIPESTATUS[0]} (keine Meldung = Dateien in Ordnung)\""
run "systemd-analyze verify units/relativ.service 2>&1 | grep -v 'Binding to IPv6' | sed 's#$W#W#g' | cut -c1-140"
python3 - <<'P'
import re, graphlib
u = {n: open('units/%s.service' % n).read() for n in ('lab-web', 'lab-db')}
g = {}
for n, t in u.items():
    g.setdefault(n + '.service', set())
    for m in re.findall(r'^(?:After|Requires)=(.*)$', t, re.M):
        for d in m.split():
            if d.endswith('.service'): g[n + '.service'].add(d)
print('Startreihenfolge nach After=/Requires= (Modell, keine echte systemd-Auswertung):', ' -> '.join(graphlib.TopologicalSorter(g).static_order()))
P
cat > daemon.py <<'P'
import os, signal, sys, time
cfg = {'text': 'Konfiguration v1'}
def hup(*a): cfg['text'] = open('daemon.cfg').read().strip(); print('SIGHUP: Konfiguration neu gelesen ->', cfg['text'], flush=True)
def term(*a): print('SIGTERM: sauber beendet', flush=True); sys.exit(0)
signal.signal(signal.SIGHUP, hup); signal.signal(signal.SIGTERM, term)
open('daemon.pid', 'w').write(str(os.getpid())); print('Daemon gestartet, PID-Datei geschrieben, Konfiguration:', cfg['text'], flush=True)
while True: time.sleep(0.2)
P
echo 'Konfiguration v1' > daemon.cfg
python3 daemon.py > daemon.log 2>&1 & sleep 0.6
echo 'Konfiguration v2' > daemon.cfg; kill -HUP $(cat daemon.pid); sleep 0.4; kill -TERM $(cat daemon.pid); sleep 0.4
run "cat daemon.log"
echo "Restart=on-failure in der Unit heißt: systemd startet den Dienst nach RestartSec neu, wenn er mit Fehlerstatus endet (Fachwissen, nicht ausgeführt: kein systemd als Init im Container)."
step "6. Konfigurationsvorrang: Hauptdatei, Einbindung, Standardwerte (sshd)"
mkdir -p sshd.d; printf 'Include %s/sshd.d/*.conf\nPermitRootLogin no\nMaxAuthTries 6\n' $W > sshd_config
echo 'MaxAuthTries 3' > sshd.d/10-hart.conf
ssh-keygen -q -t ed25519 -N '' -f hostkey; echo "HostKey $W/hostkey" >> sshd_config
run "sshd -T -f sshd_config 2>&1 | grep -iE '^(maxauthtries|permitrootlogin|passwordauthentication)'"
run "sshd -T -f /dev/null -h hostkey 2>&1 | grep -iE '^(maxauthtries|permitrootlogin|passwordauthentication)'"
echo "Lesart: Der erste gesetzte Wert gewinnt, deshalb steht Include vor den Standardzeilen: MaxAuthTries ist 3 (Einbindung), nicht 6 (Hauptdatei). Ohne Datei gelten die Standardwerte des Programms (zweiter Block)."
run "printf 'PermitRootLogin vielleicht\\n' > kaputt_config; sshd -t -f kaputt_config 2>&1 | head -2 | cut -c1-120"
step "7. Versionskonflikte bei Bibliotheken: eine fehlende und zwei nebeneinander installierte Versionen"
mkdir -p lib1 lib2; cat > v1.c <<'C'
int ver(void) { return 1; }
C
cat > v2.c <<'C'
int ver(void) { return 2; }
C
gcc -shared -fPIC -Wl,-soname,libver.so.1 -o lib1/libver.so.1 v1.c; gcc -shared -fPIC -Wl,-soname,libver.so.2 -o lib2/libver.so.2 v2.c
cat > app.c <<'C'
#include <stdio.h>
int ver(void);
int main(void) { printf("Bibliotheksversion %d\n", ver()); return 0; }
C
ln -sf libver.so.1 lib1/libver.so; gcc -o app1 app.c -Llib1 -lver; ln -sf libver.so.2 lib2/libver.so; gcc -o app2 app.c -Llib2 -lver
run "LD_LIBRARY_PATH=lib1:lib2 ./app1; LD_LIBRARY_PATH=lib1:lib2 ./app2"
run "./app1 2>&1 | head -2"
run "LD_LIBRARY_PATH=lib1:lib2 ldd app1 | grep libver; LD_LIBRARY_PATH=lib1:lib2 ldd app2 | grep libver"
echo "Zwei Programme brauchen verschiedene Hauptversionen (soname libver.so.1 und libver.so.2): beide können nebeneinander installiert sein; fehlt eine, meldet der Lader den Fehler. Windows (nicht ausgeführt): ähnliche Konflikte bei DLLs; der Side-by-Side-Speicher WinSxS hält mehrere Versionen vor."
step "8. Softwareinventar und Lizenzen"
dpkg-query -W -f='${Package}\t${Version}\n' | sort > inventar.txt
run "echo \"installierte Pakete: \$(wc -l < inventar.txt); Prüfsumme der Liste: \$(sha256sum inventar.txt | cut -c1-16)\""
run "for p in \$(cut -f1 inventar.txt | head -300); do grep -h -m1 '^License:' /usr/share/doc/\$p/copyright 2>/dev/null | sed 's/^License: *//; s/ .*//'; done | sort | uniq -c | sort -rn | head -5"
cp inventar.txt basis-inventar.txt; $D -i archiv/lab-lib_2.0_all.deb >/dev/null 2>&1; $D -i archiv/lab-app_1.0_all.deb >/dev/null 2>&1
dpkg --root=$R --force-not-root -l 2>/dev/null | awk '/^ii/ {print $2 "\t" $3}' | sort > sandbox-inventar.txt
run "cat sandbox-inventar.txt"
echo "Lizenz- und Freigabeaspekte (Fachwissen): die Lizenzzeile aus /usr/share/doc/<Paket>/copyright ist nur ein Hinweis; die Freigabe prüft die Organisation selbst. Die Lizenzzählung oben deckt nur Pakete mit einer 'License:'-Zeile ab."
