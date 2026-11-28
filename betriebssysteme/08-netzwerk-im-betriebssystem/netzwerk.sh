#!/usr/bin/env bash
# Modul 8: Netzwerkgrundlagen im Betriebssystem. Vier Namensräume (Client, zwei Router, Server): Sockets (strace), DHCP-Lease (dhclient + dnsmasq), Routen, DNS (Suchdomäne, hosts, Zeitüberschreitung), Host-Firewall (nftables, DROP gegen REJECT), Dienste, Mitschnitt, Störungen (MTU-Blackhole, TLS-Zertifikat, Paketverlust). IPv6 ist im Container nicht aktiv (nur Rechnung).
. "$(dirname "$0")/../lab.sh"
lab_up
export NO_PROXY="*" no_proxy="*"; unset HTTP_PROXY HTTPS_PROXY http_proxy https_proxy ALL_PROXY all_proxy
ns_up() { for n in "$@"; do ip netns add "$n"; ip -n "$n" link set lo up; done; }
link() { ip link add "$2" type veth peer name "$4"; ip link set "$2" netns "$1"; ip link set "$4" netns "$3"; ip -n "$1" link set "$2" up; ip -n "$3" link set "$4" up; }
ns_up osc osr osx oss
link osc c0 osr r0; link osr r1 osx x1; link osx x2 oss s0
ip -n osr addr add 10.20.1.1/24 dev r0; ip -n osr addr add 10.20.9.1/24 dev r1; ip -n osx addr add 10.20.9.2/24 dev x1; ip -n osx addr add 10.20.2.1/24 dev x2; ip -n oss addr add 10.20.2.10/24 dev s0
ip -n osr route add 10.20.2.0/24 via 10.20.9.2; ip -n osx route add 10.20.1.0/24 via 10.20.9.1; ip -n oss route add default via 10.20.2.1
for n in osr osx; do ip netns exec $n sysctl -qw net.ipv4.ip_forward=1; done
ip -n osr link set r1 mtu 1400; ip -n osx link set x1 mtu 1400
IN() { local n=$1; shift; ip netns exec $n "$@"; }
export W; export -f IN
waitport() { for _ in $(seq 40); do IN "$1" ss -tlnH | grep -q ":$2 " && return 0; sleep 0.25; done; echo "WARNUNG: Port $2 in $1 nicht erreichbar"; }
step "1. Der Netzwerkstack: Sockets sind die Schnittstelle zwischen Anwendung und Kernel"
cat > sock.py <<'P'
import socket
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind(('127.0.0.1', 7070)); s.listen(1)
c = socket.socket(); c.connect(('127.0.0.1', 7070)); k, a = s.accept(); c.sendall(b'hallo'); print('empfangen:', k.recv(10), 'von', a)
P
run "strace -f -e trace=network python3 sock.py 2>&1 | grep -E 'socket\\(AF_INET|bind|listen|connect\\(3|accept|sendto|recvfrom|empfangen' | sed -E 's/, \\{sa_family=AF_INET, sin_port=htons\\(([0-9]+)\\), sin_addr=inet_addr\\(\"([0-9.]+)\"\\)\\}, 16\\)/ -> \\2:\\1/; s/^\\[pid +[0-9]+\\] //' | cut -c1-110"
cat <<'T'
Zuordnung (Fachwissen): Anwendung = HTTP/SSH/DNS-Client; Transportschicht im Kernel = TCP/UDP (Ports, Verbindungen); Netzwerkschicht = IP, Routing, Firewall-Haken (netfilter); Sicherungsschicht = Treiber und Netzwerkkarte (MAC, ARP).
T
step "2. IP-Konfiguration: DHCP-Lease von dnsmasq, statische Adresse, mehrere Adressen"
cat > hook.sh <<'H'
#!/bin/sh
# dhclient-Hook: schreibt die Lease-Werte und setzt Adresse und Standardroute
case "$reason" in BOUND|REBOOT)
  echo "reason=$reason ip=$new_ip_address mask=$new_subnet_mask router=$new_routers dns=$new_domain_name_servers domain=$new_domain_name lease=${new_dhcp_lease_time}s" > "$(dirname "$0")/lease.txt"
  ip addr add $new_ip_address/24 dev $interface; ip route add default via $new_routers dev $interface ;; esac
