#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== 1) DRY-тест детектора на несуществующем порту (5399) ==="
DNP=5399 TICK=1 DRY=1 timeout 12 /opt/bin/sh /opt/etc/xray/dns-watch.sh 2>&1 | tail -6
echo "=== 2) боевой порт: ответ должен быть ==="
( cat /opt/var/xray-sub/q.bin; sleep 3 ) | socat -T6 - UDP:127.0.0.1:5354 >/dev/null 2>&1
sleep 1
grep 'dport=5354 ' /proc/net/nf_conntrack | tail -1 | grep -q UNREPLIED && echo "DNS: БЕЗ ОТВЕТА" || echo "DNS: ОТВЕЧАЕТ"
echo "=== 3) лог dns-watch сейчас ==="
ls -l /opt/var/xray-sub/q.bin
