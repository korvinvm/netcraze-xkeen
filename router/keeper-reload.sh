#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
for p in $(ps | awk '/xray\/keeper\.sh/ && !/awk/ {print $1}'); do kill -9 "$p" 2>/dev/null; done
rm -rf /opt/var/run/keeper.lock /opt/var/run/keeper.pid
sleep 14
echo "=== процессы ==="
for p in /proc/[0-9]*/cmdline; do c=$(tr '\0' ' ' < "$p" 2>/dev/null); case "$c" in *keeper.sh*) echo "$p -> $c";; esac; done
echo "=== параметры в живом файле ==="
grep -n "FAILS_TO_SWITCH=\|ROTATE_COOLDOWN=" /opt/etc/xray/keeper.sh
echo "=== лог keeper ==="
grep -E "сторож запущен|проб|переключ|пауза" /opt/var/log/xray-sub.log | tail -5
echo "=== чёрный ящик ==="
tail -n 2 /opt/var/log/net-blackbox.log
