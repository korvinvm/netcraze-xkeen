#!/opt/bin/sh
# Состояние туннеля для панели — только чтение файлов, без сетевых проб,
# чтобы страница опрашивала его каждые несколько секунд без нагрузки на роутер.
. /opt/share/xray-panel/www/cgi/common.sh

url=$(head -n 1 /opt/etc/xray/sub.url 2>/dev/null | tr -d '\r\n')
[ -n "$url" ] || url="https://sub.conn-liberty.net/connection/subs/43b9f200-05bf-4790-8ebc-1ffbd50fc37f"
tag=$(cat "$WORK/current_tag" 2>/dev/null)
nodes=$(jq -r '[.[0].outbounds[] | select(.tag|startswith("proxy"))] | length' "$WORK/sub.json" 2>/dev/null)
[ -n "$nodes" ] || nodes=0
pool=$(wc -l < "$WORK/pool.txt" 2>/dev/null | tr -d ' ')
# alive.txt копится с повторами и старыми тегами — считаем только живые теги из пула
alive=$(grep -Fxf "$WORK/pool.txt" "$WORK/alive.txt" 2>/dev/null | sort -u | wc -l | tr -d ' ')
pidof xray >/dev/null 2>&1 && xr=1 || xr=0
[ -d "$WORK/sync.lock" ] && syncing=1 || syncing=0
[ -d /opt/var/run/panel-apply.lock ] && applying=1 || applying=0
/opt/etc/init.d/S99xrayguard status 2>/dev/null | grep -q 'работает' && guard=1 || guard=0
exit_ip=$(cut -d' ' -f1 "$WORK/panel-exit" 2>/dev/null)
exit_at=$(cut -d' ' -f2 "$WORK/panel-exit" 2>/dev/null)
last=$(tail -n 1 /opt/var/log/xray-sub.log 2>/dev/null)
# скорость активного сервера из замера сторожа (КБ/с), пусто — ещё не мерили
spd=$(awk -v t="$tag" '$1 == t { print $2 }' "$WORK/quality" 2>/dev/null | tail -n 1)

printf '{"url":"%s","tag":"%s","nodes":%s,"pool":%s,"alive":%s,"xray":%s,"guard":%s,"syncing":%s,"applying":%s,"exit_ip":"%s","exit_at":"%s","speed":%s,"log":"%s","history":[' \
    "$(json_str "$url")" "$(json_str "$tag")" "${nodes:-0}" "${pool:-0}" "${alive:-0}" "$xr" "$guard" "$syncing" "$applying" \
    "$(json_str "$exit_ip")" "$(json_str "$exit_at")" "${spd:-0}" "$(json_str "$last")" > /tmp/panel-status.json

first=1
while IFS= read -r h; do
    [ -n "$h" ] || continue
    [ "$first" = 1 ] || printf ',' >> /tmp/panel-status.json
    printf '"%s"' "$(json_str "$h")" >> /tmp/panel-status.json
    first=0
done < /opt/etc/xray/sub.history
printf ']}' >> /tmp/panel-status.json

head_json
cat /tmp/panel-status.json
