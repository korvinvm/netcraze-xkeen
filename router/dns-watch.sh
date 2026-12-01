#!/bin/sh
# DNS-сторож: следит, что слушатель Xray :5354 жив и что процесс xray на месте.
# keeper.sh смотрит сквозной выход через socks и такой отказ не видит: 11.11.2026
# весь UDP из LAN отбивался, хотя туннель числился здоровым.
#
#   жив            — молчит
#   2 провала      — перезапуск /opt/etc/init.d/S24xray
#   после 2 неудач — fail-open: DNS клиентов уходит к резолверу роутера
#                    (dns-failopen.sh on), чтобы имена работали хоть как-то
#   4 перезапуска  — обновление подписки /opt/etc/xray/sub-sync.sh
#   слушатель вернулся — fail-open снимается сразу
#
# DRY=1 — только пишет в лог, ничего не перезапускает.

TICK=${TICK:-5}
DNP=${DNP:-5354}          # порт DNS-входа Xray
LOG=/opt/var/log/dns-watch.log
PIDF=/opt/var/run/dnswatch.pid
LOCK=/opt/var/run/dnswatch.lock
FAILOPEN=/opt/etc/xray/dns-failopen.sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
export PATH

trap '' HUP

[ -d /opt/var/log ] || mkdir -p /opt/var/log
[ -d /opt/var/run ] || mkdir -p /opt/var/run

# один экземпляр на роутер: mkdir атомарен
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

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') [dns-watch] $*" >> "$LOG"
    if [ "$(wc -l < "$LOG")" -gt 2000 ]; then
        tail -n 1500 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
    fi
}

listener_ok() {
    netstat -tuln 2>/dev/null | grep -q ":$DNP"
}

# --- работает ли DNS для клиентов на самом деле ------------------------------
# Слушатель в netstat ничего не доказывает: 16.11.2026 порт :5354 слушал, Xray был жив,
# а DNS-модуль уходил в DoH 8.8.8.8, получал таймаут 4 с, потом второй апстрим — ещё 4 с,
# и клиенты LAN оставались без имён («интернет отвалился на неткрейзе»). keeper и проверка
# слушателя видят такое как «всё хорошо», потому что имена проксируемых сайтов резолвит
# сервер подписки, а не роутер.
# Поэтому раз в 30 с проверяем сам апстрим из 07_dns.json: отвечает ли DoH-резолвер.
DNS_UP=${DNS_UP:-https://1.1.1.1/dns-query?name=ya.ru&type=A}
QF=/opt/var/xray-sub/q.bin
# Проверяем ровно тот путь, которым ходят клиенты: DoH через SOCKS-вход Xray.
# Прямой curl к 1.1.1.1 отвечает всегда (у роутера есть свой интернет) и врёт:
# клиенты в это время получают таймаут, потому что их DNS идёт через туннель.
upstream_ok() {
    code=$(/opt/bin/curl -s -m 4 --connect-timeout 2 --socks5-hostname 127.0.0.1:1082 \
            -o /dev/null -w '%{http_code}' -H 'accept: application/dns-json' "$DNS_UP" 2>/dev/null)
    [ "$code" = "200" ]
}

proc_ok() {
    # pgrep -f 'xray run' на этой прошивке периодически не находит живой процесс
    # (ложные «процесс xray не найден» в логе), поэтому смотрим /proc напрямую.
    # Важно: argv[0] у Xray — просто "xray", без пути, поэтому шаблон без "*/".
    for d in /proc/[0-9]*; do
        case "$(tr '\0' ' ' < "$d/cmdline" 2>/dev/null)" in
            xray\ run*|*/xray\ run*) return 0 ;;
        esac
    done
    return 1
}

fails=0
restarts=0
opened=0
tick=0
ANSWERS=1
# Гистерезис fail-open. 30.11.2026 DNS мигал между резолвером роутера и Xray
# 43 раза за полчаса: одного таймаута DoH хватало, чтобы увести имена мимо
# туннеля, а одного ответа — чтобы вернуть. Клиенты в это время видели
# «интернет отвалился» даже при живом туннеле.
OPEN_AFTER=${OPEN_AFTER:-3}     # провалов подряд по 5 с (15 с), потом fail-open
CLOSE_AFTER=${CLOSE_AFTER:-3}   # успехов подряд (15 с), потом назад в туннель
COOLDOWN=${COOLDOWN:-30}        # пауза после возврата — защита от мигания
ok_streak=0
closed_at=0
ANSWERS_EVERY=${ANSWERS_EVERY:-6}   # проверять реальный ответ раз в 6 тиков (30 с)
# что спрашиваем у резолвера (ya.ru A) — файл готовим один раз
if [ ! -s "$QF" ] && command -v base64 >/dev/null 2>&1; then
    mkdir -p "$(dirname "$QF")"
    echo "EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=" | base64 -d > "$QF" 2>/dev/null
fi
log "запущен: проверка каждые ${TICK}с (слушатель :$DNP + процесс xray + DoH-апстрим)${DRY:+, DRY=$DRY}"