exit 0
H
chmod +x hook.sh
cat > resolv.client <<R
search lab.example
nameserver 10.20.1.1
R
printf '127.0.0.1 localhost\n' > hosts.client
bgstart() { (IN "$1" "${@:2}" >> $W/$1.log 2>&1 &); }
bgstart osr dnsmasq -k --conf-file=/dev/null --interface=r0 --bind-interfaces --listen-address=10.20.1.1 --dhcp-range=10.20.1.100,10.20.1.150,255.255.255.0,12h --dhcp-option=3,10.20.1.1 --dhcp-option=6,10.20.1.1 --domain=lab.example --address=/app.lab.example/10.20.2.10 --no-resolv --no-hosts --pid-file=$W/dnsmasq.pid --dhcp-leasefile=$W/dnsmasq.leases --log-queries --log-facility=$W/dnsmasq-log.txt --user=root
sleep 1
export W_DIR=$W
run "ip netns exec osc dhclient -1 -v -sf $W/hook.sh -pf $W/dhc.pid -lf $W/dhc.lease c0 2>&1 | grep -E 'DHCP(DISCOVER|OFFER|REQUEST|ACK)|bound' | sed 's/ via .*//' | cut -c1-90"
run "cat lease.txt | tr ' ' '\\n' | sed 's/^/  /'"
run "ip -n osc -4 -br addr show c0 | awk '{print \$1, \$3}'"
IPC=$(ip -n osc -4 -br addr show c0 | awk '{print $3}' | cut -d/ -f1)
ip -n osc addr add 10.20.1.200/24 dev c0 label c0:zweit
run "ip -n osc -4 -br addr show c0 | awk '{print \$1, \$3, \$4}'"
echo "IPv6 (Rechnung, im Container nicht aktiv): Adresse der Dokumentation 2001:db8::1/64, Link-Local fe80::/10; Präfix und Host-Anteil:"
python3 -c "import ipaddress as i; n=i.ip_interface('2001:db8:10:1::25/64'); print('  Netz', n.network, '| Host-Anteil', int(n.ip) & ((1<<64)-1), '| Adressen im /64:', 2**64)"
step "3. Routing und Gateways: Standardroute, Host-Route, Metrik, 'ip route get'"
run "ip -n osc route show | sed 's/ proto [a-z]*//'"
run "IN osc ip route get 10.20.2.10 | head -1"
ip -n osc route add 10.20.2.10/32 via 10.20.1.1 metric 10
ip -n osc route add default via 10.20.1.1 metric 200
run "ip -n osc route show | sed 's/ proto [a-z]*//'"
echo "Die genaueste Route gewinnt (/32 vor /24 vor default); bei gleicher Länge die kleinere Metrik."
run "IN osc traceroute -n -w1 -q1 10.20.2.10 | tail -n +2"
run "IN osr sysctl net.ipv4.ip_forward | sed 's/^/Router osr: /'; IN osc sysctl net.ipv4.ip_forward | sed 's/^/Client osc: /'"
step "4. DNS und Namensauflösung: Reihenfolge, Suchdomäne, hosts-Datei, Cache, Fehler"
CL() { IN osc unshare -m sh -c "mount --bind $W/resolv.client /etc/resolv.conf; mount --bind $W/hosts.client /etc/hosts; $*"; }
export -f CL
run "grep '^hosts:' /etc/nsswitch.conf"
run "CL getent hosts app"
run "CL dig +short app.lab.example"
echo '10.20.2.99 app.lab.example' >> hosts.client
echo "--- eingetragen: 10.20.2.99 app.lab.example in der hosts-Datei des Clients"
run "CL getent hosts app.lab.example"
run "CL dig +short app.lab.example"
echo "getent folgt der Reihenfolge in nsswitch.conf (files vor dns): die hosts-Datei gewinnt. dig fragt nur den DNS-Server und ignoriert die hosts-Datei."
run "CL dig +noall +comments nichtda.lab.example | grep -o 'status: [A-Z]*'"
run "CL dig +time=1 +tries=1 @10.20.1.99 app.lab.example 2>&1 | grep -E 'timed out|no servers' | head -1"
run "for i in 1 2; do CL dig app.lab.example | grep 'Query time'; done"
step "5. Host-Firewall: Standard 'verwerfen', erlaubte Dienste, DROP gegen REJECT"
bgstart oss python3 -m http.server 8080 --bind 10.20.2.10
ssh-keygen -q -t ed25519 -N '' -f hostkey
printf 'Port 2222\nListenAddress 10.20.2.10\nHostKey %s/hostkey\nPidFile %s/sshd.pid\nUsePAM no\n' $W $W > sshd_config
mkdir -p /run/sshd; (IN oss /usr/sbin/sshd -f $W/sshd_config -E $W/sshd.log &); sleep 1
openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem -out cert.pem -days 30 -subj "/CN=app.lab.example" -addext "subjectAltName=DNS:app.lab.example" 2>/dev/null
bgstart oss openssl s_server -accept 8443 -www -cert cert.pem -key key.pem -quiet
waitport oss 8080; waitport oss 2222; waitport oss 8443
run "IN oss ss -tlnH | awk '{print \$4}' | sort"
IN oss nft -f - <<'N'
table inet filter {
  chain input {
    type filter hook input priority 0; policy drop;
    iif lo accept
    ct state established,related accept
    tcp dport { 2222, 8080, 8081, 8443 } accept
    icmp type echo-request accept
    tcp dport 9999 counter reject with tcp reset
  }
}
N
run "IN osc nc -zv -w2 10.20.2.10 8080 2>&1 | tail -1"
run "IN osc nc -zv -w2 10.20.2.10 9999 2>&1 | tail -1"
run "( time IN osc nc -zv -w2 10.20.2.10 7777 ) 2>&1 | grep -E 'real|timed out|Connection' | tr '\\n' ' '; echo"
echo "9999: Verbindung sofort abgelehnt (REJECT, Gegenstelle antwortet); 7777: keine Antwort bis zur Zeitgrenze (DROP). Ein Portscan sieht deshalb offene, abgelehnte und stille Ports unterscheidbar."
run "IN oss nft list chain inet filter input | grep -E 'counter|dport' | sed 's/^ *//'"
echo "Windows (nicht ausgeführt): Windows-Firewall mit Profilen Domäne/Privat/Öffentlich; 'Get-NetFirewallRule', 'New-NetFirewallRule' (Fachwissen). Offene Ports typischer Dienste: SSH 22, RDP 3389, SMB 445, HTTP 80, HTTPS 443, NTP 123/UDP."
step "6. Diagnosewerkzeuge: ping, traceroute, ss, Mitschnitt"
run "IN osc ping -c2 -W1 10.20.2.10 | grep -E 'transmitted|rtt'"
(IN osr timeout 4 tcpdump -Z root -U -n -i r0 -w $W/r0.pcap >/dev/null 2>&1 &); sleep 1
CL dig app.lab.example >/dev/null; IN osc curl -s -o /dev/null -m 3 http://10.20.2.10:8080/; sleep 3
run "tshark -r r0.pcap -Y 'dns || tcp.flags.syn==1 || http' -T fields -e frame.number -e ip.src -e ip.dst -e _ws.col.Protocol -e _ws.col.Info 2>/dev/null | cut -c1-110"
run "IN osc ip -s link show c0 | sed -n '3,6p' | cut -c1-70"
step "7. Störung: MTU-Blackhole (Pfad-MTU 1400 in der Mitte, ICMP-Fehler gefiltert)"
dd if=/dev/urandom of=gross.bin bs=1k count=3000 2>/dev/null; cp gross.bin srv.bin; IN oss sh -c "cd $W; (python3 -m http.server 8081 --bind 10.20.2.10 >/dev/null 2>&1 &)"; waitport oss 8081
run "IN osc ping -c1 -W1 -M do -s 1472 10.20.2.10 2>&1 | grep -E 'mtu|too long|transmitted' | head -2"
run "IN osc ping -c1 -W1 -M do -s 1372 10.20.2.10 2>&1 | grep -E 'transmitted'"
IN osx nft add table inet f; IN osx nft 'add chain inet f out { type filter hook output priority 0; policy accept; }'; IN osx nft add rule inet f out icmp type destination-unreachable counter drop
IN oss ip route flush cache; IN osc ip route flush cache
run "IN osc curl -s -o /dev/null -m 4 -w 'ICMP-Fehler gefiltert: Ergebnis %{http_code}, Bytes %{size_download}, Zeit %{time_total} s\\n' http://10.20.2.10:8081/srv.bin"
IN osx nft flush ruleset; IN oss ip route flush cache
run "IN osc curl -s -o /dev/null -m 6 -w 'ICMP erlaubt:         Ergebnis %{http_code}, Bytes %{size_download}\\n' http://10.20.2.10:8081/srv.bin"
echo "Ohne die ICMP-Meldung 'Fragmentation needed' erfährt der Sender die Pfad-MTU nie; die kleinen Pakete (Handshake, Anfrage) gehen durch, die großen verschwinden."
step "8. Störungen: TLS-Zertifikat, Paketverlust"
run "IN osc curl -sS -m 4 -o /dev/null https://10.20.2.10:8443/ 2>&1 | head -1 | cut -c1-110"
run "IN osc curl -sS -m 4 -o /dev/null --cacert cert.pem https://10.20.2.10:8443/ 2>&1 | head -1 | cut -c1-110"
run "IN osc curl -sS -m 4 -o /dev/null --cacert cert.pem --resolve app.lab.example:8443:10.20.2.10 https://app.lab.example:8443/ && echo 'Verbindung mit passendem Namen: ok'"
run "openssl verify -CAfile cert.pem cert.pem | tail -1; openssl verify -CAfile cert.pem -attime \$(( \$(date +%s) + 40*86400 )) cert.pem 2>&1 | grep -E 'error|expired|OK' | head -1"
IN osx nft add table inet l; IN osx nft 'add chain inet l fw { type filter hook forward priority 0; policy accept; }'; IN osx nft add rule inet l fw meta l4proto icmp numgen random mod 5 == 0 drop
run "IN osc ping -c 50 -i 0.05 -W1 -q 10.20.2.10 | grep -E 'packets transmitted'"
echo "Eingestellt: jedes fünfte ICMP-Paket nach Zufall verwerfen, in beide Richtungen (Anfrage und Antwort). Erwartet: 1 - 0,8 x 0,8 = 36 %; gemessen siehe oben (Zufall, nur 50 Pakete)."
echo "Eingrenzung in dieser Reihenfolge: Verbindung (ping IP) → Namensauflösung (dig, getent) → Port und Firewall (nc, ss) → Anwendung und Zertifikat (curl -v)."
