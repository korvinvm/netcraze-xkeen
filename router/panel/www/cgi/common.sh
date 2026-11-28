#!/opt/bin/sh
# Общие мелочи для CGI панели Xray.
PATH=/opt/bin:/opt/sbin:/usr/bin:/bin
export PATH
WORK=/opt/var/xray-sub

head_json() {
    printf 'Content-Type: application/json; charset=utf-8\r\n'
    printf 'Cache-Control: no-store\r\n'
    printf 'Connection: close\r\n'
    printf '\r\n'
}

head_html() {
    printf 'Content-Type: text/html; charset=utf-8\r\n'
    printf 'Cache-Control: no-store\r\n'
    printf 'Connection: close\r\n'
    printf '\r\n'
}

# Тело POST: панель шлёт голый текст (URL), поэтому декодировать нечего.
read_body() {
    n=${CONTENT_LENGTH:-0}
    case "$n" in ''|*[!0-9]*) n=0 ;; esac
    [ "$n" -gt 4096 ] && n=4096
    [ "$n" -gt 0 ] && dd bs=1 count="$n" 2>/dev/null | tr -d '\r\n'
}

json_str() {
    printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr -d '\000-\010\013\014\016-\037'
}
