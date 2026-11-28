#!/bin/sh
echo "== procs"
ps w | grep '[x]rayguard\|[k]eeper\|[d]ns-watch\|[x]ray run' | head
echo "== xray log dns errors"
ls /opt/var/log/ | head -20
grep -i 'dns' /opt/var/log/xray/*.log 2>/dev/null | tail -5
echo "== guard log file"
ls -l /opt/var/log/ | grep -i 'guard\|keeper'
tail -5 /opt/var/log/xray-keeper.log 2>/dev/null
echo "== sub url persisted"
grep -n 'SUB_URL=' /opt/etc/xray/sub-sync.sh | head -2
echo "== boot: init script enabled"
ls -l /opt/etc/init.d/S99xrayguard
