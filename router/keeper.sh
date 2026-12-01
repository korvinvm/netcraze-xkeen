#!/bin/sh
# Круглосуточный сторож туннеля.
#
#   каждые 10 с  — дешёвая проверка через SOCKS (4 с на попытку)
#   15 с простоя — только тогда считаем сервер мёртвым (защита от ложной смерти:
#                  короткий пакет-лосс или подвисание на пару секунд не повод
#                  рвать соединение и перезапускать Xray)
#   смена        — параллельный скан пула по TCP, кандидаты по приоритету
#                  (быстрые серверы выше, тормозящие — в самый низ)
#   раз в 10 мин — замер скорости активного сервера; если просел вдвое против
#                  кандидата — переезд (не чаще раза в 30 мин)
#   раз в час    — плановое обновление подписки
#   раз в 5 мин  — если живых меньше 5, обновляем подписку
#
TICK=${TICK:-10}
MAX_TICKS=${KEEPER_TICKS:-100000000}
FAILS_TO_SWITCH=${FAILS_TO_SWITCH:-2}
# Сколько секунд непрерывного простоя нужно, чтобы не сомневаться: сервер мёртв.
# Ложная смерть (потеря пакетов, короткий сбой у провайдера) дешевле переждать,
# чем перезапускать Xray и терять DNS у всех клиентов.
DOWN_GRACE=${DOWN_GRACE:-15}
# Пауза между сменами сервера и минимальный интервал перезапуска Xray
ROTATE_COOLDOWN=${ROTATE_COOLDOWN:-20}
RESTART_GAP=${RESTART_GAP:-20}
MAX_RESTARTS_5MIN=${MAX_RESTARTS_5MIN:-6}
# Замер качества: сколько КБ/с считать «сервер еле дышит» и как часто мерить
SLOW_KBPS=${SLOW_KBPS:-400}
QUALITY_EVERY=${QUALITY_EVERY:-300}
SPEED_URL=${SPEED_URL:-https://speed.cloudflare.com/__down?bytes=3000000}
WORK="/opt/var/xray-sub"
CFG="/opt/etc/xray/configs"
POOL="$WORK/pool.txt"
ALIVE="$WORK/alive.txt"
BLACKLIST="$WORK/blacklist"
QUALITY="$WORK/quality"
PIDF="/opt/var/run/keeper.pid"
LOCK="/opt/var/run/keeper.lock"
# cron и автозапуск дают пустой PATH — без этого jq/curl не находятся
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
export PATH
# обрыв SSH не должен убивать сторожа
trap '' HUP
. /opt/etc/xray/lib-sub.sh

[ -d "$WORK" ] || mkdir -p "$WORK"
[ -d /opt/var/run ] || mkdir -p /opt/var/run

# один сторож на роутер: лок на каталог (mkdir атомарен), второй экземпляр выходит
if ! mkdir "$LOCK" 2>/dev/null; then
    other=$(cat "$LOCK/pid" 2>/dev/null)
    if [ -n "$other" ] && kill -0 "$other" 2>/dev/null; then
        exit 0
    fi
    rm -rf "$LOCK"
    mkdir "$LOCK" 2>/dev/null || exit 0
fi
echo $$ > "$LOCK/pid"
echo $$ > "$PIDF"
trap 'rm -rf "$LOCK"; rm -f "$PIDF"' EXIT INT TERM

# --- что сейчас используется -------------------------------------------------
current_tag() {
    # именно proxy-тег: первым в правилах идёт dns-out (inboundTag dns-in), и
    # старый вариант «первый не-direct» возвращал его вместо сервера
    jq -r '[.routing.rules[]?.outboundTag | select(. != null and (. | startswith("proxy")))] | .[0] // empty' \
        "$CFG/05_routing.json" 2>/dev/null
}

refresh_pool() {
    jq -r '.outbounds[] | select((.tag // "") | startswith("proxy-")) | .tag' \
        "$CFG/04_outbounds.json" > "$POOL.new" 2>/dev/null
    if [ -s "$POOL.new" ]; then
        mv "$POOL.new" "$POOL"
    else
        rm -f "$POOL.new"
    fi
}

# host и port сервера по тегу
host_port_of() {
    jq -r --arg t "$1" '.outbounds[] | select(.tag == $t) | .settings.vnext[0]
        | "\(.address) \(.port // 443)"' "$CFG/04_outbounds.json" 2>/dev/null | head -n 1
}

# --- проверки ----------------------------------------------------------------
# Дешёвая проба: один запрос через SOCKS с коротким таймаутом.
probe() {
    # 1) связность через туннель: 204 без тела — быстро и стабильно, в отличие от
    #    api.ipify.org, который в РФ периодически душат (29.11.2026 из-за этого
    #    проба врала, и сторож зря считал живой туннель мёртвым)
    /opt/bin/curl -s -m 4 --connect-timeout 2 -o /dev/null --socks5-hostname 127.0.0.1:1082 \
            http://cp.cloudflare.com/generate_204 2>/dev/null || return 1
    # 2) раз в 2 минуты сверяем выходной адрес с WAN: если SOCKS отдаёт наш же
    #    адрес — клиенты на прямом канале (fail-open), туннеля фактически нет
    now=$(date +%s)
    last_ip=$(cat "$WORK/ip_check" 2>/dev/null || echo 0)
    # В прямом выходе (fail-open) адрес SOCKS сразу равен WAN — это не «туннель
    # жив», а его отсутствие. Иначе сторож 2 минуты считал прямой канал туннелем
    # и не возвращал прокси (30.11.2026 так прошло полчаса).
    if [ $((now - last_ip)) -ge 120 ] || [ -f "$WORK/fallback_direct" ]; then
        ip=$(/opt/bin/curl -s -m 5 --connect-timeout 2 --socks5-hostname 127.0.0.1:1082 \
                https://api.ipify.org 2>/dev/null)
        if [ -n "$ip" ]; then
            echo "$now" > "$WORK/ip_check"
            echo "$ip" > "$WORK/exip"
            w=$(cat "$WORK/wan_ip" 2>/dev/null)
            wat=$(cat "$WORK/wan_at" 2>/dev/null || echo 0)
            if [ -z "$w" ] || [ $((now - wat)) -gt 600 ]; then
                w=$(wan_ip)
                if [ -n "$w" ]; then
                    echo "$w" > "$WORK/wan_ip"
                    echo "$now" > "$WORK/wan_at"
                fi
            fi
            if [ -n "$w" ] && [ "$ip" = "$w" ]; then return 1; fi
        fi
    else
        ip=$(cat "$WORK/exip" 2>/dev/null)
    fi
    return 0
}

probe_sites() {
    # в прямом выходе SOCKS отвечает через ISP — это не доказательство туннеля
    [ -f "$WORK/fallback_direct" ] && return 1
    n=0
    for url in https://1.1.1.1 https://ya.ru https://cloudflare.com; do
        /opt/bin/curl -s -m 3 --connect-timeout 2 -o /dev/null --socks5-hostname 127.0.0.1:1082 "$url" 2>/dev/null && n=$((n+1))
    done
    [ "$n" -ge 1 ]
}

# --- качество канала ----------------------------------------------------------
# РКН научился не убивать сервер, а душить: соединение есть, проба проходит,
# но скорость падает в разы. Поэтому меряем реальную загрузку через SOCKS
# (3 МБ) и запоминаем КБ/с на сервер.
measure_speed() {
    out=$(/opt/bin/curl -s -m 20 --connect-timeout 4 --socks5-hostname 127.0.0.1:1082 \
            -o /dev/null -w '%{speed_download}' "$SPEED_URL" 2>/dev/null)
    kbps=$(printf '%.0f' "$(echo "${out:-0}" | awk '{print $1/1024}')" 2>/dev/null)
    [ "${kbps:-0}" -gt 0 ] || return 1
    echo "$kbps"
}

record_quality() {
    now=$(date +%s)
    { grep -v -F "$1 " "$QUALITY" 2>/dev/null; echo "$1 $2 $now"; } > "$QUALITY.tmp"
    mv "$QUALITY.tmp" "$QUALITY"
}

quality_of() {
    awk -v t="$1" '$1 == t { print $2 }' "$QUALITY" 2>/dev/null | tail -n 1
}

# Приоритет кандидатов: быстрые — выше, «прошёл проверку, но еле дышит» — в самый
# низ (как возможно скомпрометированный). Неизвестные — в середине.
rank_candidates() {
    : > "$WORK/rank"
    now=$(date +%s)
    while read -r tag; do
        [ -n "$tag" ] || continue
        qk=$(quality_of "$tag")
        qts=$(awk -v t="$tag" '$1 == t { print $3 }' "$QUALITY" 2>/dev/null | tail -n 1)
        if [ -z "$qk" ] || [ -z "$qts" ] || [ $((now - qts)) -gt 86400 ]; then
            score=700
        elif [ "$qk" -lt "$SLOW_KBPS" ]; then
            # тормозит — вниз, независимо от того, что проба проходит
            score=$((qk / 10))
        else
            score=$qk
        fi
        echo "$score $tag" >> "$WORK/rank"
    done < "$WORK/scan"
    sort -rn "$WORK/rank" -o "$WORK/rank" 2>/dev/null
}

# --- перезапуск Xray с предохранителями ---------------------------------------
restart_xray() {
    now=$(date +%s)
    last=$(cat "$WORK/last_restart" 2>/dev/null || echo 0)
    if [ "$last" -gt 0 ] 2>/dev/null && [ $((now - last)) -lt "$RESTART_GAP" ]; then
        sleep $(( RESTART_GAP - (now - last) ))
    fi
    : >> "$WORK/restarts"
    cut -d' ' -f1 "$WORK/restarts" 2>/dev/null | awk -v n="$(date +%s)" '$1 > n-300' > "$WORK/restarts.tmp" 2>/dev/null
    mv "$WORK/restarts.tmp" "$WORK/restarts" 2>/dev/null
    if [ "$(wc -l < "$WORK/restarts" 2>/dev/null | tr -d ' ')" -ge "$MAX_RESTARTS_5MIN" ]; then
        log "перезапусков Xray уже $MAX_RESTARTS_5MIN за 5 мин — не трогаю, нужен пересбор"
        evt "restart_denied" "больше $MAX_RESTARTS_5MIN за 5 мин"
        return 1
    fi
    date +%s >> "$WORK/restarts"
    date +%s > "$WORK/last_restart"
    /opt/etc/init.d/S24xray restart >/dev/null 2>&1
    return 0
}

# --- переключение ------------------------------------------------------------
switch_to() {
    tag="$1"
    cp "$CFG/05_routing.json" "$WORK/05_routing.prev" 2>/dev/null
    jq --arg t "$tag" '
        (.routing.rules[] | select((.outboundTag // "") | startswith("proxy"))) |= (.outboundTag = $t)
    ' "$CFG/05_routing.json" > "$WORK/05_routing.new" 2>/dev/null || return 1
    [ -s "$WORK/05_routing.new" ] || return 1
    cp "$WORK/05_routing.new" "$CFG/05_routing.json"
    if ! XRAY_LOCATION_ASSET="/opt/etc/xray/dat" /opt/sbin/xray run -test -confdir "$CFG" >/dev/null 2>&1; then
        [ -f "$WORK/05_routing.prev" ] && cp "$WORK/05_routing.prev" "$CFG/05_routing.json"
        log "конфиг с $tag не прошёл проверку — откат"
        return 1
    fi
    rm -f "$WORK/fallback_direct"
    restart_xray || { log "перезапуск запрещён предохранителем"; return 1; }
    i=0
    while [ "$i" -lt 6 ]; do
        sleep 2
        if probe; then
            log "переключились на $tag — туннель отвечает"
            evt "switch_ok" "$tag $ip"
            evt "tunnel_up" "$ip после смены"
            state_set up
            echo "$tag" > "$WORK/current"
            echo "$tag" > "$WORK/current_tag"
            rm -f "$WORK/down_since"
            # качество нового сервера — в фоне, чтобы не задерживать работу
            ( k=$(measure_speed); [ -n "$k" ] && { record_quality "$tag" "$k"; evt "quality" "$tag $k KB/s"; } ) \
                </dev/null >/dev/null 2>&1 &
            return 0
        fi
        i=$((i + 1))
    done
    log "переключились на $tag, но туннель молчит"
    return 1
}

# --- чёрный список ------------------------------------------------------------
is_blacklisted() {
    [ -s "$BLACKLIST" ] || return 1
    now=$(date +%s)
    while read -r t ts; do
        [ "$t" = "$1" ] || continue
        [ -n "$ts" ] && [ $((now - ts)) -lt 600 ] && return 0
    done < "$BLACKLIST"
    return 1
}

blacklist_add() {
    now=$(date +%s)
    { grep -v -F "$1 " "$BLACKLIST" 2>/dev/null; echo "$1 $now"; } > "$BLACKLIST.tmp"
    mv "$BLACKLIST.tmp" "$BLACKLIST"
}

# --- параллельный скан пула ---------------------------------------------------
alive_scan() {
    refresh_pool
    if [ ! -s "$POOL" ]; then : > "$WORK/scan"; echo 0; return 0; fi
    tmpd="$WORK/scan.d"
    rm -rf "$tmpd"; mkdir -p "$tmpd"
    n=0
    while read -r tag; do
        [ -n "$tag" ] || continue
        n=$((n + 1))
        (
            hp=$(host_port_of "$tag")
            h=${hp% *}
            p=${hp#* }
            [ -n "$h" ] || exit 0
            [ -n "$p" ] || p=443
            # резолвим сами: если DNS роутера икнул, curl вернёт 6 и сервер
            # будет выглядеть мёртвым, хотя он живой
            hip=$(resolve_host "$h")
            [ -n "$hip" ] || hip=$h
            port_open "$hip" "$p" && echo "$tag"
        ) > "$tmpd/$n" 2>/dev/null &
    done < "$POOL"
    wait
    cat "$tmpd"/* 2>/dev/null | sort -u > "$WORK/scan.new"
    mv "$WORK/scan.new" "$WORK/scan"
    rm -rf "$tmpd"
    wc -l < "$WORK/scan" 2>/dev/null | tr -d ' '
}

try_servers() {
    cur=$(current_tag)
    alive=$(alive_scan)
    evt "pool_scan" "живых по TCP: ${alive:-0}"
    if [ "${alive:-0}" -eq 0 ]; then
        # TCP-скан врёт нулём, когда РКН режет адреса пачкой: connect-timeout
        # короткий, все 13 серверов разом выглядят мёртвыми. 30.11.2026 из-за
        # этого сторож ушёл в полный пересбор подписки и потерял 2 минуты,
        # хотя туннель был жив. Даём скану второй шанс.
        log "скан пула дал 0 живых — перепроверяю через 5 с"
        sleep 5
        alive=$(alive_scan)
        evt "pool_rescan" "живых по TCP: ${alive:-0}"
        if [ "${alive:-0}" -eq 0 ]; then
            log "ни один сервер пула не отвечает по TCP"
            return 1
        fi
    fi
    rank_candidates
    tries=0
    while read -r score tag; do
        [ -n "$tag" ] || continue
        [ "$tag" = "$cur" ] && continue
        if [ "$tries" -ge 3 ]; then break; fi
        if is_blacklisted "$tag"; then
            log "$tag в чёрном списке — пропускаю"
            continue
        fi
        tries=$((tries + 1))
        log "пробую $tag (приоритет $score)"
        if switch_to "$tag"; then return 0; fi
        blacklist_add "$tag"
    done < "$WORK/rank"
    log "кандидаты не подошли — нужен пересбор"
    return 1
}

# --- сколько живых серверов ---------------------------------------------------
count_alive() {
    n=$(alive_scan)
    cp "$WORK/scan" "$ALIVE" 2>/dev/null
    echo "${n:-0}"
}

# --- главный цикл -------------------------------------------------------------
log "сторож запущен: проверка каждые ${TICK}с, простой до смены ${DOWN_GRACE}с, серверов $(refresh_pool; wc -l < "$POOL" 2>/dev/null)"
evt "keeper_start" "tick=${TICK} grace=${DOWN_GRACE} slow=${SLOW_KBPS}"
if [ -f "$WORK/fallback_direct" ]; then
    log "старт при включённом прямом выходе — возвращаю туннель полным пересбором"
    FORCE_SYNC=1 /opt/etc/xray/sub-sync.sh
fi
[ -f "$WORK/last_hour" ] || echo 0 > "$WORK/last_hour"
[ -f "$WORK/last_min5" ] || echo 0 > "$WORK/last_min5"
[ -f "$WORK/last_quality" ] || echo 0 > "$WORK/last_quality"
hour_start=$(cat "$WORK/last_hour" 2>/dev/null || echo 0)
min5_start=$(cat "$WORK/last_min5" 2>/dev/null || echo 0)
q_start=$(cat "$WORK/last_quality" 2>/dev/null || echo 0)
[ "$hour_start" -gt 0 ] 2>/dev/null || hour_start=$(date +%s)
[ "$min5_start" -gt 0 ] 2>/dev/null || min5_start=$(date +%s)
[ "$q_start" -gt 0 ] 2>/dev/null || q_start=$(date +%s)

# файл простоя мог остаться с прошлого запуска (или с прыжка часов) — начинаем чисто
rm -f "$WORK/down_since"

tick=0
fails=0
while [ $tick -lt $MAX_TICKS ]; do
    tick=$((tick + 1))
    now=$(date +%s)

    if probe; then
        if [ "$fails" -ge "$FAILS_TO_SWITCH" ]; then
            evt "tunnel_up" "$ip"
            log "туннель снова отвечает ($ip)"
        fi
        state_set up
        rm -f "$WORK/down_since" "$WORK/wan_fails"
        fails=0
        # routing мог переехать, а файл тега — нет (смена не подтвердилась сразу)
        if [ $((tick % 5)) -eq 0 ]; then
            cur_now=$(current_tag)
            if [ -n "$cur_now" ] && [ "$cur_now" != "$(cat "$WORK/current_tag" 2>/dev/null)" ]; then
                echo "$cur_now" > "$WORK/current_tag"
                evt "tag_sync" "$cur_now"
            fi
        fi
    else
        fails=$((fails + 1))
        [ -f "$WORK/down_since" ] || date +%s > "$WORK/down_since"
        downtime=$(( now - $(cat "$WORK/down_since" 2>/dev/null || echo "$now") ))
        # часы на роутере иногда прыгают (NTP) — отрицательный простой не считаем
        if [ "$downtime" -lt 0 ]; then
            date +%s > "$WORK/down_since"
            downtime=0
        fi
        if probe_sites; then
            log "один сайт молчит, остальные отвечают — считаем туннель живым"
            state_set up
            rm -f "$WORK/down_since"
            fails=0
        elif ! wan_up; then
            # переводим клиентов на прямой выход только после двух проверок подряд:
            # одна ложная «нет сети» стоила 10 минут без YouTube
            wf=$(( $(cat "$WORK/wan_fails" 2>/dev/null || echo 0) + 1 ))
            echo "$wf" > "$WORK/wan_fails"
            log "нет интернета у роутера (проверка $wf из 2)"
            evt "wan_down" "проверка $wf"
            if [ "$wf" -ge 2 ]; then
                log "интернета нет две проверки подряд — клиенты напрямую"
                apply_direct
            fi
            fails=0
        elif [ "$fails" -lt "$FAILS_TO_SWITCH" ] || [ "$downtime" -lt "$DOWN_GRACE" ]; then
            # ложная смерть: ждём полные DOWN_GRACE секунд, прежде чем рвать соединение
            log "туннель не отвечает ${downtime}с из ${DOWN_GRACE} (проба $fails) — жду, сервер не меняю"
        else
            state_set down "простой ${downtime}с"
            now_s=$(date +%s)
            last=$(cat "$WORK/last_switch" 2>/dev/null || echo 0)
            if [ $((now_s - last)) -lt "$ROTATE_COOLDOWN" ]; then
                log "смена сервера была $((now_s - last))с назад — пауза, чтобы не гонять Xray"
            else
                echo "$now_s" > "$WORK/last_switch"
                log "простой ${downtime}с — сервер считается мёртвым, переключаю"
                evt "switch_start" "было $(cat "$WORK/current_tag" 2>/dev/null), простой ${downtime}с"
                if ! try_servers; then
                    log "свободных серверов нет — обновляю подписку"
                    evt "sync_trigger" "пул пуст или не поднялся"
                    /opt/etc/xray/sub-sync.sh
                fi
            fi
            fails=0
        fi
    fi

    # раз в 10 минут — качество активного сервера и, если он просел, переезд
    if [ $((now - q_start)) -ge "$QUALITY_EVERY" ]; then
        q_start=$now
        echo "$now" > "$WORK/last_quality"
        act=$(cat "$WORK/current_tag" 2>/dev/null)
        if [ -n "$act" ]; then
            k=$(measure_speed)
            # «дёрганость»: сервер может быть быстрым, но часть запросов просто
            # виснет (РКН душит по-разному) — тогда видео дёргается, хотя проба жива
            pr_ok=0
            for i in 1 2 3 4 5; do
                /opt/bin/curl -s -m 4 -o /dev/null --socks5-hostname 127.0.0.1:1082 \
                    http://cp.cloudflare.com/generate_204 2>/dev/null && pr_ok=$((pr_ok + 1))
            done
            evt "flaky_check" "$act ok=${pr_ok}/5 speed=${k:-?}"
            if [ -n "$k" ]; then
                record_quality "$act" "$k"
                evt "quality" "$act $k KB/s"
                log "скорость $act: $k КБ/с (порог $SLOW_KBPS), отклик ${pr_ok}/5"
                # теряет пакеты — в тот же низ приоритетов, что и медленные
                if [ "$pr_ok" -le 3 ] && [ "$k" -ge "$SLOW_KBPS" ]; then
                    record_quality "$act" "$((k / 10))"
                    evt "flaky_demote" "$act ${pr_ok}/5"
                    log "$act дёргается (${pr_ok}/5) — опускаю в приоритете"
                fi
                if [ "$k" -lt "$SLOW_KBPS" ] || [ "$pr_ok" -le 3 ]; then
                    # сервер формально жив, но еле дышит: если есть кандидат заметно
                    # быстрее — уезжаем, и не чаще раза в 30 минут
                    lq=$(cat "$WORK/last_qswitch" 2>/dev/null || echo 0)
                    if [ $((now - lq)) -ge 1800 ]; then
                        alive_scan >/dev/null
                        rank_candidates
                        best=$(head -n 1 "$WORK/rank" 2>/dev/null)
                        bscore=${best%% *}
                        btag=${best#* }
                        worth=0
                        [ "${bscore:-0}" -gt $((k * 2)) ] && worth=1
                        # дёрганый сервер меняем на любой заведомо нормальный
                        [ "$pr_ok" -le 3 ] && [ "${bscore:-0}" -ge 700 ] && worth=1
                        if [ -n "$btag" ] && [ "$btag" != "$act" ] && [ "$worth" = 1 ]; then
                            echo "$now" > "$WORK/last_qswitch"
                            log "активный сервер плох ($k КБ/с, отклик ${pr_ok}/5) — переезжаю на $btag (≈$bscore)"
                            evt "slow_switch" "$act ${k}KB/s ok${pr_ok}/5 -> $btag"
                            switch_to "$btag"
                        fi
                    fi
                fi
            fi
        fi
    fi

    # раз в час — свежая подписка
    if [ $((now - hour_start)) -ge 3600 ]; then
        hour_start=$now
        echo "$now" > "$WORK/last_hour"
        log "плановое обновление подписки"
        /opt/etc/xray/sub-sync.sh
    fi

    # раз в 5 минут — если живых меньше пяти, обновляем подписку
    if [ $((now - min5_start)) -ge 300 ]; then
        min5_start=$now
        echo "$now" > "$WORK/last_min5"
        alive=$(count_alive)
        log "живых серверов: $alive"
        # Полный пересбор гасит Xray и стоит минуты простоя, поэтому он нужен
        # только когда работать реально не на чем: пул пуст или клиенты уже на
        # прямом выходе. «Мало живых» при живом туннеле — не повод рвать Xray
        # каждые 5 минут (30.11.2026 так и было: 0..3 живых по скану при 3 МБ/с).
        if [ "${alive:-0}" -eq 0 ] || [ -f "$WORK/fallback_direct" ]; then
            log "серверов мало или включён прямой выход — полный пересбор с перебором"
            evt "sync_force" "живых ${alive:-0}"
            FORCE_SYNC=1 /opt/etc/xray/sub-sync.sh
        fi
    fi

    # в провале проверяем чаще: пока туннель лежит, каждая секунда — простой
    if [ "$fails" -gt 0 ]; then sleep 3; else sleep $TICK; fi
done
