#!/opt/bin/sh
# Приём нового адреса подписки из панели.
# Тело запроса — голый URL (без формы и urlencode). Ответ сразу, работа — в фоне:
# полная синхронизация занимает минуты и рвёт туннель, страницу держать нельзя.
. /opt/share/xray-panel/www/cgi/common.sh

url=$(read_body)

case "$url" in
    https://*) ;;
    *) head_json; printf '{"ok":false,"error":"нужен адрес вида https://…"}'; exit 0 ;;
esac
case "$url" in
    *[!A-Za-z0-9:/._~?=%+@\&,-]*) head_json; printf '{"ok":false,"error":"в адресе недопустимые символы"}'; exit 0 ;;
esac
case "$url" in
    https://*/*) ;;
    *) head_json; printf '{"ok":false,"error":"адрес оборван — нужен полный путь подписки"}'; exit 0 ;;
esac
[ ${#url} -gt 300 ] && { head_json; printf '{"ok":false,"error":"слишком длинный адрес"}'; exit 0; }

cur=$(head -n 1 /opt/etc/xray/sub.url 2>/dev/null | tr -d '\r\n')
if [ "$url" = "$cur" ]; then
    head_json; printf '{"ok":false,"error":"этот адрес уже стоит"}'; exit 0
fi

if [ -d /opt/var/run/panel-apply.lock ]; then
    head_json; printf '{"ok":false,"error":"уже идёт переключение, подожди"}'; exit 0
fi

# старт в фоне: CGI обязан ответить быстро
( trap '' HUP; sleep 1; /opt/etc/xray/panel-apply.sh "$url" >/opt/var/log/panel-apply.log 2>&1 ) </dev/null >/dev/null 2>&1 &

head_json
printf '{"ok":true,"started":true}'
