#!/bin/sh
# Починка DNS: DoH 8.8.8.8/8.8.4.4 с этой линии отвечает 400/таймаутом, из-за чего
# DNS-модуль Xray возвращал «record not found» через 8 с, и клиенты LAN оставались без имён.
# Переводим на Cloudflare DoH (с роутера 200 за 0.10 с напрямую и 0.30 с через туннель).
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
CFG=/opt/etc/xray/configs
TS=$(date +%Y%m%d-%H%M%S)

cp "$CFG/07_dns.json" "$CFG/07_dns.json.bak-$TS"
cp "$CFG/01_log.json" "$CFG/01_log.json.bak-$TS"

cat > "$CFG/07_dns.json" <<'EOF'
{
  "dns": {
    "servers": [
      "https://1.1.1.1/dns-query",
      "https://1.0.0.1/dns-query"
    ],
    "queryStrategy": "UseIP"
  }
}
EOF

cat > "$CFG/01_log.json" <<'EOF'
{
  "log": {
    "loglevel": "warning",
    "error": "/opt/var/log/xray/error.log",
    "access": "/opt/var/log/xray/access.log"
  }
}
EOF

echo "=== 07_dns.json ==="
cat "$CFG/07_dns.json"
XRAY_LOCATION_CONFDIR=$CFG /opt/sbin/xray run -test 2>&1 | tail -2
: > /opt/var/log/xray/error.log
( trap '' HUP; sleep 2; /opt/etc/init.d/S24xray restart >/dev/null 2>&1 ) </dev/null >/dev/null 2>&1 &
echo "перезапуск в фоне"
