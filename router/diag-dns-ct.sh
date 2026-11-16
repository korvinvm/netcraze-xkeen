#!/bin/sh
PATH=/opt/bin:/opt/sbin:/bin:/sbin:/usr/bin:/usr/sbin:$PATH
echo "EjQBAAABAAAAAAAAAnlhA3J1AAABAAE=" | base64 -d > /tmp/q.bin

# Коннетрэк — единственный надёжный детектор ответа на этой прошивке:
# busybox socat читает ответ, но в файл его не отдаёт. Если в записи есть
# обратное направление (второй src=/sport= с packets>0) — ответ пришёл.

check() { # $1 = host:port, $2 = dport для поиска
  before=$(grep -c "dport=$2 " /proc/net/nf_conntrack 2>/dev/null)
  (cat /tmp/q.bin; sleep 2) | socat -T5 - "UDP:$1" >/dev/null 2>&1
  sleep 1
  echo "--- $1 (записей dport=$2 было $before)"
  grep "dport=$2 " /proc/net/nf_conntrack 2>/dev/null | tail -2
}

check 127.0.0.1:5354 5354
check 192.168.2.1:5354 5354
check 127.0.0.1:53 53
check 8.8.8.8:53 53
