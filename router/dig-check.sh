#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== есть ли dig/nslookup ==="
command -v dig; command -v nslookup; command -v host
echo "=== opkg ==="
command -v opkg && opkg list | grep -iE '^(bind-dig|knot-dnsutils|dnsutils)' | head -5
echo "=== проверка dig после установки (если есть) ==="
dig @127.0.0.1 -p 5354 ya.ru +time=3 +tries=1 2>&1 | head -12
