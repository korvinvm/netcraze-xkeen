#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
PID=""
for p in /proc/[0-9]*/cmdline; do c=$(tr '\0' ' ' < "$p" 2>/dev/null); case "$c" in "xray run"*) PID=$(echo "$p" | cut -d/ -f3);; esac; done
echo "pid=$PID"
echo "=== окружение xray ==="
tr '\0' '\n' < /proc/$PID/environ 2>/dev/null | grep -Ei 'xray|confdir|location'
echo "=== настройки какого каталога он читает (поиск всех confdir) ==="
find /opt/etc -maxdepth 4 -name '03_inbounds.json' 2>/dev/null
find /opt -maxdepth 3 -name '*.json' -path '*config*' 2>/dev/null | head -20
echo "=== udp 5354 в /proc/net/udp (hex 14EA) ==="
grep -i ':14EA' /proc/net/udp /proc/net/udp6 2>/dev/null
echo "=== tcp 5354 (14EA) ==="
grep -i ':14EA' /proc/net/tcp /proc/net/tcp6 2>/dev/null
echo "=== bindv6only ==="
cat /proc/sys/net/ipv6/bindv6only 2>/dev/null
