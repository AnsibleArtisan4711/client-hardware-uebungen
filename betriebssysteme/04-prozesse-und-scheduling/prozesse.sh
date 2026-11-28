#!/usr/bin/env bash
# Modul 4: Prozesse, Threads und CPU-Scheduling. Zustände und Lebenszyklus, Threads, nice-Wirkung (gemessen), Kontextwechsel (gemessen), Race Condition, Mutex und Deadlock, Prozesswerkzeuge, Fehlerbilder (Busy Loop, Blockade, Zombie, angehalten).
. "$(dirname "$0")/../lab.sh"
lab_up
cpu_ticks() { awk '{print $14 + $15}' /proc/$1/stat; }
step "1. Prozessmodell und Lebenszyklus: fork, exec, Zustände"
cat > leben.py <<'P'
import os, time
pid = os.fork()
if pid == 0:
    print('Kind  : PID %d, Elternprozess %d' % (os.getpid(), os.getppid()), flush=True)
    os.execvp('sleep', ['sleep', '1'])
else:
    print('Eltern: PID %d hat Kind %d erzeugt; Kind ruft exec auf (gleiche PID, neues Programm)' % (os.getpid(), pid), flush=True)
    time.sleep(0.3)
    print('Programm des Kindes jetzt:', open('/proc/%d/comm' % pid).read().strip(), '| Zustand:', [l.split()[1] for l in open('/proc/%d/status' % pid) if l.startswith('State')][0], flush=True)
    os.waitpid(pid, 0); print('Eltern: Kind beendet und mit wait() abgeholt', flush=True)
