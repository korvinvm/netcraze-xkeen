#!/opt/bin/sh
# Кнопка «Обновить серверы»: обычная синхронизация без FORCE_SYNC.
# Если туннель жив, sub-sync только перезапишет подписку, не трогая Xray.
. /opt/share/xray-panel/www/cgi/common.sh

if [ -d "$WORK/sync.lock" ] || [ -d /opt/var/run/panel-apply.lock ]; then
    head_json; printf '{"ok":false,"error":"обновление уже идёт"}'; exit 0
fi

( trap '' HUP; sleep 1; /opt/etc/xray/sub-sync.sh >>/opt/var/log/xray-sub.log 2>&1 ) </dev/null >/dev/null 2>&1 &

head_json
printf '{"ok":true,"started":true}'
