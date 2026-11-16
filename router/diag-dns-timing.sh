#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=" | base64 -d > /tmp/q.bin
echo "=== днс-вход: ответ придёт или нет, ждём 15 с ==="
(cat /tmp/q.bin; sleep 15) | socat -T20 - UDP:127.0.0.1:5354 >/tmp/ans1.bin 2>/dev/null
echo "байт в файле: $(wc -c < /tmp/ans1.bin)"
grep 'dport=5354 ' /proc/net/nf_conntrack | tail -2
echo "=== сколько живёт запрос до ответа: три попытки по 15 с ==="
for i in 1 2 3; do
  (cat /tmp/q.bin; sleep 15) | socat -T20 - UDP:127.0.0.1:5354 >/tmp/ans.bin 2>/dev/null
  echo "попытка $i: $(wc -c < /tmp/ans.bin) байт"
done
echo "=== доступен ли DoH-апстрим из 07_dns.json с роутера ==="
echo "8.8.8.8/dns-query: $(/opt/bin/curl -s -m 8 -o /dev/null -w '%{http_code}' -H 'accept: application/dns-json' 'https://8.8.8.8/dns-query?name=ya.ru&type=A')"
echo "через туннель:      $(/opt/bin/curl -s -m 10 -o /dev/null -w '%{http_code}' --socks5-hostname 127.0.0.1:1082 -H 'accept: application/dns-json' 'https://8.8.8.8/dns-query?name=ya.ru&type=A')"
echo "cloudflare DoH:     $(/opt/bin/curl -s -m 8 -o /dev/null -w '%{http_code}' -H 'accept: application/dns-json' 'https://1.1.1.1/dns-query?name=ya.ru&type=A')"
echo "=== TCP-53 на входе (должен тоже работать) ==="
printf 'EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=' | base64 -d | timeout 8 /opt/bin/nc 127.0.0.1 5354 >/tmp/tcp.bin 2>/dev/null &
sleep 8; echo "tcp ответ: $(wc -c < /tmp/tcp.bin) байт"
