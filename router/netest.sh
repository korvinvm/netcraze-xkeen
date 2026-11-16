#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== негативный контроль: апстрим заведомо мёртв (127.0.0.1:1) ==="
/opt/etc/init.d/S98dnswatch stop >/dev/null 2>&1
for p in $(ps | awk '/xray\/dns-watch\.sh/ && !/awk/ {print $1}'); do kill -9 "$p" 2>/dev/null; done
rm -rf /opt/var/run/dnswatch.lock
sleep 1
( TICK=1 DRY=1 ANSWERS_EVERY=1 DNS_UP=http://127.0.0.1:1/dns-query /opt/bin/sh /opt/etc/xray/dns-watch.sh >/dev/null 2>&1 ) &
sleep 8
for p in $(ps | awk '/xray\/dns-watch\.sh/ && !/awk/ {print $1}'); do kill -9 "$p" 2>/dev/null; done
rm -rf /opt/var/run/dnswatch.lock
sleep 1
echo "--- лог (последние 8 строк) ---"
tail -n 8 /opt/var/log/dns-watch.log
echo "=== возвращаем боевой сторож ==="
/opt/etc/init.d/S98dnswatch start
sleep 12
tail -n 2 /opt/var/log/dns-watch.log
