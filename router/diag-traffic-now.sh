#!/bin/sh
echo "== lanxray counters"
iptables -t nat -L lanxray -n -v
echo "== xray procs"
ps w | grep '[x]ray run' | head -3
echo "== wan/socks"
/opt/bin/curl --noproxy '*' -s -m 8 https://api.ipify.org; echo
/opt/bin/curl -s -m 10 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org; echo
echo "== log"
tail -6 /opt/var/log/xray-sub.log
echo "== dns listener"
netstat -uln 2>/dev/null | grep 5354
