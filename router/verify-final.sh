#!/bin/sh
echo "== guard log"
tail -12 /opt/var/log/xray-sub.log 2>/dev/null
echo "== dns raw query to 5354"
/opt/bin/curl -s -m 10 -o /dev/null -w 'ipv4=%{http_code}\n' "http://127.0.0.1:5354/dns-query?name=ya.ru&type=A" -H 'accept: application/dns-json' 2>/dev/null
echo "== resolve via router resolver"
nslookup ya.ru 127.0.0.1 2>&1 | tail -5
echo "== exit by name through tunnel"
/opt/bin/curl -s -m 15 --socks5-hostname 127.0.0.1:1082 https://www.youtube.com/generate_204 -o /dev/null -w 'yt=%{http_code}\n'
/opt/bin/curl -s -m 15 --socks5-hostname 127.0.0.1:1082 https://api.ipify.org; echo
