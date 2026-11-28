#!/opt/bin/sh
# «Проверить выход»: замер внешнего адреса через туннель, результат кладём
# в файл, страница подхватит его опросом статуса.
. /opt/share/xray-panel/www/cgi/common.sh

if [ -d "$WORK/panel-test.lock" ]; then
    head_json; printf '{"ok":false,"error":"проверка уже идёт"}'; exit 0
fi

( trap '' HUP
  mkdir "$WORK/panel-test.lock" 2>/dev/null || exit 0
  ip=$(/opt/bin/curl -s -m 12 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org 2>/dev/null)
  [ -n "$ip" ] && printf '%s %s\n' "$ip" "$(date +%s)" > "$WORK/panel-exit"
  rmdir "$WORK/panel-test.lock" 2>/dev/null
) </dev/null >/dev/null 2>&1 &

head_json
printf '{"ok":true,"started":true}'