while true; do
    # в состоянии «не отвечает» проверяем каждый тик: восстановление ловим за 5 с,
    # а не за полминуты ожидания следующего замера
    if [ $((tick % ANSWERS_EVERY)) -eq 0 ] || [ "$ANSWERS" = "0" ] || [ "$opened" = "1" ]; then
        if upstream_ok; then ANSWERS=1; else ANSWERS=0; fi
    fi

    if listener_ok && proc_ok && [ "$ANSWERS" = "1" ]; then
        if [ "$fails" -gt 0 ]; then
            log "DNS снова жив (было $fails провалов подряд)"
        fi
        ok_streak=$((ok_streak + 1))
        if [ "$opened" = "1" ]; then
            if [ "$ok_streak" -ge "$CLOSE_AFTER" ]; then
                if [ "$DRY" = "1" ]; then
                    log "DRY: снял бы fail-open"
                else
                    [ -x "$FAILOPEN" ] && "$FAILOPEN" off
                fi
                opened=0
                closed_at=$(date +%s)
            elif [ "$ok_streak" = "1" ]; then
                log "DoH снова отвечает — жду $CLOSE_AFTER успехов подряд, fail-open пока держу"
            fi
        fi
        fails=0
        restarts=0
    else
        fails=$((fails + 1))
        ok_streak=0
        need_restart=0
        if ! proc_ok; then
            log "провал $fails: процесс xray не найден"
            need_restart=1
        elif ! listener_ok; then
            log "провал $fails: нет слушателя :$DNP"
            need_restart=1
        else
            log "провал $fails: слушатель :$DNP есть, но DoH-апстрим не отвечает ($DNS_UP)"
            ANSWERS=0
            # Перезапуск Xray здесь НЕ лечит: сервер мёртв, DoH придёт по тому же
            # мёртвому туннелю. 29.11.2026 такой перезапуск шёл каждые 15-20 с,
            # поднимал Xray заново без сервера и растянул обрыв на 16 минут.
            # Вместо этого сразу возвращаем клиентам имена: DNS идёт к резолверу
            # роутера, ломаются только проксируемые сайты, а не «весь интернет».
            if [ "$fails" -ge "$OPEN_AFTER" ] && [ "$opened" = "0" ] &&                [ $(( $(date +%s) - closed_at )) -ge "$COOLDOWN" ]; then
                if [ "$DRY" = "1" ]; then
                    log "DRY: включил бы fail-open DNS"
                else
                    log "туннель мёртв — включаю fail-open DNS, имена идут к резолверу роутера"
                    [ -x "$FAILOPEN" ] && "$FAILOPEN" on
                    evt "dns_failopen" "on: DoH через туннель не отвечает"
                fi
                opened=1
            fi
        fi
        # keeper.sh меняет сервер сам и в этот момент гасит и поднимает Xray.
        # Если влезть своим restart, второй перезапуск убивает только что
        # поднятый конфиг: 30.11.2026 09:13 так растянуло обрыв с 20 до 89 с.
        if [ "$fails" -ge 2 ] && [ "$need_restart" = "1" ]; then
            kr_last=$(cat /opt/var/xray-sub/last_restart 2>/dev/null || echo 0)
            if [ -f /opt/var/xray-sub/down_since ] ||                { [ "${kr_last:-0}" -gt 0 ] 2>/dev/null && [ $(( $(date +%s) - kr_last )) -lt 90 ]; }; then
                log "сменой сервера занят keeper.sh — свой перезапуск Xray не делаю"
                need_restart=0
                fails=0
            fi
        fi
        if [ "$fails" -ge 2 ] && [ "$need_restart" = "1" ]; then
            if [ "$DRY" = "1" ]; then
                log "DRY: перезапустил бы /opt/etc/init.d/S24xray"
            else
                log "перезапускаю Xray (/opt/etc/init.d/S24xray restart)"
                /opt/etc/init.d/S24xray restart >> "$LOG" 2>&1
            fi
            restarts=$((restarts + 1))
            fails=0
            sleep 6
            if ! listener_ok && [ "$restarts" -ge 1 ] && [ "$opened" = "0" ]; then
                if [ "$DRY" = "1" ]; then
                    log "DRY: включил бы fail-open DNS"
                else
                    log "Xray не поднимается — включаю fail-open DNS, чтобы имена работали"
                    [ -x "$FAILOPEN" ] && "$FAILOPEN" on
                fi
                opened=1
            fi
            if [ "$restarts" -ge 4 ]; then
                if [ "$DRY" = "1" ]; then
                    log "DRY: обновил бы подписку (/opt/etc/xray/sub-sync.sh)"
                else
                    log "четыре перезапуска не помогли — обновляю подписку"
                    /opt/etc/xray/sub-sync.sh >> "$LOG" 2>&1
                fi
                restarts=0
            fi
        fi
    fi
    tick=$((tick + 1))
    sleep "$TICK"
done
