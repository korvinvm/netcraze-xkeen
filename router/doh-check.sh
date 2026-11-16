#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "1.1.1.1 direct:  $(/opt/bin/curl -s -m 6 -o /dev/null -w '%{http_code} %{time_total}' -H 'accept: application/dns-json' 'https://1.1.1.1/dns-query?name=ya.ru&type=A')"
echo "1.1.1.1 tunnel:  $(/opt/bin/curl -s -m 8 -o /dev/null -w '%{http_code} %{time_total}' --socks5-hostname 127.0.0.1:1082 -H 'accept: application/dns-json' 'https://1.1.1.1/dns-query?name=ya.ru&type=A')"
echo "8.8.8.8 tunnel:  $(/opt/bin/curl -s -m 8 -o /dev/null -w '%{http_code} %{time_total}' --socks5-hostname 127.0.0.1:1082 -H 'accept: application/dns-json' 'https://8.8.8.8/dns-query?name=ya.ru&type=A')"
echo "1.0.0.1 direct:  $(/opt/bin/curl -s -m 6 -o /dev/null -w '%{http_code} %{time_total}' -H 'accept: application/dns-json' 'https://1.0.0.1/dns-query?name=ya.ru&type=A')"
