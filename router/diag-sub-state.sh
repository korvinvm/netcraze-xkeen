#!/bin/sh
echo "== date: $(date)"
echo "== uptime/model"
cat /proc/uptime 2>/dev/null | cut -d' ' -f1
echo "== sub url in sync script"
grep -n 'SUB_URL=' /opt/etc/xray/sub-sync.sh 2>/dev/null | head -3
echo "== deployed tags"
if [ -f /opt/etc/xray/configs/04_outbounds.json ]; then
  tr ',' '\n' < /opt/etc/xray/configs/04_outbounds.json | grep -o '"tag":"[^"]*"' | head -20
else
  echo "no 04_outbounds.json"
fi
echo "== xray procs"
tr '\0' ' ' < /proc/[0-9]*/cmdline 2>/dev/null | tr -s ' ' | grep -o 'xray run[a-z ]*' | head -5
echo "== guard"
ps w 2>/dev/null | grep -c '[x]rayguard'
echo "== wan ip"
/opt/bin/curl --noproxy '*' -s -m 8 https://api.ipify.org 2>/dev/null; echo
echo "== socks ip"
/opt/bin/curl -s -m 12 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org 2>/dev/null; echo
echo "== log tail"
tail -8 /opt/var/log/xray-sub.log 2>/dev/null
echo "== sub.json cache"
ls -l /opt/var/xray-sub/ 2>/dev/null | head -10
