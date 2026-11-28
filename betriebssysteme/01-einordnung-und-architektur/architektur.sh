#!/usr/bin/env bash
# Modul 1: Einordnung und Architektur. Kernel und User-Space, Systemaufrufe (strace), Kosten von Funktionsaufruf, Systemaufruf und Nachrichtenaustausch, interaktive und nicht interaktive Shell, Mehrbenutzer-Isolierung und Namensräume als OS-Virtualisierung.
. "$(dirname "$0")/../lab.sh"
lab_up
step "1. Das System stellt sich vor (Betriebssystemfamilie, Kernel, Hardware)"
run "uname -srm"
run "grep -E '^(PRETTY_NAME|ID)=' /etc/os-release"
run "echo \"CPUs: \$(nproc), RAM: \$(awk '/MemTotal/ {printf \"%d MiB\", \$2/1024}' /proc/meminfo)\""
step "2. Kernel und User-Space: ein Programm greift auf eine Kerneladresse zu"
cat > kern.c <<'C'
#include <stdio.h>
int main(void) {
    volatile char *p = (char *)0xffff800000000000UL;   /* Adresse im Kernel-Bereich */
    printf("Lese Adresse %p ...\n", (void *)p); fflush(stdout);
    printf("Wert: %d\n", *p);
    return 0;
}
C
gcc -w -O0 -o kern kern.c && bash -c './kern; echo "Ende-Status: $? (128 + Signal; 139 = SIGSEGV)"' 2>&1 | sed -E 's/line 1: +[0-9]+/line 1: <PID>/'
step "3. Systemaufrufe sichtbar machen: was ruft 'cat' beim Kernel auf?"
echo "hallo-os" > datei.txt
run "strace -f -e trace=openat,read,write,close cat datei.txt 2>&1 >/dev/null | grep -E 'datei.txt|hallo-os' | cut -c1-110"
step "4. Zusammenfassung: wie viele Systemaufrufe braucht 'ls /'?"
run "strace -c -f ls / 2>&1 >/dev/null | head -8"
step "5. Systemaufruf-Nummern (x86-64) und die Windows-Entsprechung (Fachwissen)"
run "grep -E '#define __NR_(read|write|open|close|getpid|fork|execve|exit) ' /usr/include/x86_64-linux-gnu/asm/unistd_64.h"
echo "Windows (Fachwissen, nicht ausgeführt): CreateFile ~ open, ReadFile ~ read, WriteFile ~ write, CloseHandle ~ close, CreateProcess ~ fork+execve; Zugang über ntdll.dll, die Nummern ändern sich zwischen Versionen."
step "6. Kosten: Funktionsaufruf, Systemaufruf, Nachrichtenaustausch zwischen zwei Prozessen (Pipe)"
cat > kosten.c <<'C'
#include <stdio.h>
#include <time.h>
#include <unistd.h>
#include <sys/syscall.h>
#include <sys/wait.h>
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
__attribute__((noinline)) int f(int x) { asm volatile(""); return x + 1; }
int main(void) {
    int N = 200000; double t0; volatile int s = 0;
    t0 = now(); for (int i = 0; i < N; i++) s = f(s); double t_f = (now() - t0) / N;
    t0 = now(); for (int i = 0; i < N; i++) syscall(SYS_getppid); double t_s = (now() - t0) / N;
    int a[2], b[2]; pipe(a); pipe(b);
    if (fork() == 0) { char c; close(a[1]); close(b[0]); while (read(a[0], &c, 1) == 1) write(b[1], &c, 1); _exit(0); }
    char c = 'x'; int M = 20000;
    t0 = now(); for (int i = 0; i < M; i++) { write(a[1], &c, 1); read(b[0], &c, 1); } double t_p = (now() - t0) / M;
    close(a[1]); wait(NULL);
    printf("Funktionsaufruf:        %9.1f ns\n", t_f * 1e9);
    printf("Systemaufruf (getppid): %9.1f ns\n", t_s * 1e9);
    printf("Pipe hin und zurueck:   %9.1f ns\n", t_p * 1e9);
    printf("Verhaeltnis Systemaufruf/Funktion: %.0f, Pipe/Systemaufruf: %.0f\n", t_s / t_f, t_p / t_s);
    return 0;
}
C
gcc -w -O1 -o kosten kosten.c && ./kosten
echo "Lesart: Wer einen Treiber als eigenen Prozess (Microkernel-Idee) statt als Kernelcode (monolithisch) betreibt, ersetzt Funktionsaufrufe durch Nachrichten; die Messung zeigt die Größenordnung dieser Kosten. Die Zahlen schwanken je Lauf und Hardware."
run "echo \"Einträge unter /sys/module (eingebaute und geladene Kernelteile): \$(ls /sys/module | wc -l); ladbare Module: \$([ -e /proc/modules ] && wc -l < /proc/modules || echo 'nicht unterstützt (Kernel ohne /proc/modules)')\""
step "7. Shell, GUI und Dienste: interaktiv oder nicht interaktiv, mit oder ohne Terminal"
run "bash -c 'echo \"nicht interaktiv: Flags=[\$-]\"; [ -t 0 ] && echo \"stdin ist ein Terminal\" || echo \"stdin ist kein Terminal\"'"
run "bash -i -c 'echo \"interaktiv: Flags=[\$-]\"' 2>/dev/null"
run "script -qec 'ps -o tty=,comm= -p \$\$' /dev/null | tr -d '\\r'"
setsid sleep 30 </dev/null >/dev/null 2>&1 & D=$!
sleep 0.3; echo "\$ ps -o tty=,stat=,comm= -p <PID des abgekoppelten Prozesses>"; ps -o tty=,stat=,comm= -p $D
kill $D 2>/dev/null; wait $D 2>/dev/null
step "8. Mehrbenutzer und Mehrtasking: zwei Konten, getrennte Prozesse"
setpriv --reuid=2001 --regid=2001 --clear-groups sleep 20 & disown
setpriv --reuid=2002 --regid=2002 --clear-groups sleep 20 & disown
sleep 0.5
run "ps -o pid=,uid=,comm= -C sleep | sort -k2"
U1=$(pgrep -u 2001 sleep | head -1)
run "setpriv --reuid=2002 --regid=2002 --clear-groups kill -9 $U1; echo \"Ende-Status: \$?\""
run "kill -9 $U1; echo \"Ende-Status als root: \$?\""
pkill -x sleep; sleep 0.3
step "9. Virtualisierung auf OS-Ebene: neue Namensräume (Container-Prinzip), gleicher Kernel"
run "unshare --pid --fork --mount-proc --uts bash -c 'hostname lab-gast; echo \"im Namensraum: Hostname=\$(hostname), PIDs sichtbar: \$(ps -e --no-headers | wc -l), PID der Shell: \$\$\"'"
run "echo \"auf dem Host:    Hostname=\$(hostname), PIDs sichtbar: \$(ps -e --no-headers | wc -l)\""
run "echo \"Kernel im Namensraum und auf dem Host: \$(unshare --uts uname -r) und \$(uname -r)\""
run "ls -l /proc/self/ns | awk 'NR>1 {print \$9, \$10, \$11}' | head -8"
echo "Ein Container ist ein Prozess mit eigenen Namensräumen und Ressourcengrenzen (cgroups) auf dem Kernel des Hosts. Eine VM hat einen eigenen Kernel (siehe Modul 2, Schritt 7)."
