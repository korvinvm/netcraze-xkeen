#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== перезапуск dns-watch с новым кодом ==="
/opt/etc/init.d/S98dnswatch stop >/dev/null 2>&1
for p in $(ps | awk '/xray\/dns-watch\.sh/ && !/awk/ {print $1}'); do kill -9 "$p" 2>/dev/null; done
rm -rf /opt/var/run/dnswatch.lock
sleep 2
/opt/etc/init.d/S98dnswatch start
sleep 50
echo "=== лог dns-watch ==="
tail -n 6 /opt/var/log/dns-watch.log
echo "=== файл запроса ==="
ls -l /opt/var/xray-sub/q.bin 2>/dev/null && od -t x1 /opt/var/xray-sub/q.bin | head -2
echo "=== негативный тест детектора: порт 5399 (никто не слушает) ==="
( cat /opt/var/xray-sub/q.bin 2>/dev/null; sleep 3 ) | socat -T6 - UDP:127.0.0.1:5399 >/dev/null 2>&1
sleep 1
ent=$(grep 'dport=5399 ' /proc/net/nf_conntrack 2>/dev/null | tail -1)
echo "запись: $ent"
case "$ent" in *UNREPLIED*) echo "детектор: БЕЗ ОТВЕТА (ожидаемо)";; "") echo "детектор: записи нет -> провал";; *) echo "детектор: ОТВЕТ";; esac
echo "=== позитивный: 5354 ==="
( cat /opt/var/xray-sub/q.bin; sleep 3 ) | socat -T6 - UDP:127.0.0.1:5354 >/dev/null 2>&1
sleep 1
ent=$(grep 'dport=5354 ' /proc/net/nf_conntrack 2>/dev/null | tail -1)
case "$ent" in *UNREPLIED*) echo "детектор: БЕЗ ОТВЕТА (плохо)";; "") echo "детектор: записи нет (плохо)";; *) echo "детектор: ОТВЕТ (хорошо)";; esac
