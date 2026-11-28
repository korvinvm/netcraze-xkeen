#!/opt/bin/sh
# Смена подписки одной командой: сохранить адрес, остановить сторожа,
# прогнать полную синхронизацию (FORCE_SYNC), вернуть сторожа.
# Вызывается из веб-панели (CGI apply.sh) в фоне — отсюда и лог в /opt/var/log.
PATH=/opt/bin:/opt/sbin:/usr/bin:/bin
export PATH
set -u

URL="${1:-}"
WORK=/opt/var/xray-sub
LOG=/opt/var/log/xray-sub.log
LOCK=/opt/var/run/panel-apply.lock
GUARD=/opt/etc/init.d/S99xrayguard

[ -n "$URL" ] || { echo "нет адреса"; exit 1; }
mkdir -p "$WORK" /opt/var/run
mkdir "$LOCK" 2>/dev/null || { echo "переключение уже идёт"; exit 0; }
trap 'rmdir "$LOCK" 2>/dev/null' EXIT

echo "== $(date '+%F %T') новый адрес: $URL"

# 1. бэкапы адреса и конфига
[ -s /opt/etc/xray/sub.url ] && cp /opt/etc/xray/sub.url "/opt/etc/xray/sub.url.bak-$(date +%Y%m%d-%H%M%S)"
[ -s "$WORK/sub.json" ] && cp "$WORK/sub.json" "$WORK/sub.bak-$(date +%Y%m%d-%H%M%S).json"

# 2. сохранить адрес и историю (последние 5, без дублей)
printf '%s\n' "$URL" > /opt/etc/xray/sub.url.tmp && mv /opt/etc/xray/sub.url.tmp /opt/etc/xray/sub.url
{ grep -v -x -F "$URL" /opt/etc/xray/sub.history 2>/dev/null; echo "$URL"; } | tail -n 5 > "$WORK/hist.tmp"
mv "$WORK/hist.tmp" /opt/etc/xray/sub.history

# 3. убрать сторожа, иначе он будет крутить старый пул и мешать синхронизации
$GUARD stop >/dev/null 2>&1
[ -f /opt/var/run/keeper.pid ] && kill "$(cat /opt/var/run/keeper.pid)" 2>/dev/null
sleep 1
rm -rf "$WORK/sync.lock" "$WORK/health.lock" 2>/dev/null

# cron-строка сторожа тоже поднимает keeper каждую минуту — на время работ убираем
crontab -l > "$WORK/crontab.bak" 2>/dev/null
crontab -l 2>/dev/null | grep -v 'keeper\.sh' | crontab - 2>/dev/null

# 4. полная синхронизация с новым адресом
echo "== синхронизация"
FORCE_SYNC=1 /opt/etc/xray/sub-sync.sh >>"$LOG" 2>&1
echo "== sync rc=$?"

# 5. вернуть cron и сторожа
[ -s "$WORK/crontab.bak" ] && crontab "$WORK/crontab.bak" 2>/dev/null
$GUARD start >/dev/null 2>&1

tag=$(cat "$WORK/current_tag" 2>/dev/null)
echo "== итог: сервер '$tag', узлов $(wc -l < "$WORK/pool.txt" 2>/dev/null | tr -d ' ')"
echo "== $(date '+%F %T') готово"
