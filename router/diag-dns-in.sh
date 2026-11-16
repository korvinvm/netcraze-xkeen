#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
export PATH

echo "=== 03_inbounds.json (dns-in) ==="
cat /opt/etc/xray/configs/03_inbounds.json
echo "=== 07_dns.json ==="
cat /opt/etc/xray/configs/07_dns.json
echo "=== 05_routing: правила dns ==="
grep -n -A4 -B2 'dns' /opt/etc/xray/configs/05_routing.json | head -40

echo "=== сырой DNS-запрос на 127.0.0.1:5354 ==="
echo "EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=" | base64 -d > /tmp/q.bin
socat -T6 - UDP:127.0.0.1:5354 < /tmp/q.bin > /tmp/a.bin 2>/dev/null
echo "ответ: $(wc -c < /tmp/a.bin) байт"
od -A d -t x1 /tmp/a.bin | head -3

echo "=== то же на 192.168.2.1:5354 ==="
socat -T6 - UDP:192.168.2.1:5354 < /tmp/q.bin > /tmp/a2.bin 2>/dev/null
echo "ответ: $(wc -c < /tmp/a2.bin) байт"

echo "=== обычный резолвер роутера (dnsmasq, :53) ==="
socat -T6 - UDP:127.0.0.1:53 < /tmp/q.bin > /tmp/a3.bin 2>/dev/null
echo "ответ: $(wc -c < /tmp/a3.bin) байт"
od -A d -t x1 /tmp/a3.bin | head -3

echo "=== входы Xray: слушатели ==="
netstat -tuln | grep -E ':5354|:1082|:61219|:61220'

echo "=== конфиг dns-in в логе xray (ошибки) ==="
ls -l /opt/var/log/xray/ 2>/dev/null | head
tail -n 20 /opt/var/log/xray/error.log 2>/dev/null