P
run "python3 leben.py"
echo "--- Zustände nacheinander erzeugen und aus /proc lesen"
st() { awk '/^State/ {print $2, $3}' /proc/$1/status; }
sleep 30 & S=$!; sleep 0.2; echo "Prozess schläft (sleep):      $(st $S)"
kill -STOP $S; sleep 0.2; echo "nach kill -STOP:              $(st $S)"
kill -CONT $S; sleep 0.2; echo "nach kill -CONT:              $(st $S)"
python3 -c "
import os, time
if os.fork() == 0: os._exit(0)
time.sleep(1.5)" & PP=$!; sleep 0.5
Z=$(ps -o pid=,stat= --ppid $PP | awk '$2 ~ /Z/ {print $1}'); echo "Kind beendet, Eltern ruft wait() nicht auf: $(st $Z)"
kill $S; wait $S 2>/dev/null; wait $PP 2>/dev/null
step "2. Threads: ein Prozess, mehrere Ausführungsstränge mit gemeinsamem Speicher"
cat > threads.c <<'C'
#include <pthread.h>
#include <stdio.h>
#include <unistd.h>
#include <sys/syscall.h>
int gemeinsam = 0;
void *arbeit(void *a) { gemeinsam += 1; printf("  Thread %ld: PID %d, TID %ld, gemeinsame Variable jetzt %d\n", (long)a, getpid(), (long)syscall(SYS_gettid), gemeinsam); sleep(2); return 0; }
int main(void) {
    pthread_t t[3];
    setvbuf(stdout, NULL, _IONBF, 0);
    for (long i = 0; i < 3; i++) { pthread_create(&t[i], 0, arbeit, (void *)i); usleep(100000); }
    char cmd[100]; snprintf(cmd, sizeof cmd, "grep -E '^(Name|Threads)' /proc/%d/status | tr '\\n' ' '; echo", getpid()); system(cmd);
    snprintf(cmd, sizeof cmd, "ps -L -o pid,lwp,nlwp,stat,comm -p %d", getpid()); system(cmd);
    for (int i = 0; i < 3; i++) pthread_join(t[i], 0);
    printf("Hauptthread: gemeinsame Variable = %d (alle Threads schrieben in denselben Speicher)\n", gemeinsam);
    return 0;
}
C
gcc -w -pthread -o threads threads.c && ./threads
step "3. Scheduling: zwei rechenintensive Prozesse auf EINER CPU, nice 0 gegen nice 10 (4 Sekunden)"
cat > hog.c <<'C'
int main(void) { volatile unsigned long x = 0; for (;;) x++; }
C
gcc -O0 -o hog hog.c
taskset -c 0 nice -n 0 ./hog & A=$!
taskset -c 0 nice -n 10 ./hog & B=$!
sleep 4
TA=$(cpu_ticks $A); TB=$(cpu_ticks $B)
echo "CPU-Zeit nice  0: $TA Ticks, nice 10: $TB Ticks; Anteil nice 0: $(( 100 * TA / (TA + TB) )) %"
echo "$(awk '/ctxt_switches/ {printf "%s %s; ", $1, $2}' /proc/$A/status)(nice 0)"
echo "$(awk '/ctxt_switches/ {printf "%s %s; ", $1, $2}' /proc/$B/status)(nice 10)"
kill $A $B; wait $A $B 2>/dev/null
run "echo \"Scheduling-Richtlinie dieser Shell: \$(chrt -p \$\$ | head -1 | sed 's/.*: //'); Priorität-Bereiche SCHED_OTHER/FIFO: \$(chrt -m | sed -n '1p;2p' | tr '\\n' ' ')\""
step "4. Kontextwechsel messen: Pipe-Ping-Pong auf derselben CPU gegen zwei CPUs"
cat > pingpong.c <<'C'
#define _GNU_SOURCE
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>
#include <sys/wait.h>
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static void pin(int cpu) { cpu_set_t s; CPU_ZERO(&s); CPU_SET(cpu, &s); sched_setaffinity(0, sizeof s, &s); }
int main(int argc, char **argv) {
    int c1 = atoi(argv[1]), c2 = atoi(argv[2]), a[2], b[2], N = 50000; char c = 'x';
    pipe(a); pipe(b);
    if (fork() == 0) { pin(c2); close(a[1]); close(b[0]); while (read(a[0], &c, 1) == 1) write(b[1], &c, 1); _exit(0); }
    pin(c1); double t0 = now();
    for (int i = 0; i < N; i++) { write(a[1], &c, 1); read(b[0], &c, 1); }
    double dt = (now() - t0) / N; close(a[1]); wait(NULL);
    printf("CPU %d <-> CPU %d: %.1f us pro Hin-und-zurueck (jeweils zwei Kontextwechsel/Aufweckungen)\n", c1, c2, dt * 1e6);
    return 0;
}
C
gcc -w -O1 -o pingpong pingpong.c
./pingpong 0 0; ./pingpong 0 1
echo "Lesart: Auf derselben CPU schaltet der Kernel bei jedem Schritt direkt zwischen den beiden Prozessen um (zwei Wechsel pro Hin-und-zurueck, hier etwa 1 us je Wechsel einschließlich der Systemaufrufe). Über zwei CPUs muss der schlafende Partner per Interprozessor-Interrupt geweckt werden; das ist in einer virtuellen Maschine deutlich teurer. Die Zahlen schwanken je Lauf und Hardware."
step "5. Synchronisation: Race Condition, Mutex, Deadlock"
cat > sync.c <<'C'
#define _GNU_SOURCE
#include <pthread.h>
#include <stdio.h>
#include <time.h>
#include <errno.h>
#include <unistd.h>
#define N 2000000
volatile long z_roh = 0, z_mutex = 0;
pthread_mutex_t m = PTHREAD_MUTEX_INITIALIZER, A = PTHREAD_MUTEX_INITIALIZER, B = PTHREAD_MUTEX_INITIALIZER;
void *roh(void *p) { for (int i = 0; i < N; i++) z_roh++; return 0; }
void *mit(void *p) { for (int i = 0; i < N; i++) { pthread_mutex_lock(&m); z_mutex++; pthread_mutex_unlock(&m); } return 0; }
void *t1(void *p) { pthread_mutex_lock(&A); usleep(200000); struct timespec t; clock_gettime(CLOCK_REALTIME, &t); t.tv_sec += 1;
    if (pthread_mutex_timedlock(&B, &t) == ETIMEDOUT) printf("  Thread 1 hält A und wartet seit 1 s auf B: Verklemmung (Deadlock)\n"); else pthread_mutex_unlock(&B); pthread_mutex_unlock(&A); return 0; }
void *t2(void *p) { pthread_mutex_lock(&B); usleep(200000); struct timespec t; clock_gettime(CLOCK_REALTIME, &t); t.tv_sec += 1;
    if (pthread_mutex_timedlock(&A, &t) == ETIMEDOUT) printf("  Thread 2 hält B und wartet seit 1 s auf A: Verklemmung (Deadlock)\n"); else pthread_mutex_unlock(&A); pthread_mutex_unlock(&B); return 0; }
