#!/usr/bin/env bash
# Every automated check. Needs rojo, lune, selene and stylua on PATH.
set -uo pipefail
cd "$(dirname "$0")/.."
status=0
rm -f build/test-*.log
rojo build -o build/DeliveryRush.rbxl || exit 1
stylua --check src || status=1
selene src || status=1
# independent parts, so they run side by side; each writes build/<part>.log
pids=""
for t in "world map" "world handling" "world jobs" integration journey feel career events night soak driving raids; do
	lune run tests/$t > "build/test-${t/ /-}.log" 2>&1 &
	pids="$pids $!"
done
for p in $pids; do wait "$p" || status=1; done
grep -E "FAIL|SCRIPT ERROR|passed|Stack Begin" build/test-*.log
[ $status = 0 ] && echo "ALL CHECKS PASSED" || echo "CHECKS FAILED"
exit $status
