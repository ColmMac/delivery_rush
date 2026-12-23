#!/usr/bin/env bash
# Every automated check. Needs rojo, lune, selene and stylua on PATH.
set -uo pipefail
cd "$(dirname "$0")/.."
status=0
rojo build -o build/DeliveryRush.rbxl || exit 1
stylua --check src || status=1
selene src || status=1
lune run tests/world town > build/town.log 2>&1 & a=$!
lune run tests/world cars > build/cars.log 2>&1 & c=$!
lune run tests/integration > build/integration.log 2>&1 & b=$!
wait $a || status=1
wait $b || status=1
wait $c || status=1
grep -hE "FAIL|SCRIPT ERROR|passed" build/town.log build/cars.log build/integration.log
[ $status = 0 ] && echo "ALL CHECKS PASSED" || echo "CHECKS FAILED"
exit $status
