#!/bin/sh
# Биссекция: кто виноват — вход dns-in или DNS-модуль Xray (outbound dns-out).
# Вариант A: dns-in -> direct, адрес 1.1.1.1:53 (мимо DNS-модуля).
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
CFG=/opt/etc/xray/configs
TS=$(date +%Y%m%d-%H%M%S)

cp "$CFG/03_inbounds.json" "$CFG/03_inbounds.json.bak-$TS"
cp "$CFG/05_routing.json" "$CFG/05_routing.json.bak-$TS"

echo "=== A: 8.8.8.8 -> 1.1.1.1 в dns-in, правило dns-in -> direct ==="
sed -i 's/"address": "8.8.8.8"/"address": "1.1.1.1"/' "$CFG/03_inbounds.json"
jq '.routing.rules[0].outboundTag = "direct"' "$CFG/05_routing.json" > /tmp/r.json && mv /tmp/r.json "$CFG/05_routing.json"
jq -c '.routing.rules[0]' "$CFG/05_routing.json"

XRAY_LOCATION_CONFDIR=$CFG /opt/sbin/xray run -test 2>&1 | tail -2
/opt/etc/init.d/S24xray restart 2>&1 | tail -2
sleep 12

echo "=== проба (10 с) ==="
echo "EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=" | base64 -d > /tmp/q.bin
(cat /tmp/q.bin; sleep 10) | socat -T15 - UDP:127.0.0.1:5354 >/tmp/ans.bin 2>/dev/null
echo "ответ: $(wc -c < /tmp/ans.bin) байт"
od -t x1 -N 16 /tmp/ans.bin 2>/dev/null
grep 'dport=5354 ' /proc/net/nf_conntrack | tail -1
echo "=== лог ==="
tail -n 10 /opt/var/log/xray/error.log
