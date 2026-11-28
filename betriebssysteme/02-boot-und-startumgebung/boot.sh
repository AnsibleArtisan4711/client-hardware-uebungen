#!/usr/bin/env bash
# Modul 2: Hardwarebezug und Bootprozess. Eigener Bootsektor unter BIOS (SeaBIOS), UEFI-Start mit GPT, ESP und GRUB (OVMF), Secure-Boot-Ablehnung, Kernel-Start mit BusyBox-Init, Boot-Modi und Startfehler. Alles in QEMU mit Software-Emulation (ohne KVM).
# Benötigt: qemu-system-x86, ovmf, grub-efi-amd64-bin, grub-common, mtools, gdisk, nasm, busybox-static, ein Linux-Kernel (aus /boot oder per apt-get download).
. "$(dirname "$0")/../lab.sh"
lab_up
for t in qemu-system-x86_64 sgdisk mcopy mformat grub-mkstandalone nasm busybox cpio; do command -v $t >/dev/null || { echo "Werkzeug fehlt: $t"; exit 1; }; done
ser() { tr -d '\r' | sed -E 's/\x1b\[[0-9;?]*[a-zA-Z]//g; s/\x1bc//g; s/\[=3h//g' | grep -av '^\s*$'; }
step "1. Hardware, die das Betriebssystem sieht (Gast in einer virtuellen Maschine)"
run "lscpu | grep -E '^(Architecture|CPU\\(s\\)|Model name|Hypervisor vendor|Virtualization type)' | sed 's/  */ /g'"
run "lsblk -d -o NAME,SIZE,TYPE,ROTA 2>&1 | head -5"
run "echo \"Bussysteme im Kernel: \$(ls /sys/bus | tr '\\n' ' ')\""
cat <<'T'
Schnittstellen (Fachwissen, Nennwerte, nicht gemessen): SATA III 6 Gbit/s; NVMe über PCIe (je nach Generation und Lanes ein Vielfaches davon); USB je nach Version von 480 Mbit/s bis 10 Gbit/s und mehr.
T
step "2. BIOS: ein eigener Bootsektor (512 Byte, Signatur 55 AA) und eine leere Platte"
cat > boot.asm <<'A'
org 0x7C00
bits 16
start:  cli
        mov si, msg
.next:  lodsb
        test al, al
        jz .done
        mov dx, 0x3F8          ; serielle Schnittstelle COM1
        out dx, al
        jmp .next
.done:  hlt
        jmp .done
msg:    db 13, 10, "Bootsektor wurde vom BIOS geladen und laeuft (Adresse 0x7C00).", 13, 10, 0
times 510-($-$$) db 0
dw 0xAA55
A
nasm -f bin boot.asm -o boot.img && dd if=/dev/zero of=leer.img bs=512 count=2880 2>/dev/null
run "python3 -c \"d=open('boot.img','rb').read(); print('Größe', len(d), 'Byte; letzte zwei Byte:', d[510:512].hex(), '(Little-Endian-Wort 0xAA55)')\""
for img in boot.img leer.img; do
  echo "--- Start mit $img als erstem Laufwerk (SeaBIOS)"
  timeout 8 qemu-system-x86_64 -m 64 -accel tcg -nographic -no-reboot -boot order=a -drive file=$img,format=raw,if=floppy > bios_$img.log 2>&1
  ser < bios_$img.log | grep -aE 'SeaBIOS|Booting from|Boot failed|Bootsektor' | head -5
done
step "3. Kernel besorgen und Mini-Betriebssystem bauen (Initramfs mit BusyBox-Init)"
K=$(ls -1 /boot/vmlinuz-* 2>/dev/null | sort -V | tail -1)
if [ -z "$K" ]; then
  P=$(apt-cache depends linux-image-virtual | awk '/Depends:/ {print $2; exit}')
  mkdir -p kdl && (cd kdl && apt-get download "$P" >/dev/null 2>&1 && dpkg-deb -x "$P"_*.deb x) ; K=$(ls -1 kdl/x/boot/vmlinuz-* | head -1)
