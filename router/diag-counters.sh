#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== lanxray counters ==="
iptables -t nat -L lanxray -n -v
echo "=== conntrack по udp/53 от ноутбука ==="
grep -c 'dport=53' /proc/net/nf_conntrack 2>/dev/null
grep 'dport=53' /proc/net/nf_conntrack 2>/dev/null | tail -5
echo "=== чёрный ящик ==="
tail -n 4 /opt/var/log/net-blackbox.log
