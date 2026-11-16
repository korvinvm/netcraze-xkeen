#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== роутерное время ==="; date
echo "=== чёрный ящик, последние 30 строк ==="
tail -n 30 /opt/var/log/net-blackbox.log
echo "=== dns-watch, последние 10 ==="
tail -n 10 /opt/var/log/dns-watch.log
echo "=== sub/keeper: смена сервера ==="
grep -E "переключ|смена|текущий сервер|FORCE|мёртв|живых серверов: 0" /opt/var/log/xray-sub.log | tail -12
echo "=== xray errors ==="
tail -n 10 /opt/var/log/xray/error.log
