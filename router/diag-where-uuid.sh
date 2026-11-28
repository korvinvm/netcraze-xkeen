#!/bin/sh
echo "== occurrences of old uuid"
grep -rln '254305ad-65c9-4e84-b29d-66b9722e816b' /opt/etc/xray /opt/etc/init.d 2>/dev/null
echo "== files in /opt/etc/xray"
ls /opt/etc/xray/
echo "== init scripts"
ls /opt/etc/init.d/ | grep -i xray
echo "== guard ps"
ps w | grep '[x]rayguard\|[s]ub-sync\|[h]ealth\|[d]ns-watch' | head -10
echo "== configs dir"
ls /opt/etc/xray/configs/
echo "== 04_outbounds head"
head -c 300 /opt/etc/xray/configs/04_outbounds.json 2>/dev/null; echo
echo "== current tag"
cat /opt/var/xray-sub/current_tag 2>/dev/null; echo
echo "== fallback marker"
cat /opt/var/xray-sub/fallback_direct 2>/dev/null; echo
