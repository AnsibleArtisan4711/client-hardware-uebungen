# Anmerkungen zum Lehrplan A01

Beim Ausarbeiten und Testen aufgefallene Punkte. Der Lehrplan folgt dem Excel-Lehrplan; Rahmen (Module, Prioritäten, UE je Modul) sind **nicht** verändert, nur die Einheitenstunden einiger Module (siehe unten).

| Nr. | Modul | Befund | Vorschlag |
|---|---|---|---|
| 1 | alle | **Ausführung:** Die Skripte liefen im Cloud-Container (Ubuntu 24.04.5, root, ohne systemd als Init, ohne KVM, ohne Device-Mapper, ohne IPv6), nicht in Hyper-V-VMs und **nicht unter Windows**. Windows-Inhalte sind Fachwissen und nicht bestätigt. | Labor aufbauen, Windows-Teile in der VM prüfen. |
| 2 | alle | **Stunden:** Das Excel-Blatt „Lehrplan in Modulen“ summiert sich auf 106 UE, das Blatt „Lehrplan in Details“ listet 96 Einheiten. Die „h“-Angaben sind hier als Unterrichtseinheiten zu 45 Minuten gelesen (106 UE = 79,5 Zeitstunden). Bei den Modulen 3, 9, 10, 11 und 12 steht im Excel 1,2 h je Einheit (Summe 9,6) bei 10 UE im Modul; sie sind auf 1,25 UE je Einheit angehoben, damit die Summe stimmt. Die Modulsummen (8, 8, 10, 8, 8, 8, 8, 8, 10, 10, 10, 10) sind unverändert. | Entscheiden, ob die Einheiten im Excel angepasst werden. |
| 3 | alle | **Quellen:** Es wurde keine externe Quelle gelesen. Der Lehrplan folgt dem Excel; Herstellerfristen (Support-Enden) und Normenstände (CIS, BSI, ISO) werden nicht genannt, weil sie nicht geprüft wurden. | Vor Nutzung im Unterricht aktuelle Herstellerseiten lesen. |
| 4 | alle | **Prioritäten:** Unverändert aus dem Excel: Priorität 1 sind die Module 1 bis 6, 9, 10 und 12 (80 UE), Priorität 2 sind 7, 8 und 11 (26 UE). Es gibt keine Priorität 3. | – |
| 5 | alle | **Schreibweise:** Die Umlaute im Excel waren teils als ae/oe/ue geschrieben; sie sind im Lehrplan normalisiert, sonst unverändert. | – |
| 6 | 02 | **Bootprozess:** Der Lauf nutzt ein Mini-System mit BusyBox-Init in QEMU ohne KVM; Windows-Start, Windows Boot Manager und TPM-Messung sind nicht gezeigt (Modell in Schritt 7). Der Kernel (Ubuntu `linux-image-6.8.0-151-generic`) wird beim ersten Lauf per `apt-get download` geholt. | Auf einer Windows-VM Startpfad und Secure Boot prüfen. |
| 7 | 03 | **LVM, mdadm, ReFS, VFAT/NTFS im Kernel:** nicht ausgeführt; der Container-Kernel hat weder Device-Mapper noch md noch VFAT/NTFS-Treiber. NTFS lief über ntfs-3g, FAT über mtools. | Auf einem System mit diesen Treibern wiederholen. |
| 8 | 05 | **Speichergrenze:** Der Swap- und OOM-Versuch nutzt cgroup v1 des Containers; auf Systemen mit cgroup v2 (`memory.max`, `memory.swap.max`) weichen die Pfade ab. | Pfade auf dem Zielsystem anpassen. |
| 9 | 06 | **Passwortrichtlinie:** Die Aussage, feste Wechselintervalle erzeugten schwache Muster, ist Fachwissen und nicht mit einer Quelle belegt. | Aktuelle Empfehlung (z. B. NIST, BSI) nachlesen und zitieren. |
| 10 | 08 | **IPv6 und Paketverlust:** IPv6 ist im Container nicht aktiv (nur Rechnung). Paketverlust per nftables `numgen random` trifft ICMP in beide Richtungen; erwartet 36 %, gemessen schwankt (30 bis 45 % in Läufen). | IPv6 und `tc netem` auf einem anderen System prüfen. |
| 11 | 10 | **Hardening-Werte:** Die Soll-Werte in `check.sh` und `sysctl_soll.txt` sind Beispiele und stammen nicht aus einer Benchmark; die FAIL-Zeilen betreffen die Container-VM. | Soll-Werte aus einer benannten Baseline mit Version übernehmen. |
| 12 | 12 | **Lifecycle:** Es werden keine Support-Enden genannt. Modul 12 nennt die Methode; die Tabelle füllst du aus den Herstellerseiten mit Abrufdatum. | Daten eintragen und Datum notieren. |
