#!/usr/bin/env bash
# Every automated check. Needs rojo, lune, selene and stylua on PATH.
set -uo pipefail
cd "$(dirname "$0")/.."
status=0
rojo build -o build/DeliveryRush.rbxl || exit 1
stylua --check src || status=1
selene src || status=1
# seven independent parts, four at a time
for part in integration 1 2 3 4 5 6; do echo $part; done | xargs -P 4 -I{} sh -c '
	if [ {} = integration ]; then lune run tests/integration > build/integration.log 2>&1
	else lune run tests/world {}/6 > build/world{}.log 2>&1; fi' || status=1
grep -hE "FAIL|SCRIPT ERROR|passed" build/world[1-6].log build/integration.log
[ $status = 0 ] && echo "ALL CHECKS PASSED" || echo "CHECKS FAILED"
exit $status
