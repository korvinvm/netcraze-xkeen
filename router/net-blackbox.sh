#!/bin/sh
# net-blackbox.sh — «чёрный ящик» сети: раз в минуту пишет одну строку с числами.
#
# Зачем: каждый разбор обрыва (13.11, 14.11, 16.11) начинался с раскопок постфактум
# и упирался в «а что там было в тот момент — неизвестно». Сторожа лечат, но не
# рассказывают историю. Этот скрипт ничего не чинит: он только фиксирует, какой
# слой умер первым — WAN, туннель, DNS или перехват LAN.
#
# Строка: время | вердикт | wan= | tun= | dns=0/1 | xray=0/1 | lan=пакеты/байты
#   OK        — туннель отвечает и его адрес не равен провайдерскому
#   NO_TUNNEL — socks молчит ИЛИ отдаёт ISP-адрес (залип в direct/fail-open)
#   NO_WAN    — прямой выход не отвечает: линия/шлюз провайдера
#   NO_DNS    — нет слушателя :5354 (LAN-клиенты останутся без имён)
#
# Пишем всегда при смене вердикта и раз в 5 минут как «пульс».
# Время в логе — роутерное (MSK), ноут на UTC+4: разница 1 час.
#
#   запуск: /opt/etc/init.d/S97netblackbox start

TICK=${TICK:-60}
LOG=/opt/var/log/net-blackbox.log
LOCK=/opt/var/run/netblackbox.lock
HEARTBEAT=${HEARTBEAT:-5}          # каждый N-й тик писать пульс
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
export PATH

trap '' HUP

[ -d /opt/var/log ] || mkdir -p /opt/var/log
[ -d /opt/var/run ] || mkdir -p /opt/var/run

# один экземпляр: mkdir атомарен
if ! mkdir "$LOCK" 2>/dev/null; then
    other=$(cat "$LOCK/pid" 2>/dev/null)
    if [ -n "$other" ] && kill -0 "$other" 2>/dev/null; then
        exit 0
    fi
    rm -rf "$LOCK"
    mkdir "$LOCK" 2>/dev/null || exit 0
fi
echo $$ > "$LOCK/pid"
trap 'rm -rf "$LOCK"' EXIT INT TERM

rotate() {
    if [ "$(wc -l < "$LOG" 2>/dev/null || echo 0)" -gt 4000 ]; then
        tail -n 2500 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
    fi
}

xray_alive() {
    for p in /proc/[0-9]*/cmdline; do
        case "$(tr '\0' ' ' < "$p" 2>/dev/null)" in
            "xray run"*) return 0 ;;
        esac
    done
    return 1
}

lan_counters() {
    iptables -t nat -L lanxray -n -v 2>/dev/null |
        awk '$1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ {p+=$1; b+=$2} END {printf "%d/%d", p, b}'
}

last_verdict=""
tick=0
while :; do
    tick=$((tick + 1))

    wan=$(/opt/bin/curl -s -m 6 https://api.ipify.org 2>/dev/null | tr -d '\r\n ')
    tun=$(/opt/bin/curl -s -m 8 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org 2>/dev/null | tr -d '\r\n ')

    dns=0
    netstat -tuln 2>/dev/null | grep -q ':5354' && dns=1

    xray=0
    xray_alive && xray=1

    lan=$(lan_counters)

    if [ "$dns" = "0" ] && [ "$xray" = "1" ]; then
        verdict=NO_DNS
    elif [ -z "$wan" ]; then
        verdict=NO_WAN
    elif [ -z "$tun" ] || [ "$tun" = "$wan" ]; then
        verdict=NO_TUNNEL
    else
        verdict=OK
    fi

    if [ "$verdict" != "$last_verdict" ] || [ $((tick % HEARTBEAT)) -eq 0 ] || [ "$verdict" != "OK" ]; then
        echo "$(date '+%Y-%m-%d %H:%M:%S') $verdict wan=${wan:-none} tun=${tun:-none} dns=$dns xray=$xray lan=$lan" >> "$LOG"
        rotate
        last_verdict=$verdict
    fi

    sleep "$TICK"
done
