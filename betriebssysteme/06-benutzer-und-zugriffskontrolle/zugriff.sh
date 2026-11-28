#!/usr/bin/env bash
# Modul 6: Benutzer, Gruppen und Zugriffskontrolle. Konten und Gruppen in einer Sandbox (useradd -R), Rechtebits, setgid, Sticky-Bit, POSIX-ACLs mit Maske und Vererbung, setuid und NoNewPrivs, sudoers prüfen, Passwort-Hashes, SSH-Schlüssel, TOTP (Rechnung), Kontorichtlinien, Rechteaudit, Fehlerbilder.
. "$(dirname "$0")/../lab.sh"
lab_up
R=$W/root; mkdir -p $R/etc $R/home $R/srv
cp /etc/login.defs $R/etc/; printf 'root:x:0:0:root:/root:/bin/bash\n' > $R/etc/passwd; printf 'root:x:0:\n' > $R/etc/group; printf 'root:*:19000:0:99999:7:::\n' > $R/etc/shadow; printf 'root:*::\n' > $R/etc/gshadow
ua() { useradd -R $R "$@" 2>&1 | grep -v 'Warning: missing\|warning: chown\|dev/null'; }
step "1. Konten und Identitäten: normales Konto, Dienstkonto, Lebenszyklus (Sandbox $R, nicht das echte /etc)"
run "grep -E '^(UID_MIN|UID_MAX|SYS_UID_MIN|SYS_UID_MAX|GID_MIN)' /etc/login.defs | tr -s ' \\t' ' ' | tr '\\n' ';'"; echo
ua -u 2001 -s /bin/bash -c "Anna Muster" anna; ua -u 2002 -s /bin/bash -c "Bernd Beispiel" bernd; ua -u 2003 -s /bin/bash -c "Clara Test" clara; ua -r -u 990 -s /usr/sbin/nologin -c "Dienstkonto Sicherung" svc-backup
run "cut -d: -f1,3,4,5,7 $R/etc/passwd"
echo "--- Lebenszyklus: sperren, ablaufen lassen, löschen"
usermod -R $R -L bernd; chage -R $R -E 2026-12-31 clara
run "passwd -R $R -S bernd | awk '{print \$1, \"Status:\", \$2, \"(L = gesperrt)\"}'"
run "chage -R $R -l clara | grep 'Account expires'"
userdel -R $R bernd 2>&1 | grep -v 'warning\|dev/null'; run "cut -d: -f1 $R/etc/passwd | tr '\\n' ' '"
step "2. Gruppen und Rollen: setgid-Ordner für eine Fachabteilung"
groupadd -R $R buchhaltung; groupadd -R $R it-admin; usermod -R $R -aG buchhaltung anna; usermod -R $R -aG buchhaltung,it-admin clara
run "grep -E '^(buchhaltung|it-admin)' $R/etc/group"
mkdir -p $W/srv/buchhaltung
GB=$(grep '^buchhaltung' $R/etc/group | cut -d: -f3); UA=$(grep '^anna' $R/etc/passwd | cut -d: -f3); UC=$(grep '^clara' $R/etc/passwd | cut -d: -f3)
chown 0:$GB $W/srv/buchhaltung; chmod 2770 $W/srv/buchhaltung
as() { local u=$1 g=$2 gr=$3; shift 3; setpriv --reuid=$u --regid=$g --groups=$gr "$@"; }
run "ls -ldn $W/srv/buchhaltung | awk '{print \$1, \$3, \$4}'"
as $UA $UA $GB bash -c "echo Rechnung > $W/srv/buchhaltung/rechnung.txt"; ls -ln $W/srv/buchhaltung | tail -1 | awk '{print "von anna (Mitglied) angelegt: Rechte", $1, "Besitzer-ID", $3, "Gruppen-ID", $4, "(setgid vererbt die Gruppe)"}'
run "setpriv --reuid=2999 --regid=2999 --clear-groups cat $W/srv/buchhaltung/rechnung.txt; echo \"Ende-Status Fremder: \$?\""
step "3. Datei- und Verzeichnisrechte: Bits, umask, Sticky-Bit, ACLs mit Maske und Vererbung"
mkdir -p $W/share; chmod 1777 $W/share
as $UA $UA $UA bash -c "echo geheim > $W/share/anna.txt"
run "setpriv --reuid=$UC --regid=$UC --clear-groups unlink $W/share/anna.txt; echo \"Ende-Status (Sticky-Bit 1777): \$?\""
run "(umask 022; touch u22; umask 077; touch u77); ls -l u22 u77 | awk '{print \$1, \$9}'"
echo x > bericht.txt; chown $UA:$UA bericht.txt; chmod 640 bericht.txt
setfacl -m u:$UC:rw bericht.txt
run "getfacl -c bericht.txt | sed 's/^/  /'"
chmod g-w bericht.txt
run "getfacl -c bericht.txt | grep -E 'mask|clara|user:$UC' | sed 's/^/  nach chmod g-w: /'"
mkdir -p projekt; chown $UA:$UA projekt; setfacl -d -m u:$UC:rx projekt
as $UA $UA $UA bash -c "echo neu > projekt/neu.txt"; run "getfacl -c projekt/neu.txt | grep user: | sed 's/^/  geerbt aus default-ACL: /'"
echo "Windows (nicht ausgeführt): icacls <Pfad> zeigt/ändert ACLs; (OI)(CI)(F) beschreibt Vererbung an Dateien und Unterordner; die Registerkarte 'Effektiver Zugriff' berechnet wirksame Rechte aus Gruppen und Verweigerungen."
step "4. Privilegien: setuid, NoNewPrivs, sudoers prüfen"
cat > wer.c <<'C'
#include <stdio.h>
#include <unistd.h>
int main(void) { printf("reale UID %d, effektive UID %d\n", getuid(), geteuid()); return 0; }
C
gcc -w -o wer wer.c; chown 0:0 wer; chmod 4755 wer
run "setpriv --reuid=$UA --regid=$UA --clear-groups ./wer"
run "setpriv --reuid=$UA --regid=$UA --clear-groups --no-new-privs ./wer"
cat > sudoers.gut <<'S'
Cmnd_Alias DIENST = /usr/bin/systemctl restart nginx, /usr/bin/systemctl status nginx
%it-admin ALL=(root) DIENST
anna ALL=(root) NOPASSWD: /usr/bin/journalctl -u nginx
S
printf 'anna ALL=(root) ALL ALLES\n' > sudoers.kaputt
run "visudo -cf sudoers.gut"
run "visudo -cf sudoers.kaputt 2>&1 | head -2"
echo "Grundsatz: Rechte auf einzelne Befehle beschränken (Least Privilege), keine Kennwortfreiheit für 'ALL'. Windows (nicht ausgeführt): UAC trennt Administrator-Token und Standard-Token; 'runas' startet unter anderem Konto."
step "5. Authentisierung: Passwort-Hash, SSH-Schlüssel, TOTP-Rechnung"
run "echo -n 'Test-Passwort-123' | mkpasswd -s -m sha-512 -S abcdefgh | cut -c1-40"
run "echo -n 'Test-Passwort-123' | mkpasswd -s -m sha-512 -S zyxwvuts | cut -c1-40"
echo "Gleiches Passwort, anderer Salt: anderer Hash. Format \$6\$<Salt>\$<Hash> (SHA-512-Crypt)."
ssh-keygen -q -t ed25519 -N '' -C lab@example -f schluessel
run "stat -c '%a %n' schluessel schluessel.pub; ssh-keygen -lf schluessel.pub | cut -d' ' -f1,2 | cut -c1-30"
python3 - <<'P'
import hmac, hashlib, struct
def hotp(key, counter, digits):
    h = hmac.new(key, struct.pack('>Q', counter), hashlib.sha1).digest(); o = h[-1] & 15
    return str((struct.unpack('>I', h[o:o + 4])[0] & 0x7fffffff) % 10 ** digits).zfill(digits)
