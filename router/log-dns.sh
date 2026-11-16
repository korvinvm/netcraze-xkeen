#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
grep -Ei "192\.168\.2\.145|udp:.*53|dokodemo|dns" /opt/var/log/xray/error.log | tail -25
echo "=== conntrack 5354 ==="
grep 'dport=5354 ' /proc/net/nf_conntrack | tail -3
