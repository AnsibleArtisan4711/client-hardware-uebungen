#!/usr/bin/env bash
# Modul 10: Security, Hardening und Compliance. Basisprüfung Soll/Ist (sshd, sysctl, Rechte), SUID-Inventar, Dateiintegrität mit AIDE, LUKS-Header, Allowlist nach Hash, Regelwerk-Syntaxprüfung, Beweissicherung mit Prüfsummen. Windows-Härtung als Text.
. "$(dirname "$0")/../lab.sh"
lab_up
mkdir -p etc
step "1. Baseline pruefen: Soll gegen Ist (sshd-Konfiguration)"
ssh-keygen -q -t ed25519 -N '' -f hk
cat > etc/sshd_schwach <<R
HostKey $W/hk
PermitRootLogin yes
PasswordAuthentication yes
X11Forwarding yes
MaxAuthTries 10
PermitEmptyPasswords no
R
cat > etc/sshd_gehaertet <<R
HostKey $W/hk
PermitRootLogin no
PasswordAuthentication no
X11Forwarding no
MaxAuthTries 3
PermitEmptyPasswords no
LoginGraceTime 30
R
cat > check.sh <<'C'
#!/bin/bash
# Soll-Ist-Vergleich fuer sshd; Ausgabe PASS/FAIL je Regel; Exit-Code = Anzahl FAIL
cfg=$1; fail=0
eff=$(/usr/sbin/sshd -T -f "$cfg" 2>/dev/null)
chk() { local key=$1 want=$2 got; got=$(echo "$eff" | awk -v k="$key" '$1==k{print $2; exit}')
  if [ "$got" = "$want" ]; then printf 'PASS  %-24s soll=%-6s ist=%s\n' $key $want "$got"; else printf 'FAIL  %-24s soll=%-6s ist=%s\n' $key $want "$got"; fail=$((fail+1)); fi; }
