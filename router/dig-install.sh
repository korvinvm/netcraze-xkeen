#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== установка bind-dig (нужен для честной проверки DNS-ответа) ==="
opkg install bind-dig 2>&1 | tail -6
echo "=== dig есть? ==="
command -v dig
echo "=== боевой вход 5354 ==="
dig +short +time=3 +tries=1 -p 5354 @127.0.0.1 ya.ru 2>&1 | head -5
echo "rc=$?"
echo "=== негативный контроль: порт 5399 ==="
dig +short +time=3 +tries=1 -p 5399 @127.0.0.1 ya.ru 2>&1 | head -5
echo "rc=$?"