key = b'12345678901234567890'
print('TOTP nach RFC 6238 (SHA-1, 8 Stellen), Zeit 59 s:', hotp(key, 59 // 30, 8), '(Testvektor der RFC: 94287082)')
print('Dasselbe Verfahren in 30-s-Schritten: Zeit 1111111109:', hotp(key, 1111111109 // 30, 8), '(Testvektor: 07081804)')
P
echo "Zentral: Verzeichnisdienst (LDAP, Active Directory) prüft das Passwort online; offline funktionieren nur zwischengespeicherte Anmeldungen (Fachwissen, nicht ausgeführt)."
step "6. Passwort- und Kontorichtlinien: Stärke, Alterung, Sperre"
for pw in 'Passwort1' 'Tr0ub4dor&3' 'kleiner-gruener-esel-faehrt-regenbogen'; do printf '%-40s Bewertung (pwscore): ' "$pw"; echo "$pw" | pwscore 2>&1 | head -2 | tr '\n' ' '; echo; done
python3 - <<'P'
import math
print('Modell (gleichverteilt zufällig, Annahme!): 8 Zeichen aus 94 =', round(8 * math.log2(94)), 'Bit;', '4 Wörter aus 7776 (Diceware-Liste) =', round(4 * math.log2(7776)), 'Bit;', '6 Wörter =', round(6 * math.log2(7776)), 'Bit')
print('Von Menschen gewählte Passwörter sind weit weniger zufällig; die Zahlen sind Obergrenzen.')
P
chage -R $R -M 90 -m 1 -W 14 anna
run "chage -R $R -l anna | grep -E 'Maximum|Minimum|warning'"
run "grep -E '^(deny|unlock_time)' /etc/security/faillock.conf 2>/dev/null | head -2 || true; echo 'faillock-Bibliothek vorhanden: '\$(ls /lib/x86_64-linux-gnu/security/pam_faillock.so 2>/dev/null | wc -l)"
echo "Abwägung (Fachwissen, Quelle vor Veröffentlichung prüfen): feste Wechselintervalle erzeugen schwache Muster (Passwort1, Passwort2, ...); Länge und Mehrfaktor-Authentisierung bringen mehr; eine Kontosperre nach wenigen Fehlversuchen kann zum Aussperren fremder Konten missbraucht werden."
step "7. Rechteaudit: auffällige Dateien und Konten finden, mit Basislinie vergleichen"
mkdir -p audit; touch audit/ok.txt audit/offen.txt audit/waise.txt; chmod 666 audit/offen.txt; chown 3333:3333 audit/waise.txt
cp -p wer audit/sonderrecht
cat > rechteaudit.sh <<'A'
#!/usr/bin/env bash
# Rechteaudit für einen Ordner: weltbeschreibbar, setuid/setgid, Waisen ohne Konto
d=${1:-.}
echo "weltbeschreibbare Dateien:"; find "$d" -type f -perm -0002 -printf '  %m %p\n' 2>/dev/null | sed "s#$d/##"
echo "setuid/setgid-Dateien:";     find "$d" -type f \( -perm -4000 -o -perm -2000 \) -printf '  %m %p\n' 2>/dev/null | sed "s#$d/##"
echo "Dateien ohne bekannten Besitzer (Waisen):"; find "$d" \( -nouser -o -nogroup \) -printf '  %U:%G %p\n' 2>/dev/null | sed "s#$d/##"
A
run "bash rechteaudit.sh $W/audit"
run "awk -F: '\$2 == \"\" {print \"Konto ohne Passwortfeld: \" \$1}' $R/etc/shadow; awk -F: '\$3 == 0 && \$1 != \"root\" {print \"zweites Konto mit UID 0: \" \$1}' $R/etc/passwd; echo 'Kontenprüfung beendet (keine Treffer = nichts gemeldet)'"
cut -d: -f1,4 $R/etc/group | sort > basis.txt; usermod -R $R -aG it-admin anna; cut -d: -f1,4 $R/etc/group | sort > jetzt.txt
run "diff basis.txt jetzt.txt | grep '^[<>]'"
echo "Zeilen mit '<' gelten in der Basislinie, '>' im aktuellen Stand: so wird eine Änderung der Gruppenmitgliedschaft nachvollziehbar (Rezertifizierung)."
step "8. Fehlerbilder korrigieren: zu breite Rechte, verwaiste Konten, falsch geerbte ACL"
mkdir -p privat; echo vertraulich > privat/gehalt.txt; chmod 777 privat; chmod 666 privat/gehalt.txt
run "ls -ld privat privat/gehalt.txt | awk '{print \$1, \$9}'"
chmod 700 privat; chmod 600 privat/gehalt.txt
run "ls -ld privat privat/gehalt.txt | awk '{print \"korrigiert:\", \$1, \$9}'"
run "ls -ln audit/waise.txt | awk '{print \"Waise: Besitzer-ID\", \$3, \"ohne Konto -> neu zuordnen oder löschen\"}'; chown $UA:$UA audit/waise.txt; ls -ln audit/waise.txt | awk '{print \"zugeordnet: Besitzer-ID\", \$3}'" 
mkdir -p vererbt; setfacl -d -m u:$UC:rwx vererbt; echo pw > vererbt/zugang.txt
run "getfacl -c vererbt/zugang.txt | grep -E 'user:$UC|mask' | sed 's/^/  Datei erbt: /'"
setfacl -b vererbt/zugang.txt; setfacl -k vererbt
run "getfacl -c vererbt | grep -c default | sed 's/^/Default-Einträge nach setfacl -k: /'"
