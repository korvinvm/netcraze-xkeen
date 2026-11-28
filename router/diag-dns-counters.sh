#!/bin/sh
echo "== inbounds"
cat /opt/etc/xray/configs/03_inbounds.json
echo "== counters before"
iptables -t nat -L lanxray -n -v | head -6
echo "== 3 udp queries to 53"
for i in 1 2 3; do
  nslookup ya.ru 192.168.2.1 >/dev/null 2>&1
done
echo "== counters after"
iptables -t nat -L lanxray -n -v | head -6
echo "== dns-watch log"
tail -5 /opt/var/log/xray-sub.log 2>/dev/null
echo "== xray dns log"
tail -5 /opt/var/log/xray.log 2>/dev/null
