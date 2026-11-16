#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
export PATH
echo "=== date/uptime ==="
date
cat /proc/uptime
echo "=== WAN/интерфейсы ==="
/opt/bin/ndmc -c "show interface ISP" 2>/dev/null | grep -Ei "state|address|connected|uptime|link" | head -20
echo "--- Bridge0 (LAN) ---"
/opt/bin/ndmc -c "show interface Bridge0" 2>/dev/null | grep -Ei "state|address|link" | head -10
echo "--- точки доступа ---"
/opt/bin/ndmc -c "show interface WifiMaster0" 2>/dev/null | grep -Ei "state|link|channel" | head -8
/opt/bin/ndmc -c "show interface WifiMaster1" 2>/dev/null | grep -Ei "state|link|channel" | head -8
echo "=== процессы (xray/keeper/dns-watch) ==="
for p in /proc/[0-9]*/cmdline; do
  c=$(tr '\0' ' ' < "$p" 2>/dev/null)
  case "$c" in *xray*|*keeper*|*dns-watch*) echo "$p -> $c";; esac
done
echo "=== слушатели ==="
netstat -tuln 2>/dev/null | grep -E ':1082|:61219|:61220|:5354'
echo "=== netfilter ==="
iptables -t nat -L PREROUTING -n -v 2>/dev/null | grep -E 'lanxray|guestxray'
iptables -L FORWARD -n -v 2>/dev/null | grep -E 'lanquic|lan6|DROP' | head -10
echo "=== fail-open ==="
/opt/etc/xray/dns-failopen.sh status 2>/dev/null
echo "=== логи свежие? ==="
ls -l /opt/var/log/ 2>/dev/null | head -15
echo "=== последние строки логов ==="
tail -n 3 /opt/var/log/xray-sub.log
tail -n 3 /opt/var/log/dns-watch.log
tail -n 3 /opt/var/log/xray.log 2>/dev/null
echo "=== проба egress с роутера ==="
echo "wan=$(/opt/bin/curl -s -m 8 https://api.ipify.org)"
echo "socks=$(/opt/bin/curl -s -m 10 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org)"
