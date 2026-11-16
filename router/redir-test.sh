#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
iptables -t nat -D PREROUTING -s 192.168.2.0/24 -p udp --dport 5399 -j REDIRECT --to-ports 5354 2>/dev/null
iptables -t nat -I PREROUTING 1 -s 192.168.2.0/24 -p udp --dport 5399 -j REDIRECT --to-ports 5354
echo "правило поставлено:"; iptables -t nat -L PREROUTING -n -v | head -3
