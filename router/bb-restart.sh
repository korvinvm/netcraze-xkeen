#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
/opt/etc/init.d/S97netblackbox stop
for p in $(ps | awk '/net-blackbox\.sh/ && !/awk/ {print $1}'); do kill -9 "$p" 2>/dev/null; done
rm -rf /opt/var/run/netblackbox.lock
sleep 1
/opt/etc/init.d/S97netblackbox start
sleep 70
echo "--- log ---"
tail -n 5 /opt/var/log/net-blackbox.log
echo "--- counters raw ---"
iptables -t nat -L lanxray -n -v | head -6
