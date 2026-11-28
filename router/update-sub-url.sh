#!/bin/sh
# Switch the router's VLESS subscription to the new UUID and start a sync detached.
OLD='254305ad-65c9-4e84-b29d-66b9722e816b'
NEW='43b9f200-05bf-4790-8ebc-1ffbd50fc37f'
S=/opt/etc/xray/sub-sync.sh

cp "$S" "$S.bak-urlswitch-$(date +%Y%m%d-%H%M%S)" 2>/dev/null
sed -i "s|$OLD|$NEW|g" "$S"
echo "== sub url now:"
grep -n 'SUB_URL=' "$S" | head -3

echo "== stopping guard so two syncs do not race"
/opt/etc/init.d/S99xrayguard stop 2>&1 | head -3
sleep 1
ps w | grep -c '[x]rayguard'

echo "== sanity: new subscription reachable from the router?"
/opt/bin/curl --noproxy '*' -s -m 20 -A 'v2rayN/6.31' -H 'Cache-Control: no-cache' \
  "https://sub.conn-liberty.net/connection/subs/$NEW" -o /tmp/nsub.json -w 'http=%{http_code} bytes=%{size_download}\n'
head -c 80 /tmp/nsub.json; echo
rm -f /tmp/nsub.json

echo "== launching sync detached"
( trap '' HUP; sleep 2; /opt/etc/xray/sub-sync.sh > /opt/var/log/sync-manual.log 2>&1 ) </dev/null >/dev/null 2>&1 &
echo launched
