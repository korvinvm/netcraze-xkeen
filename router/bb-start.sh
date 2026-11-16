#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
chmod 755 /opt/etc/xray/net-blackbox.sh /opt/etc/init.d/S97netblackbox
/opt/etc/init.d/S97netblackbox start
sleep 75
echo "--- log ---"
cat /opt/var/log/net-blackbox.log 2>/dev/null
echo "--- procs ---"
for p in /proc/[0-9]*/cmdline; do c=$(tr '\0' ' ' < "$p" 2>/dev/null); case "$c" in *net-blackbox*) echo "$p -> $c";; esac; done
