#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
CFG=/opt/etc/xray/configs
TS=$(date +%Y%m%d-%H%M%S)

echo "=== было в 01_log.json ==="
cat "$CFG/01_log.json"

cp "$CFG/01_log.json" "$CFG/01_log.json.bak-$TS"
cat > "$CFG/01_log.json" <<'EOF'
{
  "log": {
    "loglevel": "warning",
    "error": "/opt/var/log/xray/error.log"
  }
}
EOF

echo "=== проверка конфига ==="
XRAY_LOCATION_CONFDIR=$CFG /opt/sbin/xray run -test 2>&1 | tail -3

echo "=== перезапуск xray ==="
/opt/etc/init.d/S24xray restart 2>&1 | tail -3
sleep 15

echo "=== слушатели ==="
netstat -tuln | grep -E ':5354|:1082|:61219'

echo "=== проба DNS-входа (15 с) ==="
echo "EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=" | base64 -d > /tmp/q.bin
(cat /tmp/q.bin; sleep 15) | socat -T20 - UDP:127.0.0.1:5354 >/tmp/ans.bin 2>/dev/null
echo "ответ: $(wc -c < /tmp/ans.bin) байт"
od -t x1 -N 16 /tmp/ans.bin 2>/dev/null
grep 'dport=5354 ' /proc/net/nf_conntrack | tail -1

echo "=== egress через socks ==="
echo "socks=$(/opt/bin/curl -s -m 10 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org)"
echo "=== лог xray (warning+) ==="
tail -n 30 /opt/var/log/xray/error.log 2>/dev/null