int main(void) {
    pthread_t a, b;
    pthread_create(&a, 0, roh, 0); pthread_create(&b, 0, roh, 0); pthread_join(a, 0); pthread_join(b, 0);
    printf("ohne Schutz: erwartet %d, erhalten %ld (verlorene Zählungen: %ld)\n", 2 * N, z_roh, 2 * N - z_roh);
    pthread_create(&a, 0, mit, 0); pthread_create(&b, 0, mit, 0); pthread_join(a, 0); pthread_join(b, 0);
    printf("mit Mutex:   erwartet %d, erhalten %ld\n", 2 * N, z_mutex);
    printf("Deadlock-Versuch (Sperren in entgegengesetzter Reihenfolge):\n");
    pthread_create(&a, 0, t1, 0); pthread_create(&b, 0, t2, 0); pthread_join(a, 0); pthread_join(b, 0);
    printf("Abhilfe: Sperren immer in derselben Reihenfolge anfordern (A vor B) oder mit Zeitgrenze arbeiten.\n");
    return 0;
}
C
gcc -w -O1 -pthread -o sync sync.c && ./sync
step "6. Prozesswerkzeuge unter Linux: ps, top, nice/renice, kill"
./hog & H1=$!; nice -n 5 ./hog & H2=$!
sleep 1
run "ps -o pid,ni,pcpu,stat,comm --sort=-pcpu -p $H1,$H2"
run "renice -n 15 -p $H2 | sed 's/^/  /'"
run "top -b -n1 -p $H1,$H2 | sed -n '7,10p' | cut -c1-80"
run "kill -TERM $H1; sleep 0.3; ps -o pid,stat,comm -p $H1 | tail -n +2 | sed 's/^/Zustand nach TERM: /'; echo \"(leer = Prozess beendet)\""
kill -9 $H2; wait 2>/dev/null
run "for s in HUP INT KILL TERM CONT STOP; do echo -n \"\$s=\$(kill -l \$s) \"; done; echo"
step "7. Prozesswerkzeuge unter Windows (nicht ausgeführt)"
cat <<'T'
Task-Manager (Strg+Umschalt+Esc): Prozesse, Leistung, Details (Priorität ändern per Rechtsklick), Dienste.
Ressourcenmonitor (resmon): CPU, Arbeitsspeicher, Datenträger, Netzwerk je Prozess.
Process Explorer (Sysinternals): Prozessbaum, Handles und DLLs, Threads.
PowerShell (nicht ausgeführt): Get-Process | Sort-Object CPU -Descending | Select-Object -First 5
Prioritätsklassen (Fachwissen): Idle, BelowNormal, Normal, AboveNormal, High, RealTime; Änderung: (Get-Process -Id <PID>).PriorityClass = 'BelowNormal'
T
step "8. Fehlerbilder: Busy Loop, Blockade, Zombie, angehalten (Klassifikation aus /proc)"
./hog & BL=$!
(sleep 100 | cat) & sleep 0.2; BLK=$(pgrep -x cat | head -1)
sleep 30 & SP=$!; kill -STOP $SP
python3 -c "
import os, time
if os.fork() == 0: os._exit(0)
time.sleep(8)" & PP=$!; sleep 0.5; ZB=$(ps -o pid=,stat= --ppid $PP | awk '$2 ~ /Z/ {print $1}')
sleep 1
printf '%-16s %-6s %-8s %-6s %s\n' Fehlerbild PID ZUSTAND CPU% WCHAN
for x in "Busy-Loop:$BL" "Blockiert-lesen:$BLK" "Angehalten:$SP" "Zombie:$ZB"; do n=${x%%:*}; p=${x##*:}; ps -o pid=,stat=,pcpu=,wchan:18= -p $p | awk -v n=$n '{printf "%-16s %-6s %-8s %-6s %s\n", n, $1, $2, $3, $4}'; done
echo "--- Wohin schaut der blockierte Prozess? (strace -p für 1 Sekunde)"
run "timeout 1 strace -p $BLK 2>&1 | head -3"
echo "--- Gegenmaßnahmen: Busy-Loop mit SIGTERM beenden; Angehaltenen mit SIGCONT fortsetzen; Zombie verschwindet erst, wenn der Elternprozess wait() aufruft oder endet"
kill $BL; kill -CONT $SP; kill $SP; kill $PP; kill $BLK 2>/dev/null; pkill -x sleep; wait 2>/dev/null
echo "Prozessliste nach dem Aufräumen: $(pgrep -c -x hog) hog-Prozesse übrig"
