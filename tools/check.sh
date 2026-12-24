#!/usr/bin/env bash
# Every automated check. Needs rojo, lune, selene and stylua on PATH.
set -uo pipefail
cd "$(dirname "$0")/.."
status=0
rojo build -o build/DeliveryRush.rbxl || exit 1
stylua --check src || status=1
selene src || status=1
# twelve independent parts, four at a time
for part in events rest raids invasion drive chase 1 2 3 4 5 6; do echo $part; done | xargs -P 4 -I{} sh -c '
	case {} in
	chase) lune run tests/raids > build/raids.log 2>&1 ;;
	rest|raids|drive|events|invasion) lune run tests/integration {} > build/integration-{}.log 2>&1 ;;
	*) lune run tests/world {}/6 > build/world{}.log 2>&1 ;;
	esac' || status=1
grep -hE "FAIL|SCRIPT ERROR|passed" build/world[1-6].log build/integration-rest.log build/integration-raids.log build/integration-drive.log build/integration-events.log build/integration-invasion.log build/raids.log
[ $status = 0 ] && echo "ALL CHECKS PASSED" || echo "CHECKS FAILED"
exit $status
