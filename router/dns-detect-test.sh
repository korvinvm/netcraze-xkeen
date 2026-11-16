#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
# снимаем временное правило проверки
iptables -t nat -D PREROUTING -s 192.168.2.0/24 -p udp --dport 5399 -j REDIRECT --to-ports 5354 2>/dev/null
echo "временное правило снято: $(iptables -t nat -L PREROUTING -n | grep -c 5399) совпадений"

# строим запрос ya.ru A
echo "EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=" | base64 -d > /tmp/q.bin

echo "=== 1) TCP-DNS на 5354 (2 байта длины + запрос) ==="
{
  printf '\000\030'
  cat /tmp/q.bin
} > /tmp/qtcp.bin
wc -c < /tmp/qtcp.bin
socat -T6 - TCP:127.0.0.1:5354 < /tmp/qtcp.bin > /tmp/atcp.bin 2>/dev/null
echo "TCP ответ: $(wc -c < /tmp/atcp.bin) байт"
od -t x1 -N 8 /tmp/atcp.bin 2>/dev/null

echo "=== 2) UDP + conntrack ==="
before=$(grep 'dport=5354 ' /proc/net/nf_conntrack 2>/dev/null | wc -l)
(cat /tmp/q.bin; sleep 3) | socat -T6 - UDP:127.0.0.1:5354 >/dev/null 2>&1
sleep 1
echo "записей было $before, стало $(grep 'dport=5354 ' /proc/net/nf_conntrack 2>/dev/null | wc -l)"
grep 'dport=5354 ' /proc/net/nf_conntrack 2>/dev/null | tail -1 | grep -q UNREPLIED && echo "вердикт: БЕЗ ОТВЕТА" || echo "вердикт: ОТВЕТ ЕСТЬ"

echo "=== 3) лог xray ==="
tail -n 5 /opt/var/log/xray/error.log