chk permitrootlogin no; chk passwordauthentication no; chk x11forwarding no; chk maxauthtries 3; chk permitemptypasswords no
echo "Ergebnis: $fail Abweichung(en)"; exit $fail
C
chmod +x check.sh
run "./check.sh etc/sshd_schwach; echo exit=\$?"
run "./check.sh etc/sshd_gehaertet; echo exit=\$?"
run "/usr/sbin/sshd -t -f etc/sshd_gehaertet && echo 'Syntax der gehaerteten Datei: ok'"
echo "Merke: Geprueft wird die wirksame Konfiguration (sshd -T), nicht der Dateitext; Soll-Werte stammen aus einer benannten Quelle (z. B. interne Richtlinie, CIS-Benchmark, BSI-Baustein) und werden dokumentiert."
step "2. Kernel-Parameter (sysctl) lesen und vergleichen"
cat > sysctl_soll.txt <<'S'
kernel.randomize_va_space=2
net.ipv4.conf.all.rp_filter=1
net.ipv4.tcp_syncookies=1
net.ipv4.conf.all.accept_redirects=0
fs.protected_symlinks=1
S
run "while IFS== read k v; do i=\$(sysctl -n \$k 2>/dev/null); [ \"\$i\" = \"\$v\" ] && s=PASS || s=FAIL; printf '%-5s %-36s soll=%s ist=%s\\n' \$s \$k \$v \"\$i\"; done < sysctl_soll.txt"
echo "Hinweis: Die FAIL-Zeilen dieses Laufs betreffen die Container-VM und nicht ein Muster-System; die Pruefung zeigt, dass Ist und Soll abweichen koennen und dokumentiert werden muessen."
step "3. SUID/SGID und world-writable: Inventar und Abweichung"
run "find /usr/bin /usr/sbin /bin /sbin -xdev -perm -4000 -type f 2>/dev/null | sort | tee suid_basis.txt | wc -l | sed 's/^/SUID-Dateien in den Systempfaden: /'"
mkdir -p test; cp /bin/cat test/tool; chmod 4755 test/tool; chmod 666 test/offen.conf 2>/dev/null; touch test/offen.conf; chmod 666 test/offen.conf
run "find test -perm -4000 -type f"
run "find test -perm -0002 -type f"
run "find /usr/bin /usr/sbin /bin /sbin -xdev -perm -4000 -type f 2>/dev/null | sort | diff suid_basis.txt - && echo 'Systempfade unveraendert'"
echo "Eine neue SUID-Datei fiele im Vergleich mit der Basis sofort auf; unter test/ liegt sie nur im Arbeitsordner."
step "4. Dateiintegritaet mit AIDE"
mkdir -p ueberwacht; echo "root:x:0:0" > ueberwacht/passwd.kopie; echo "port=22" > ueberwacht/dienst.conf
cat > aide.conf <<R
database_in=file:$W/aide.db
database_out=file:$W/aide.db.new
database_new=file:$W/aide.db.new
report_url=stdout
NORMAL = p+u+g+s+sha256
$W/ueberwacht NORMAL
R
run "aide -c aide.conf --init 2>&1 | grep -E 'AIDE successfully|Number of entries' ; cp aide.db.new aide.db"
run "aide -c aide.conf --check 2>&1 | grep -E 'AIDE found|AIDE found NO' | head -1"
echo "port=2222" > ueberwacht/dienst.conf; echo "evil" > ueberwacht/neu.sh
run "aide -c aide.conf --check 2>&1 | grep -E 'AIDE found|^(Added|Changed|Removed)|^(f|d)[ +-]|dienst.conf|neu.sh' | sed 's#$W/##' | head -8"
echo "AIDE meldet geaenderte und neue Dateien. Ob die Aenderung gewollt war, entscheidet der Mensch; danach wird die Datenbank neu erzeugt. Die Datenbank selbst gehoert auf einen schreibgeschuetzten Ort."
step "5. Verschluesselung ruhender Daten: LUKS-Header (ohne Geraetezuordnung)"
dd if=/dev/zero of=luks.img bs=1M count=32 2>/dev/null
echo -n 'Passphrase-Eins' | cryptsetup luksFormat --pbkdf pbkdf2 --pbkdf-force-iterations 1000 -q luks.img -
run "cryptsetup luksDump luks.img | grep -E '^Version|Cipher|^  [0-9]: luks2|PBKDF|Key Slots|^[ 0-9]+: luks2' | head -8"
run "cryptsetup luksDump luks.img | sed -n '/^Keyslots/,/^Tokens/p' | grep -E '^  [0-9]+: luks2'"
echo -n 'Passphrase-Eins' | cryptsetup open --test-passphrase luks.img -; echo "Test Passphrase-Eins: exit=$?"
echo -n 'falsch' | cryptsetup open --test-passphrase luks.img - 2>&1 | tail -1; echo "Test falsch: exit=${PIPESTATUS[1]}"
echo -n 'Passphrase-Eins' > pw1; echo -n 'Passphrase-Zwei' > pw2
run "cryptsetup luksAddKey --pbkdf pbkdf2 --pbkdf-force-iterations 1000 -d pw1 luks.img pw2; cryptsetup luksDump luks.img | sed -n '/^Keyslots/,/^Tokens/p' | grep -E '^  [0-9]+: luks2' | tr '\\n' ' '; echo"
run "cryptsetup luksHeaderBackup luks.img --header-backup-file header.bak && ls -l header.bak | awk '{print \"Header-Sicherung:\", \$5, \"Bytes\"}'"
dd if=/dev/zero of=luks.img bs=1k count=64 conv=notrunc 2>/dev/null
run "cryptsetup open --test-passphrase -d pw1 luks.img; echo exit=\$?"
run "cryptsetup luksHeaderRestore -q luks.img --header-backup-file header.bak; cryptsetup open --test-passphrase -d pw1 luks.img; echo exit=\$?"
echo "Ohne den LUKS-Header sind die Daten unzugaenglich; die Header-Sicherung gehoert getrennt vom Datentraeger aufbewahrt. Das Mapping (cryptsetup open ... /dev/mapper) fehlt in dieser VM mangels device-mapper und wurde nicht ausgefuehrt."
step "6. Anwendungssteuerung: Allowlist nach Pruefsumme"
cp /bin/true erlaubt.bin; cp /bin/false fremd.bin
sha256sum erlaubt.bin > allowlist.txt
cat > starte.sh <<'C'
#!/bin/bash
# Startet ein Programm nur, wenn seine SHA-256-Summe in der Allowlist steht
h=$(sha256sum "$1" | cut -d' ' -f1)
if grep -q "^$h " allowlist.txt; then echo "ERLAUBT $1 ($h)" | cut -c1-70; "$1"; else echo "ABGELEHNT $1 (Summe nicht in Allowlist)"; return 1 2>/dev/null || exit 1; fi
C
chmod +x starte.sh
run "./starte.sh ./erlaubt.bin; echo exit=\$?"
run "./starte.sh ./fremd.bin; echo exit=\$?"
printf '\0' >> erlaubt.bin
run "./starte.sh ./erlaubt.bin; echo exit=\$?"
echo "Schon ein angehaengtes Byte aendert die Summe. Produktive Loesungen (AppLocker/WDAC unter Windows, fapolicyd/IMA unter Linux) pruefen zusaetzlich Signatur und Herausgeber."
step "7. Firewall-Regelwerk vor dem Einspielen pruefen"
cat > regeln.nft <<'N'
table inet filter {
  chain input {
    type filter hook input priority 0; policy drop;
    ct state established,related accept
    tcp dport { 22, 443 } accept
  }
}
N
run "nft -c -f regeln.nft && echo 'Syntax ok (nur geprueft, nicht eingespielt)'"
sed 's/tcp dport/tcp dprot/' regeln.nft > regeln_defekt.nft
run "nft -c -f regeln_defekt.nft 2>&1 | head -3"
step "8. Beweissicherung und Pruefsummen (Reihenfolge der Fluechtigkeit)"
mkdir -p beweis
{ date -u +'Erfassung UTC: %F %T'; uname -a; echo; echo '--- Prozesse'; ps -eo pid,ppid,user,cmd --sort=pid | head -6; echo '--- Verbindungen'; ss -tn | head -3; } > beweis/fluechtig.txt
cp /etc/passwd beweis/passwd.kopie
(cd beweis && sha256sum * > ../beweis.sha256)
run "cat beweis.sha256 | cut -c1-72"
run "(cd beweis && sha256sum -c ../beweis.sha256 2>&1) | sed 's/^/ /'"
echo "manipuliert" >> beweis/passwd.kopie
run "(cd beweis && sha256sum -c ../beweis.sha256 2>&1) | grep -E 'FAILED|WARNING' | sed 's/^/ /'"
cat <<'T'
Reihenfolge der Fluechtigkeit (RFC 3227, Fachwissen): Register/Cache, Arbeitsspeicher, Netzwerkzustand, laufende Prozesse, Dateisysteme, Datentraeger, entfernte Protokolle, Archive. Erst fluechtige Daten sichern, dann das System anfassen; Original nie veraendern, mit Kopie arbeiten, Uebergabe protokollieren.
T
step "9. Windows-Haertung und Compliance (nicht ausgefuehrt)"
cat <<'T'
Windows-Gegenstuecke (Fachwissen, nicht ausgefuehrt):
  Microsoft Defender Antivirus/Firewall (Get-MpComputerStatus, Get-NetFirewallProfile), BitLocker (Get-BitLockerVolume, Wiederherstellungsschluessel getrennt sichern),
  AppLocker oder App Control for Business (WDAC) fuer Anwendungssteuerung, lokale Gruppenrichtlinien/GPO, Sicherheitsbaselines (Security Compliance Toolkit),
  UAC und lokale Administratoren minimieren (LAPS fuer lokale Admin-Passwoerter), Sicherheitsprotokoll mit Audit-Richtlinie.
Compliance-Rahmen: interne Richtlinie, CIS Benchmarks, BSI IT-Grundschutz (Kompendium), ISO/IEC 27001 Anhang A. Der Nachweis besteht aus Soll-Ist-Vergleich, Abweichungsliste mit Entscheidung (beheben/akzeptieren) und Datum.
T
