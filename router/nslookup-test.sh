#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "=== nslookup -port=5354 (боевой вход) ==="
/opt/bin/nslookup -port=5354 -timeout=3 ya.ru 127.0.0.1 2>&1 | head -10
echo "=== nslookup -port=5399 (мёртвый порт, негативный контроль) ==="
/opt/bin/nslookup -port=5399 -timeout=3 ya.ru 127.0.0.1 2>&1 | head -6
echo "=== код возврата обоих ==="
/opt/bin/nslookup -port=5354 -timeout=3 ya.ru 127.0.0.1 >/dev/null 2>&1; echo "5354 rc=$?"
/opt/bin/nslookup -port=5399 -timeout=3 ya.ru 127.0.0.1 >/dev/null 2>&1; echo "5399 rc=$?"
