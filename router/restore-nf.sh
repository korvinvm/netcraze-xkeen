#!/bin/sh
echo "== rerun netfilter script"
/opt/etc/ndm/netfilter.d/zz-guest-xray.sh 2>&1 | head -5
echo "rc=$?"
echo "== lanxray now"
iptables -t nat -L lanxray -n -v
echo "== guestxray tail"
iptables -t nat -L guestxray -n -v | tail -3
echo "== load multiport module check"
lsmod 2>/dev/null | grep -c multiport