fi
echo "Kernel-Datei: $(basename $K) ($(du -h $K | cut -f1))"
mkdir -p ird/{bin,proc,sys,dev,etc/init.d,etc/rc.normal,etc/rc.rescue,home/lab,tmp,root,var/log}
cp "$(command -v busybox)" ird/bin/busybox
for a in sh mount ls cat ps dmesg uname poweroff echo sleep head grep wc su ip hostname syslogd logger id cut awk tail; do ln -sf busybox ird/bin/$a; done
ln -sf bin/busybox ird/init
cat > ird/etc/inittab <<'I'
::sysinit:/etc/init.d/rcS
::once:/etc/init.d/anmeldung
I
cat > ird/etc/init.d/rcS <<'I'
#!/bin/sh
mount -t proc proc /proc; mount -t sysfs sysfs /sys; mount -t devtmpfs devtmpfs /dev
t() { cut -d' ' -f1 /proc/uptime; }
echo "[rcS] Kernel-Kommandozeile: $(cat /proc/cmdline)"
MODE=normal
for a in $(cat /proc/cmdline); do case $a in lab.mode=*) MODE=${a#lab.mode=};; esac; done
echo "[rcS] Modus: $MODE (vergleichbar mit einem Runlevel bzw. einem systemd-Target)"
for s in /etc/rc.$MODE/S*; do echo "[rcS] $(t) s: starte $(basename $s)"; sh $s; done
echo "[rcS] fertig bei $(t) s"
I
echo 'hostname lab-gast; echo "      Hostname gesetzt: $(hostname)"' > ird/etc/rc.normal/S10hostname
echo 'ip link set lo up; echo "      Loopback: $(ip -o addr show lo | awk "{print \$4}" | head -1)"' > ird/etc/rc.normal/S20netz
echo 'syslogd -O /var/log/messages; sleep 1; logger -t lab "Protokolldienst laeuft"; echo "      Protokolldienst gestartet, Eintrag: $(tail -1 /var/log/messages | sed "s/^.* lab-gast //")"' > ird/etc/rc.normal/S30protokoll
echo 'hostname lab-rescue; echo "      Rettungsmodus: nur Hostname ($(hostname)); kein Netz, kein Protokolldienst"' > ird/etc/rc.rescue/S10hostname
printf 'root:x:0:0:root:/root:/bin/sh\nlab:x:1000:1000:lab:/home/lab:/bin/sh\n' > ird/etc/passwd
printf 'export PATH=/bin\necho "      /etc/profile geladen"\n' > ird/etc/profile
echo 'echo "      ~/.profile geladen (Benutzerprofil von $(id -un))"' > ird/home/lab/.profile
cat > ird/etc/init.d/anmeldung <<'I'
#!/bin/sh
echo "[anmeldung] Anmeldephase: Login-Shell für Benutzer lab"
su - lab -c 'echo "      Shell: $0, Benutzer: $(id -un), Home: $HOME"' 2>&1
echo "[anmeldung] Prozesse (die ersten vier; Namen in eckigen Klammern sind Kernel-Threads):"; ps | head -5 | cut -c1-60
echo "[anmeldung] Kernel-Marken aus dmesg:"; dmesg | grep -E 'Command line|Run /init' | cut -c1-120
poweroff -f
I
chmod +x ird/etc/init.d/* ird/etc/rc.*/S*
(cd ird && find . | cpio -o -H newc 2>/dev/null | gzip > ../initrd.gz)
echo "initrd.gz: $(du -h initrd.gz | cut -f1), enthält BusyBox ($(basename "$(command -v busybox)")) als PID 1 mit /etc/inittab, zwei Modi (normal, rescue) und einen Benutzer lab"
step "4. UEFI: GPT-Platte mit EFI-Systempartition (ESP), GRUB und Kernel"
truncate -s 128M disk.img
sgdisk -o -n1:2048:+100M -t1:ef00 -c1:ESP disk.img >/dev/null
run "sgdisk -p disk.img | tail -3"
OFF=$((2048*512))
mformat -i disk.img@@$OFF -F -v ESP :: && mmd -i disk.img@@$OFF ::/EFI ::/EFI/BOOT && mcopy -i disk.img@@$OFF "$K" ::/vmlinuz && mcopy -i disk.img@@$OFF initrd.gz ::/initrd.gz
cat > grub.cfg <<'G'
serial --unit=0 --speed=115200
terminal_input serial
terminal_output serial
set timeout=2
insmod part_gpt
insmod fat
search --no-floppy --file --set=esp /vmlinuz
menuentry 'Lab normal' {
  linux ($esp)/vmlinuz console=ttyS0 quiet loglevel=3 lab.mode=normal
  initrd ($esp)/initrd.gz
}
menuentry 'Lab rescue' {
  linux ($esp)/vmlinuz console=ttyS0 quiet loglevel=3 lab.mode=rescue
  initrd ($esp)/initrd.gz
}
G
grub-mkstandalone -O x86_64-efi -o BOOTX64.EFI "boot/grub/grub.cfg=grub.cfg" >/dev/null 2>&1
mcopy -i disk.img@@$OFF BOOTX64.EFI ::/EFI/BOOT/BOOTX64.EFI
run "mdir -i disk.img@@$OFF -/ -b :: | sort"
echo "--- grub.cfg (Menü und Startparameter)"; cat grub.cfg
OV=/usr/share/OVMF
cp $OV/OVMF_VARS_4M.fd vars.fd
timeout 90 qemu-system-x86_64 -machine q35 -m 512 -smp 2 -accel tcg -display none -serial file:uefi.log -no-reboot -drive if=pflash,format=raw,readonly=on,file=$OV/OVMF_CODE_4M.fd -drive if=pflash,format=raw,file=vars.fd -drive file=disk.img,format=raw,if=virtio >/dev/null 2>&1 &
for i in $(seq 1 40); do sleep 2; grep -aq 'Power down' uefi.log 2>/dev/null && break; done; pkill -x qemu-system-x86; wait 2>/dev/null
step "5. Startkette im Protokoll: Firmware, Bootloader, Kernel, Init, Anmeldung"
ser < uefi.log | grep -aE 'BdsDxe|GNU GRUB|\*Lab|Linux version|Command line|^\[rcS\]|^ +[A-Za-z~/]|^\[anmeldung\]|^ +[0-9]+ root|^PID|Run /init|Power down' | sed -E 's/\*Lab normal.*/Menüeintrag "Lab normal" markiert (Standard)/; s/^(.{110}).*/\1/' | grep -av 'Press enter'
step "6. Secure Boot: dieselbe Platte mit Secure-Boot-Firmware (Microsoft-Schlüssel) – GRUB ist nicht signiert"
cp $OV/OVMF_VARS_4M.ms.fd varsms.fd
timeout 60 qemu-system-x86_64 -machine q35,smm=on -global driver=cfi.pflash01,property=secure,value=on -m 512 -smp 2 -accel tcg -display none -serial file:sb.log -no-reboot -drive if=pflash,format=raw,readonly=on,file=$OV/OVMF_CODE_4M.secboot.fd -drive if=pflash,format=raw,file=varsms.fd -drive file=disk.img,format=raw,if=virtio >/dev/null 2>&1 &
for i in $(seq 1 25); do sleep 2; grep -aq 'Access Denied' sb.log 2>/dev/null && break; done; pkill -x qemu-system-x86; wait 2>/dev/null
ser < sb.log | grep -aE 'BdsDxe' | cut -c1-140
step "7. Vertrauenskette (Modell): Messwerte wie in einem TPM-Register (PCR) verketten"
KERN=$K python3 - <<'P'
import hashlib
def h(b): return hashlib.sha256(b).digest()
import os
komp = [('Firmware', b'ovmf-code'), ('Bootloader', open('BOOTX64.EFI', 'rb').read()), ('Kernel', open(os.environ['KERN'], 'rb').read()), ('Kommandozeile', b'lab.mode=normal')]
def kette(k):
    pcr = bytes(32)
    for n, d in k: pcr = h(pcr + h(d))
    return pcr.hex()
a = kette(komp); print('Endwert (unverändert):', a[:32] + '...')
komp[1] = ('Bootloader', komp[1][1] + b'\0')
b = kette(komp); print('Endwert (ein Byte mehr im Bootloader):', b[:32] + '...')
print('gleich:', a == b, '-> jede Änderung in einem Glied verändert den Endwert; ein TPM könnte den Wert gegen eine Vorgabe prüfen (Measured Boot).')
P
step "8. Boot-Modi und Startfehler (direkter Kernelstart ohne Bootloader)"
for m in rescue; do
  echo "--- Kernel-Parameter lab.mode=$m (vergleichbar mit systemd.unit=rescue.target oder einem Einzelbenutzer-Modus)"
  timeout 40 qemu-system-x86_64 -m 512 -smp 2 -accel tcg -nographic -no-reboot -kernel "$K" -initrd initrd.gz -append "console=ttyS0 quiet loglevel=3 lab.mode=$m" > $m.log 2>&1
  ser < $m.log | grep -aE '^\[rcS\]|^ {6}' | cut -c1-120
done
echo "--- Fehlerfall: falscher Name für das erste Programm (rdinit=/gibtsnicht)"
timeout 40 qemu-system-x86_64 -m 512 -smp 2 -accel tcg -nographic -no-reboot -kernel "$K" -initrd initrd.gz -append "console=ttyS0 loglevel=7 panic=1 rdinit=/gibtsnicht" > panik.log 2>&1
ser < panik.log | grep -ao 'Kernel panic[^[]*' | cut -c1-130
echo "Zeilen mit \"as init process\" im Protokoll: $(grep -ac 'as init process' panik.log)"
