#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== 01_log.json сейчас ==="
cat /opt/etc/xray/configs/01_log.json
echo "=== процесс xray ==="
for p in /proc/[0-9]*/cmdline; do c=$(tr '\0' ' ' < "$p" 2>/dev/null); case "$c" in "xray run"*) echo "$p start=$(stat -c %y "$p" 2>/dev/null) -> $c";; esac; done
echo "=== слушатели ==="
netstat -tuln | grep -E ':5354|:1082|:61219|:61220'
echo "=== error.log ==="
ls -l /opt/var/log/xray/error.log
tail -n 40 /opt/var/log/xray/error.log 2>/dev/null
echo "=== чёрный ящик ==="
tail -n 3 /opt/var/log/net-blackbox.log
echo "=== socks egress ==="
/opt/bin/curl -s -m 10 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org; echo
