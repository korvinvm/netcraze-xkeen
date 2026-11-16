#!/bin/sh
# убираем временное правило-двойник, которое ставили для проверки
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
iptables -t nat -D PREROUTING -s 192.168.2.0/24 -p udp --dport 5399 -j REDIRECT --to-ports 5354 2>/dev/null
echo "правило 5399 снято, осталось: $(iptables -t nat -L PREROUTING -n | grep -c 5399)"
echo "=== боевые правила перехвата ==="
iptables -t nat -L lanxray -n -v | head -6
echo "=== сторож DNS ==="
/opt/etc/init.d/S98dnswatch status 2>&1 | head -2
tail -n 2 /opt/var/log/dns-watch.log
echo "=== чёрный ящик ==="
tail -n 2 /opt/var/log/net-blackbox.log
