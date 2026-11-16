#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "xray uptime: $(for p in /proc/[0-9]*/cmdline; do c=$(tr '\0' ' ' < "$p" 2>/dev/null); case "$c" in "xray run"*) echo pid $(echo $p|cut -d/ -f3);; esac; done)  $(date)"
echo "=== error.log ==="
tail -n 25 /opt/var/log/xray/error.log
echo "=== файлы 07_dns ==="
ls -l /opt/etc/xray/configs/07_dns.json
