#!/bin/sh
# Почему DoH не работал: DNS-модуль Xray ходил за DoH через прокси-аутбаунд (первый в списке),
# и TLS-хендшейк до 1.1.1.1 через туннель не укладывался в 4 с. Напрямую с роутера
# 1.1.1.1/dns-query отвечает 200 за 0.1 с. Отправляем только DoH-трафик напрямую.
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
CFG=/opt/etc/xray/configs
TS=$(date +%Y%m%d-%H%M%S)
cp "$CFG/05_routing.json" "$CFG/05_routing.json.bak-$TS"

jq '.routing.rules |= (
      [ .[0] ]
      + [{ "type": "field",
           "ip": ["1.1.1.1/32", "1.0.0.1/32"],
           "port": "443",
           "outboundTag": "direct" }]
      + .[1:]
    )' "$CFG/05_routing.json" > /tmp/r.json && mv /tmp/r.json "$CFG/05_routing.json"

echo "=== первые три правила ==="
jq -c '.routing.rules[0:3][]' "$CFG/05_routing.json"
XRAY_LOCATION_CONFDIR=$CFG /opt/sbin/xray run -test 2>&1 | tail -2
: > /opt/var/log/xray/error.log
( trap '' HUP; sleep 2; /opt/etc/init.d/S24xray restart >/dev/null 2>&1 ) </dev/null >/dev/null 2>&1 &
echo "перезапуск в фоне"
