#!/usr/bin/env bash
# Modul 5: Speicherverwaltung und I/O. Virtuelle Adressen und Seitentabelle (pagemap), Seitenfehler, Austauschverfahren (Belady), Heap/Stack/mmap, Seitencache und Write-Back, I/O-Pfade, Durchsatz/IOPS/Latenz, Analysewerkzeuge, Speicherleck und OOM in einer cgroup.
. "$(dirname "$0")/../lab.sh"
lab_up
step "1. Virtueller Speicher: dieselbe virtuelle Adresse in zwei Prozessen, verschiedene physische Seiten"
cat > vmem.py <<'P'
import ctypes, mmap, os, struct, sys
buf = mmap.mmap(-1, 4096); buf[0:8] = (b'Proz-' + sys.argv[1].encode()).ljust(8, b'.')
addr = ctypes.addressof(ctypes.c_char.from_buffer(buf))
with open('/proc/self/pagemap', 'rb') as f:
    f.seek(addr // 4096 * 8); e = struct.unpack('<Q', f.read(8))[0]
print('Prozess %s: virtuelle Adresse %s (Seite %d, Offset %d), Inhalt %r, physische Seitennummer (PFN) %d' % (sys.argv[1], hex(addr), addr // 4096, addr % 4096, bytes(buf[0:8]), e & ((1 << 55) - 1)))
P
run "setarch -R python3 vmem.py A"
run "setarch -R python3 vmem.py B"
echo "Gleiche virtuelle Adresse (ASLR für den Versuch abgeschaltet), aber verschiedener Inhalt und verschiedene PFN: Die Seitentabelle jedes Prozesses bildet die Adresse auf eine andere physische Seite ab. Seitengröße: $(getconf PAGESIZE) Byte."
run "grep -E '\\[(heap|stack|vdso)\\]' /proc/self/maps | awk '{print \$1, \$2, \$6}'"
step "2. Seitenfehler messen und Austauschverfahren vergleichen"
cat > faults.py <<'P'
import mmap, resource, time
def f(): r = resource.getrusage(resource.RUSAGE_SELF); return r.ru_minflt, r.ru_majflt
n = 100 * 1024 * 1024
m = mmap.mmap(-1, n); a = f(); t = time.time()
for i in range(0, n, 4096): m[i] = 1
b = f()
print('100 MiB anonymen Speicher beim ersten Schreiben berührt: %d kleine Seitenfehler (erwartet etwa %d, eine je 4-KiB-Seite), %.2f s' % (b[0] - a[0], n // 4096, time.time() - t))
t = time.time()
for i in range(0, n, 4096): m[i] = 2
c = f()
print('zweiter Durchlauf über dieselben Seiten: %d zusätzliche Seitenfehler, %.2f s' % (c[0] - b[0], time.time() - t))
P
python3 faults.py
python3 - <<'P'
def fifo(refs, n):
    fr, q, f = set(), [], 0
    for r in refs:
        if r not in fr:
            f += 1
            if len(fr) == n: fr.discard(q.pop(0))
            fr.add(r); q.append(r)
    return f
def lru(refs, n):
    fr, f = [], 0
    for r in refs:
        if r in fr: fr.remove(r)
        else:
            f += 1
            if len(fr) == n: fr.pop(0)
        fr.append(r)
    return f
def opt(refs, n):
    fr, f = [], 0
    for i, r in enumerate(refs):
        if r in fr: continue
        f += 1
        if len(fr) == n:
            nxt = [(refs[i + 1:].index(x) if x in refs[i + 1:] else 10**9) for x in fr]
            fr.pop(nxt.index(max(nxt)))
        fr.append(r)
    return f
refs = [1, 2, 3, 4, 1, 2, 5, 1, 2, 3, 4, 5]
print('Referenzfolge', refs)
print('Rahmen  FIFO  LRU  OPT (Seitenfehler)')
for n in (3, 4): print('%6d  %4d  %3d  %3d' % (n, fifo(refs, n), lru(refs, n), opt(refs, n)))
print('FIFO braucht mit mehr Rahmen MEHR Seitenfehler (Belady-Anomalie); LRU und OPT nicht.')
P
step "3. Swap: Auslagerung unter Speicherdruck (cgroup mit 80 MiB Grenze, 150 MiB Bedarf)"
dd if=/dev/zero of=swapdatei bs=1M count=256 2>/dev/null; chmod 600 swapdatei; mkswap -q swapdatei; swapon swapdatei
run "swapon --show --noheadings | awk '{print \$1, \$2, \$3}' | sed 's#$W/##'"
cat > alloc.py <<'P'
import sys, time
mb = int(sys.argv[1]); d = bytearray(mb * 1024 * 1024)
for i in range(0, len(d), 4096): d[i] = 1
time.sleep(0.5)
s = dict(l.split(':') for l in open('/proc/self/status') if l.startswith(('VmRSS', 'VmSwap')))
print('angefordert %d MiB; im RAM (VmRSS) %s, ausgelagert (VmSwap) %s' % (mb, s['VmRSS'].strip(), s['VmSwap'].strip()))
P
CG=/sys/fs/cgroup/memory/os01; mkdir -p $CG; echo 80M > $CG/memory.limit_in_bytes
run "bash -c 'echo \$\$ > $CG/cgroup.procs; exec python3 alloc.py 150'; echo \"Ende-Status: \$?\""
step "4. Ohne Swap: dieselbe Grenze führt zum OOM-Kill"
swapoff swapdatei
run "bash -c 'echo \$\$ > $CG/cgroup.procs; exec python3 alloc.py 150'; echo \"Ende-Status: \$? (137 = 128 + SIGKILL)\""
run "echo \"memory.failcnt (Grenze erreicht): \$(cat $CG/memory.failcnt) mal; Grenze: \$(cat $CG/memory.limit_in_bytes) Byte\""
run "dmesg 2>/dev/null | grep -iE 'out of memory|oom-kill' | tail -2 | sed -E 's/^\\[[ 0-9.]*\\] //' | cut -c1-130"
step "5. Adressraum eines Programms: Heap, mmap, Stack, gemeinsamer Speicher"
cat > raum.c <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <fcntl.h>
#include <unistd.h>
static void zeile(const char *n, void *p) {
    FILE *f = fopen("/proc/self/maps", "r"); char l[512], perm[8], name[256]; unsigned long a, b, x = (unsigned long)p;
    while (fgets(l, sizeof l, f)) {
        name[0] = 0;
        if (sscanf(l, "%lx-%lx %7s %*s %*s %*s %255s", &a, &b, perm, name) >= 3 && x >= a && x < b) {
            char *k = strrchr(name, '/'); printf("%-22s %p  Rechte %s  Bereich %s\n", n, p, perm, name[0] ? (name[0] == '[' ? name : (k ? k + 1 : name)) : "(anonym, per mmap)"); break; }
    }
    fclose(f);
}
int main(void) {
    int lokal = 1; char *klein = malloc(100), *gross = malloc(4 * 1024 * 1024); static int global = 2;
    int fd = shm_open("/os01demo", O_CREAT | O_RDWR, 0600); ftruncate(fd, 4096); char *shm = mmap(0, 4096, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    zeile("Code (main)", (void *)main); zeile("globale Variable", &global); zeile("malloc(100)", klein); zeile("malloc(4 MiB)", gross);
    zeile("lokale Variable", &lokal); zeile("gemeinsamer Speicher", shm);
    shm_unlink("/os01demo"); return 0;
}
C
gcc -w -o raum raum.c && env -u MALLOC_MMAP_THRESHOLD_ -u MALLOC_TRIM_THRESHOLD_ ./raum
echo "Fragmentierung (Rechnung): freier Speicher 40 MiB in vier Lücken zu je 10 MiB: eine Anforderung über 10 MiB scheitert trotz 40 MiB frei (externe Fragmentierung)."
step "6. Seitencache und Write-Back"
dd if=/dev/urandom of=testdatei bs=1M count=200 2>/dev/null; sync
cat > resident.c <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/mman.h>
#include <sys/stat.h>
int main(int c, char **v) {
    int fd = open(v[1], O_RDONLY); struct stat s; fstat(fd, &s);
    void *m = mmap(0, s.st_size, PROT_READ, MAP_SHARED, fd, 0); size_t np = (s.st_size + 4095) / 4096; unsigned char *vec = malloc(np);
    mincore(m, s.st_size, vec); size_t r = 0; for (size_t i = 0; i < np; i++) r += vec[i] & 1;
    printf("%s: %zu von %zu Seiten im Seitencache (%.0f %%)\n", v[1], r, np, 100.0 * r / np); return 0;
}
C
gcc -w -o resident resident.c
echo 3 > /proc/sys/vm/drop_caches
./resident testdatei
run "dd if=testdatei of=/dev/null bs=1M 2>&1 | tail -1 | sed 's/^.*copied, //'"
./resident testdatei
run "dd if=testdatei of=/dev/null bs=1M 2>&1 | tail -1 | sed 's/^.*copied, //'"
echo "(erste Zeile: kalt von der Platte, zweite: aus dem Seitencache; die Werte hängen vom Host ab)"
echo "--- Schreiben: gepuffert (Write-Back) gegen sofort auf die Platte (fsync)"
run "dd if=/dev/zero of=w1.bin bs=1M count=100 2>&1 | tail -1 | sed 's/^.*copied, //'"
run "grep -E '^(Dirty|Writeback):' /proc/meminfo | tr -s ' ' | tr '\\n' ' '; echo; sync"
run "dd if=/dev/zero of=w2.bin bs=1M count=100 conv=fsync 2>&1 | tail -1 | sed 's/^.*copied, //'"
run "echo \"vm.dirty_ratio=\$(cat /proc/sys/vm/dirty_ratio) %, vm.dirty_background_ratio=\$(cat /proc/sys/vm/dirty_background_ratio) %\""
step "7. I/O-Pfade und Metriken: Durchsatz, IOPS, Latenz"
cat > iops.c <<'C'
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <time.h>
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static int cmp(const void *a, const void *b) { double x = *(double *)a, y = *(double *)b; return (x > y) - (x < y); }
int main(int c, char **v) {
    int fd = open(v[1], O_RDONLY | O_DIRECT); off_t size = lseek(fd, 0, SEEK_END); void *buf; posix_memalign(&buf, 4096, 1 << 20);
    double t0 = now(); size_t tot = 0; for (off_t o = 0; o + (1 << 20) <= size; o += 1 << 20) tot += pread(fd, buf, 1 << 20, o);
    double dt = now() - t0; printf("sequenziell (1-MiB-Lesezugriffe, direkt): %.0f MiB/s\n", tot / 1048576.0 / dt);
    int n = 5000; double *lat = malloc(n * sizeof(double)); srand(1); t0 = now();
    for (int i = 0; i < n; i++) { off_t o = ((off_t)(rand() % (size / 4096))) * 4096; double a = now(); pread(fd, buf, 4096, o); lat[i] = (now() - a) * 1e6; }
    dt = now() - t0; qsort(lat, n, sizeof(double), cmp);
    printf("zufällig (4-KiB-Lesezugriffe, direkt, ein Auftrag zur Zeit): %.0f IOPS, Latenz Median %.0f us, 99. Perzentil %.0f us\n", n / dt, lat[n / 2], lat[(int)(n * 0.99)]);
    return 0;
}
C
gcc -w -O1 -o iops iops.c && ./iops testdatei
echo "Zusammenhang: IOPS ≈ 1 / Latenz bei einem Auftrag zur Zeit; Durchsatz ≈ IOPS × Blockgröße. Dieselben 200 MiB als Datei (Seitencache), roh vom Blockgerät und über das Netzwerk:"
run "dd if=testdatei of=/dev/null bs=1M iflag=direct 2>&1 | tail -1 | sed 's/^.*copied, /Datei, O_DIRECT:        /'"
LD=$(losetup -f --show testdatei)
run "dd if=$LD of=/dev/null bs=1M iflag=direct 2>&1 | tail -1 | sed 's/^.*copied, /Blockgerät (Loop-Gerät), O_DIRECT: /'"
losetup -d $LD
(python3 -m http.server 8099 --bind 127.0.0.1 >/dev/null 2>&1 &) ; sleep 1
run "curl -s -o /dev/null -w 'Netzwerk (Loopback, HTTP): %{speed_download} Byte/s\\n' http://127.0.0.1:8099/testdatei"
echo "Unterbrechungen (Interrupts) und Soft-Interrupts seit dem Start (Auszug):"
run "head -3 /proc/interrupts | cut -c1-70; grep -E '^ *(NET_RX|BLOCK|TIMER):' /proc/softirqs | cut -c1-50"
step "8. Analysewerkzeuge: vmstat, free, iostat unter Last, Leckerkennung"
(dd if=/dev/zero of=last.bin bs=1M count=400 oflag=direct 2>/dev/null &)
run "vmstat 1 3 | cut -c1-90"
run "iostat -dx vda 1 2 | grep -E 'Device|vda' | cut -c1-110"
run "free -m"
cat > leck.py <<'P'
import time
daten = []
while True:
    daten.append(bytearray(2 * 1024 * 1024)); time.sleep(0.25)
P
python3 leck.py & LK=$!
echo "Speicherleck-Verdacht: VmRSS eines Prozesses jede Sekunde"
for i in 1 2 3 4; do sleep 1; echo "  t=${i}s VmRSS=$(awk '/VmRSS/ {print $2}' /proc/$LK/status) kB"; done
kill $LK; wait $LK 2>/dev/null
echo "Zuwachs je Sekunde annähernd konstant und ohne Rückgang = Hinweis auf ein Leck (bei Wachstum nur bis zu einer Obergrenze eher Cache)."
echo "Windows (nicht ausgeführt, Fachwissen): perfmon-Zähler z. B. \\Memory\\Available MBytes, \\Memory\\Pages/sec, \\PhysicalDisk(_Total)\\Avg. Disk sec/Read, \\Process(*)\\Private Bytes."
