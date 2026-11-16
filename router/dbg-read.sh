#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== xray жив? ==="
for p in /proc/[0-9]*/cmdline; do c=$(tr '\0' ' ' < "$p" 2>/dev/null); case "$c" in "xray run"*) echo "pid $(echo $p|cut -d/ -f3)";; esac; done
netstat -tuln | grep -E ':5354'
echo "=== шлём один запрос ==="
echo "EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=" | base64 -d > /tmp/q.bin
(cat /tmp/q.bin; sleep 6) | socat -T10 - UDP:127.0.0.1:5354 >/tmp/ans.bin 2>/dev/null
echo "ответ: $(wc -c < /tmp/ans.bin) байт"
echo "=== лог (последние 60 строк) ==="
tail -n 60 /opt/var/log/xray/error.log
