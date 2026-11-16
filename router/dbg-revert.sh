#!/bin/sh
# Возвращаем исходный вид dns-in (8.8.8.8) и правило dns-in -> dns-out,
# оставляем debug-лог, перезапускаем отвязанно, чтобы увидеть, что делает DNS-модуль.
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
CFG=/opt/etc/xray/configs

jq '.inbounds = [.inbounds[] | if .tag == "dns-in" then .settings.address = "8.8.8.8" else . end]' \
   "$CFG/03_inbounds.json" > /tmp/i.json && mv /tmp/i.json "$CFG/03_inbounds.json"
jq '.routing.rules[0].outboundTag = "dns-out"' "$CFG/05_routing.json" > /tmp/r.json && mv /tmp/r.json "$CFG/05_routing.json"

echo "dns-in: $(jq -c '.inbounds[]|select(.tag=="dns-in")|.settings' "$CFG/03_inbounds.json")"
echo "правило: $(jq -c '.routing.rules[0]' "$CFG/05_routing.json")"
XRAY_LOCATION_CONFDIR=$CFG /opt/sbin/xray run -test 2>&1 | tail -2
: > /opt/var/log/xray/error.log
( trap '' HUP; sleep 2; /opt/etc/init.d/S24xray restart >/dev/null 2>&1 ) </dev/null >/dev/null 2>&1 &
echo "перезапуск в фоне"
