#!/bin/sh
# Финальная проверка того, что видит обычный клиент LAN: REDIRECT udp/53 -> :5354.
# Порт 5399 используется как подставной, потому что happ на ноутбуке перехватывает
# именно 53 и до роутера такие запросы не доходят.
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
iptables -t nat -D PREROUTING -s 192.168.2.0/24 -p udp --dport 5399 -j REDIRECT --to-ports 5354 2>/dev/null
iptables -t nat -I PREROUTING 1 -s 192.168.2.0/24 -p udp --dport 5399 -j REDIRECT --to-ports 5354
echo "правило-двойник :5399 -> :5354 поставлено"
echo "=== состояние ==="
echo "wantunnel=$(/opt/bin/curl -s -m 8 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org)"
echo "wan=$(/opt/bin/curl -s -m 6 https://api.ipify.org)"
tail -n 2 /opt/var/log/net-blackbox.log
