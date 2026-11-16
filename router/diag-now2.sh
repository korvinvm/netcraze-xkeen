#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
CFG=/opt/etc/xray/configs
echo "=== dns-in сейчас ==="
jq -c '.inbounds[] | select(.tag=="dns-in")' "$CFG/03_inbounds.json"
echo "=== правило 1 ==="
jq -c '.routing.rules[0]' "$CFG/05_routing.json"
echo "=== xray pid/время ==="
for p in /proc/[0-9]*/cmdline; do c=$(tr '\0' ' ' < "$p" 2>/dev/null); case "$c" in "xray run"*) echo "$p";; esac; done
date
echo "=== лог ==="
tail -n 6 /opt/var/log/xray/error.log
echo "=== слушатели ==="
netstat -tuln | grep -E ':5354|:1082|:61219'
echo "=== socks ==="
/opt/bin/curl -s -m 10 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org; echo
