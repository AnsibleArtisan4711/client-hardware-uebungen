#!/usr/bin/env bash
# Modul 3: Installation, Partitionierung und Dateisysteme. Installationsdateien prüfen, MBR und GPT, Layout-Planung, Btrfs-RAID1 und RAID-Parität, ext4/XFS/Btrfs/NTFS im Vergleich, fstab, Prüfung und Reparatur (alles mit Image-Dateien und Loop-Geräten).
# Benötigt: gdisk, util-linux, e2fsprogs, xfsprogs, btrfs-progs, ntfs-3g, dosfstools, cloud-init, dnsmasq, PyYAML, smartmontools.
. "$(dirname "$0")/../lab.sh"
lab_up
mnt() { mkdir -p "$W/m/$1"; mount "${@:2}" "$W/m/$1"; }
step "1. Installationswege: automatisierte Installation, Netzwerkstart, Image"
cat > user-data <<'Y'
#cloud-config
hostname: lab-server
users:
  - name: lab
    groups: [sudo]
    shell: /bin/bash
    lock_passwd: true
packages: [openssh-server]
runcmd:
  - [systemctl, enable, ssh]
Y
run "cloud-init schema --config-file user-data"
cat > pxe.conf <<Y
# PXE-Start: DHCP weist einen Startdateinamen zu, TFTP liefert die Datei
interface=lo
dhcp-range=192.168.77.100,192.168.77.150,12h
dhcp-boot=pxelinux.0
enable-tftp
tftp-root=$W/tftp
Y
mkdir -p tftp
run "dnsmasq --test -C pxe.conf"
cat > unattend.xml <<'Y'
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend">
  <settings pass="windowsPE"/>
  <settings pass="specialize"/>
  <settings pass="oobeSystem"/>
