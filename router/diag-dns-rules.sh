#!/bin/sh
echo "== iptables nat PREROUTING"
iptables -t nat -L PREROUTING -n -v 2>/dev/null | head -20
echo "== lanxray chain"
iptables -t nat -L lanxray -n -v 2>/dev/null | head -20
echo "== guestxray chain"
iptables -t nat -L guestxray -n -v 2>/dev/null | head -20
echo "== listeners 53/5354"
netstat -tuln 2>/dev/null | grep -E ':53 |:5354|:1082' 
echo "== ndm dns?"
show ip name-server 2>/dev/null | head -5
echo "== netfilter.d scripts"
ls /opt/etc/ndm/netfilter.d/ 2>/dev/null
