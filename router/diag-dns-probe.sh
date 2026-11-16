#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=" | base64 -d > /tmp/q.bin
probe() {
  rm -f /tmp/ans.bin
  (cat /tmp/q.bin; sleep 4) | socat -T8 - UDP:"$1" > /tmp/ans.bin 2>/dev/null
  echo "$1 -> $(wc -c < /tmp/ans.bin) байт, rcode/flags: $(od -t x1 -N 6 /tmp/ans.bin 2>/dev/null | head -1)"
}
echo "=== 5354 (dns-in Xray) ==="
probe 127.0.0.1:5354
probe 192.168.2.1:5354
echo "=== 53 (dnsmasq роутера) ==="
probe 127.0.0.1:53
probe 192.168.2.1:53
echo "=== 8.8.8.8:53 напрямую с роутера ==="
probe 8.8.8.8:53