</unattend>
Y
run "python3 -c \"import xml.dom.minidom as m; d=m.parse('unattend.xml'); print('unattend.xml wohlgeformt; Konfigurationsphasen:', [e.getAttribute('pass') for e in d.getElementsByTagName('settings')])\""
echo "Hinweis: Das Gerüst von unattend.xml ist nur auf Wohlgeformtheit geprüft, nicht gegen das Windows-Schema und nicht in einer Windows-Installation."
step "2. MBR gegen GPT: dieselbe Platte, zwei Partitionstabellen"
truncate -s 64M mbr.img; truncate -s 64M gpt.img
printf 'label: dos\nstart=2048, size=40M, type=83\nstart=, size=10M, type=82\n' | sfdisk -q mbr.img
sgdisk -o -n1:2048:+40M -t1:8300 -n2:0:+10M -t2:8200 gpt.img >/dev/null
run "sfdisk -d mbr.img | grep -E 'label|start' | sed 's/^/MBR  /'"
run "sfdisk -d gpt.img | grep -E 'label|start' | sed 's/^/GPT  /'"
python3 - <<'P'
import struct
m = open('mbr.img', 'rb').read(512)
print('MBR: Signatur an Offset 510:', m[510:512].hex(), '| Partitionstyp-Byte 1. Eintrag:', hex(m[446 + 4]))
g = open('gpt.img', 'rb'); mb = g.read(512); h = g.read(512)
print('GPT: LBA 0 ist ein "Protective MBR": Typ', hex(mb[446 + 4]), '(0xEE), Signatur', mb[510:512].hex())
print('GPT: LBA 1 beginnt mit', h[:8].decode(), '; Anzahl Einträge', struct.unpack('<I', h[80:84])[0], '; Revision', h[8:12].hex())
g.seek(-512, 2); b = g.read(512); print('GPT: Sicherungs-Header am Plattenende beginnt mit', b[:8].decode())
print('MBR-Grenze: 2^32 Sektoren x 512 Byte =', 2**32 * 512 / 2**40, 'TiB;', 'mit 4096-Byte-Sektoren', 2**32 * 4096 / 2**40, 'TiB')
P
truncate -s 3T gross.img
echo "--- Versuch: Partition über 2 TiB in einer MBR-Tabelle, danach in einer GPT"
run "printf 'label: dos\\nstart=2048, size=2.5T\\n' | sfdisk gross.img 2>&1 | grep -iE 'error|fail|exceed|invalid|value|Created|partition' | head -3"
run "sgdisk -o -n1:2048:+2800G gross.img >/dev/null 2>&1; sgdisk -p gross.img | tail -2"
rm -f gross.img
step "3. Partitionierungsstrategie: Layout für eine 256-GB-Platte planen und anlegen"
truncate -s 256G plan.img
sgdisk -o -n1:0:+512M -t1:ef00 -c1:EFI -n2:0:+60G -t2:8304 -c2:system -n3:0:+8G -t3:8200 -c3:swap -n4:0:+1G -t4:2700 -c4:recovery -n5:0:0 -t5:8300 -c5:daten plan.img >/dev/null
run "sgdisk -p plan.img | tail -7"
rm -f plan.img
echo "Begründung: ESP für die Firmware (FAT), System getrennt von Daten (Neuinstallation ohne Datenverlust, getrennte Sicherung, volle Daten füllen das System nicht), Swap nach Speicherbedarf, Recovery-Partition am Plattenende (Windows legt sie nach dem System an; Typ-Codes sind die von sgdisk)."
step "4. Volumes und RAID: Btrfs-RAID1 über zwei Loop-Geräte, Ausfall eines Geräts, und Parität (Rechnung)"
truncate -s 256M r1.img r2.img
L1=$(losetup -f --show r1.img); L2=$(losetup -f --show r2.img)
mkfs.btrfs -q -f -d raid1 -m raid1 $L1 $L2
mnt r1 $L1
run "btrfs filesystem df $W/m/r1 | head -3"
head -c 20M /dev/urandom > $W/m/r1/nutzdaten.bin; sha256sum $W/m/r1/nutzdaten.bin | cut -c1-16 | sed 's/^/Prüfsumme vorher:  /'
umount $W/m/r1; losetup -d $L2
mnt r1 -o degraded $L1
run "btrfs filesystem show $W/m/r1 2>&1 | grep -iE 'missing|devid' | head -3"
sha256sum $W/m/r1/nutzdaten.bin | cut -c1-16 | sed 's/^/Prüfsumme nach Ausfall von Gerät 2 (degraded): /'
umount $W/m/r1; losetup -d $L1
python3 - <<'P'
import os
d = [os.urandom(8) for _ in range(3)]
par = bytes(a ^ b ^ c for a, b, c in zip(*d))
print('RAID-5-Prinzip: 3 Datenblöcke + Parität =', par.hex())
rest = [d[0], d[2]]
neu = bytes(a ^ b ^ c for a, b, c in zip(rest[0], rest[1], par))
print('Block 2 verloren, aus den übrigen und der Parität rekonstruiert:', neu == d[1])
P
echo "Nicht ausgeführt: LVM und mdadm (der Kernel dieses Containers hat weder Device-Mapper noch md, siehe befehle-nicht-bestaetigt.md); Storage Spaces unter Windows ebenfalls nicht."
step "5. Dateisysteme unter Linux: ext4, XFS, Btrfs mit Journal bzw. Snapshot"
for t in ext4 xfs btrfs; do truncate -s 300M fs-$t.img; done
mkfs.ext4 -q -L ext4lab fs-ext4.img; mkfs.xfs -q -L xfslab fs-xfs.img; mkfs.btrfs -q -L btrfslab fs-btrfs.img
for t in ext4 xfs btrfs; do mnt $t -o loop fs-$t.img; echo "Datei in $t" > $W/m/$t/a.txt; done
run "df -T $W/m/ext4 $W/m/xfs $W/m/btrfs | awk 'NR==1 || /os01/ {print \$2, \$3, \$7}' | sed 's#$W/m/##'"
run "dumpe2fs -h fs-ext4.img 2>/dev/null | grep -E 'Filesystem features|Journal (features|size)|Block size' | cut -c1-120"
run "xfs_info $W/m/xfs | grep -E 'log  |meta-data' | head -2 | cut -c1-110"
btrfs subvolume snapshot -r $W/m/btrfs $W/m/btrfs/snap1 >/dev/null
echo "geändert" > $W/m/btrfs/a.txt
run "echo \"aktuell: \$(cat $W/m/btrfs/a.txt)  |  Snapshot: \$(cat $W/m/btrfs/snap1/a.txt)\""
run "echo -n 'Schreiben in den Snapshot: '; echo x > $W/m/btrfs/snap1/neu.txt 2>&1"
step "6. Dateisysteme unter Windows: NTFS (echt über ntfs-3g), FAT32 (Rechnung), ReFS (nicht ausgeführt)"
truncate -s 64M ntfs.img; mkfs.ntfs -F -Q -L NTFSLAB ntfs.img >/dev/null 2>&1
mnt ntfs -t ntfs-3g -o loop,streams_interface=windows ntfs.img
echo "Hauptinhalt" > $W/m/ntfs/bericht.txt; echo "versteckter Inhalt" > "$W/m/ntfs/bericht.txt:notiz"
run "ls -l $W/m/ntfs/bericht.txt | awk '{print \"Dateigröße laut ls:\", \$5, \"Byte\"}'"
run "cat '$W/m/ntfs/bericht.txt:notiz'"
run "ls $W/m/ntfs"
umount $W/m/ntfs
python3 - <<'P'
print('FAT32: Dateigröße höchstens 2^32 - 1 =', 2**32 - 1, 'Byte (4 GiB minus 1 Byte)')
print('FAT32: Cluster-Nummern 28 Bit -> bei 32-KiB-Clustern höchstens', 2**28 * 32 / 2**20, 'GiB-Größenordnung (Fachwissen, nicht gemessen)')
P
echo "Nicht ausgeführt: ReFS, Quotas und Windows-ACLs (kein Windows); NTFS hier mit ntfs-3g (Treiber im Benutzerraum), nicht der Windows-Treiber."
step "7. Mounting: fstab prüfen, Mount-Optionen, Bind-Mount"
U1=$(blkid -s UUID -o value fs-ext4.img)
cat > fstab.test <<F
UUID=$U1  $W/m/ext4  ext4  defaults,noatime  0  2
LABEL=xfslab  $W/m/xfs  xfs  defaults  0  0
/dev/doesnotexist  $W/m/x  ext4  defaults  0  2
F
run "findmnt --verify --tab-file fstab.test 2>&1 | grep -vE '^$' | cut -c1-120 | head -8"
run "findmnt -no TARGET,FSTYPE,OPTIONS $W/m/ext4 | sed 's#$W/m/##' | cut -c1-90"
mount -o remount,ro $W/m/ext4
run "findmnt -no TARGET,FSTYPE,OPTIONS $W/m/ext4 | sed 's#$W/m/##' | cut -c1-90"
run "echo test > $W/m/ext4/neu.txt; echo \"Ende-Status: \$?\""
mkdir -p $W/m/bind; mount --bind $W/m/ext4 $W/m/bind
run "ls $W/m/bind"
umount $W/m/bind
step "8. Prüfung und Reparatur: Superblock beschädigen und mit dem Sicherungs-Superblock reparieren"
umount $W/m/ext4
run "e2fsck -fn fs-ext4.img | grep -E 'files'"
dd if=/dev/zero of=fs-ext4.img bs=1k seek=1 count=1 conv=notrunc 2>/dev/null
run "e2fsck -fn fs-ext4.img 2>&1 | head -3"
run "e2fsck -fy -b 32768 -B 4096 fs-ext4.img 2>&1 | grep -vE '^$' | tail -6"
run "e2fsck -fn fs-ext4.img | grep -E 'files'"
umount $W/m/xfs; run "xfs_repair -n fs-xfs.img 2>&1 | grep -iE 'phase [1-3]|no modify|bad' | head -4"
umount $W/m/btrfs; run "btrfs check fs-btrfs.img 2>&1 | head -3"
run "smartctl -i /dev/vda 2>&1 | grep -E 'vda'"
echo "Eine virtuelle Platte meldet keine SMART-Werte; auf echter Hardware zeigt 'smartctl -H' den Gesamtzustand und 'smartctl -A' die Attribute (Fachwissen, nicht ausgeführt)."
echo "chkdsk, Get-Volume und Repair-Volume (Windows) sind nicht ausgeführt."
