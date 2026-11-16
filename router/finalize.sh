#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
CFG=/opt/etc/xray/configs

echo "=== 1) возвращаем loglevel warning ==="
cat > "$CFG/01_log.json" <<'EOF'
{ "log": { "loglevel": "warning", "error": "/opt/var/log/xray/error.log" } }
EOF
XRAY_LOCATION_CONFDIR=$CFG /opt/sbin/xray run -test 2>&1 | tail -1
: > /opt/var/log/xray/error.log
( trap '' HUP; sleep 2; /opt/etc/init.d/S24xray restart >/dev/null 2>&1 ) </dev/null >/dev/null 2>&1 &
echo "перезапуск xray в фоне"
sleep 22

echo "=== 2) негативный контроль сторожа: мёртвый апстрим, DRY ==="
/opt/etc/init.d/S98dnswatch stop >/dev/null 2>&1
for p in $(ps | awk '/xray\/dns-watch\.sh/ && !/awk/ {print $1}'); do kill -9 "$p" 2>/dev/null; done
rm -rf /opt/var/run/dnswatch.lock
sleep 1
( TICK=1 DRY=1 ANSWERS_EVERY=1 DNS_UP=https://192.0.2.1/dns-query /opt/bin/sh /opt/etc/xray/dns-watch.sh >/dev/null 2>&1 ) &
sleep 6
for p in $(ps | awk '/xray\/dns-watch\.sh/ && !/awk/ {print $1}'); do kill -9 "$p" 2>/dev/null; done
rm -rf /opt/var/run/dnswatch.lock
sleep 1
echo "--- что записал сторож про мёртвый апстрим ---"
tail -n 5 /opt/var/log/dns-watch.log

echo "=== 3) боевой запуск ==="
/opt/etc/init.d/S98dnswatch start
sleep 45
echo "--- лог (боевой) ---"
tail -n 4 /opt/var/log/dns-watch.log
echo "--- проверка апстрима вручную ---"
echo "1.1.1.1 DoH: $(/opt/bin/curl -s -m 6 -o /dev/null -w '%{http_code}' -H 'accept: application/dns-json' 'https://1.1.1.1/dns-query?name=ya.ru&type=A')"
echo "--- чёрный ящик ---"
tail -n 2 /opt/var/log/net-blackbox.log
