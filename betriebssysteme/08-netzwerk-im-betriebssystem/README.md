# 08 Netzwerk

Übung **08.1** (Priorität 2, Vertiefung, kann bei Zeitmangel entfallen). Geschätzte Zeit: 5 bis 6 Stunden (Schätzung; Lehrplan: 8 UE zu 45 Minuten = 6 Stunden).

> Skripte im Container ausgeführt (Ubuntu 24.04.5); kein Windows, Hyper-V-Labor nicht aufgebaut.

| Datei | Zweck |
|---|---|
| `08.1-netzwerk-im-betriebssystem.md` | Die Übung mit Aufgaben, Kontrollfragen und Musterlösung |
| `netzwerk.sh` | Modul 8: Netzwerkgrundlagen im Betriebssystem. Vier Namensräume (Client, zwei Router, Server): Sockets (strace), DHCP-Lease (dhclient + dnsmasq), Routen, DNS (Suchdomäne, hosts, Zeitüberschreitung), Host-Firewall (nftables, DROP gegen REJECT), Dienste, Mitschnitt, Störungen (MTU-Blackhole, TLS-Zertifikat, Paketverlust). IPv6 ist im Container nicht aktiv (nur Rechnung). |
| `beispiele/netzwerk.ausgabe.txt` | Echte Ausgabe des Laufs von `netzwerk` |
