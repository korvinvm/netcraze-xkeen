#!/bin/sh
# Включаем debug-лог Xray и перезапускаем ОТВЯЗАННО от сессии (restart рвёт SSH).
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
CFG=/opt/etc/xray/configs
cat > "$CFG/01_log.json" <<'EOF'
{
  "log": {
    "loglevel": "debug",
    "error": "/opt/var/log/xray/error.log"
  }
}
EOF
XRAY_LOCATION_CONFDIR=$CFG /opt/sbin/xray run -test 2>&1 | tail -2
: > /opt/var/log/xray/error.log
( trap '' HUP; sleep 2; /opt/etc/init.d/S24xray restart >/dev/null 2>&1 ) </dev/null >/dev/null 2>&1 &
echo "перезапуск запущен в фоне"
