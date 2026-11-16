#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== 03_inbounds.json ==="
cat /opt/etc/xray/configs/03_inbounds.json
echo
echo "=== теги и протоколы в outbounds ==="
jq -r '.outbounds[] | "\(.tag)  proto=\(.protocol)"' /opt/etc/xray/configs/04_outbounds.json
echo "=== есть ли отдельный файл с dns-out ==="
grep -l 'dns-out' /opt/etc/xray/configs/*.json
echo "=== 05_routing.json ==="
cat /opt/etc/xray/configs/05_routing.json
echo "=== версия xray ==="
/opt/sbin/xray version 2>/dev/null | head -3
