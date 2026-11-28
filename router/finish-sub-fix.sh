#!/bin/sh
echo "== restart guard"
/opt/etc/init.d/S99xrayguard start 2>&1 | head -5
echo "== procs"
ps w | grep '[x]rayguard\|[d]ns-watch\|[k]eeper' | head -10
echo "== dns answers?"
/opt/bin/curl -s -m 10 -o /dev/null -w 'dns5354=%{http_code}\n' -H 'accept: application/dns-json' \
  'https://8.8.8.8/dns-query?name=ya.ru&type=A' 2>/dev/null
/opt/bin/curl -s -m 10 -o /dev/null -w '127dns=%{http_code}\n' -H 'accept: application/dns-json' \
  'http://127.0.0.1:5354/dns-query?name=ya.ru&type=A' 2>/dev/null
echo "== from LAN address"
/opt/bin/curl --interface 192.168.2.1 -s -m 12 https://api.ipify.org 2>/dev/null; echo
echo "== double check exit twice, 4s apart"
/opt/bin/curl -s -m 10 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org; echo
sleep 4
/opt/bin/curl -s -m 10 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org; echo
echo "== tag now"
cat /opt/var/xray-sub/current_tag 2>/dev/null; echo
echo "== nodes in cache"
tr ',' '\n' < /opt/var/xray-sub/sub.json 2>/dev/null | grep -c 'proxy-' 
