#!/bin/sh
echo "== who edits lanxray / multiport"
grep -rn 'multiport\|lanxray' /opt/etc/xray/*.sh /opt/etc/init.d/S99xrayguard /opt/etc/init.d/S24xray 2>/dev/null | grep -v 'zz-guest' | head -30
echo "== cleanup.sh on box?"
ls -l /opt/etc/xray/*.sh | head -20
echo "== 61219 listener"
netstat -tln 2>/dev/null | grep 61219
