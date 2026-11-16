#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== 01_log.json ==="
cat /opt/etc/xray/configs/01_log.json
echo "=== хвост 05_routing.json (последнее правило) ==="
tail -20 /opt/etc/xray/configs/05_routing.json
echo "=== 07_dns.json ==="
cat /opt/etc/xray/configs/07_dns.json
echo "=== xray: чем запущен ==="
cat /proc/15387/cmdline 2>/dev/null | tr '\0' ' '; echo
echo "=== S24xray ==="
head -20 /opt/etc/init.d/S24xray
