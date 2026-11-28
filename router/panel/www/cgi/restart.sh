#!/opt/bin/sh
# «Перезапустить туннель»: Xray + сторож. Нужен, когда после смены сети
# туннель подвис, но подписка трогать не надо.
. /opt/share/xray-panel/www/cgi/common.sh

( trap '' HUP
  sleep 1
  /opt/etc/init.d/S99xrayguard restart >>/opt/var/log/xray-sub.log 2>&1
  /opt/etc/init.d/S24xray restart >>/opt/var/log/xray-sub.log 2>&1
) </dev/null >/dev/null 2>&1 &

head_json
printf '{"ok":true,"started":true}'
