#!/bin/sh
echo "== manual sync log"
tail -25 /opt/var/log/sync-manual.log 2>/dev/null
echo "== sub-sync log tail"
tail -6 /opt/var/log/xray-sub.log 2>/dev/null
echo "== running?"
ps w | grep -c '[s]ub-sync'
echo "== current_tag"
cat /opt/var/xray-sub/current_tag 2>/dev/null; echo
echo "== fallback marker"
cat /opt/var/xray-sub/fallback_direct 2>/dev/null || echo "(none)"
echo "== wan / socks"
/opt/bin/curl --noproxy '*' -s -m 8 https://api.ipify.org 2>/dev/null; echo
/opt/bin/curl -s -m 12 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org 2>/dev/null; echo
