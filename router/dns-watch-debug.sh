#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
mkdir -p /opt/var/xray-sub
echo "EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=" | base64 -d > /opt/var/xray-sub/q.bin
echo "q.bin: $(wc -c < /opt/var/xray-sub/q.bin) байт"
echo "=== запуск нового dns-watch на 8 с (DRY) ==="
rm -rf /opt/var/run/dnswatch.lock
( TICK=1 DRY=1 /opt/bin/sh /opt/etc/xray/dns-watch.sh > /tmp/dw.out 2>&1 ) &
sleep 8
for p in $(ps | awk '/xray\/dns-watch\.sh/ && !/awk/ {print $1}'); do kill -9 "$p" 2>/dev/null; done
rm -rf /opt/var/run/dnswatch.lock
sleep 1
echo "=== stderr/stdout запуска ==="
cat /tmp/dw.out
echo "=== лог ==="
tail -n 5 /opt/var/log/dns-watch.log
echo "=== детектор на боевом порту ==="
( cat /opt/var/xray-sub/q.bin; sleep 3 ) | socat -T6 - UDP:127.0.0.1:5354 >/dev/null 2>&1
sleep 1
ent=$(grep 'dport=5354 ' /proc/net/nf_conntrack 2>/dev/null | tail -1)
case "$ent" in *UNREPLIED*) echo "детектор: БЕЗ ОТВЕТА (плохо)";; "") echo "детектор: записи нет (плохо)";; *) echo "детектор: ОТВЕТ (хорошо)";; esac
