#!/usr/bin/env bash
# Every automated check. Needs rojo, lune, selene and stylua on PATH.
set -uo pipefail
cd "$(dirname "$0")/.."
status=0
rojo build -o build/DeliveryRush.rbxl || exit 1
stylua --check src || status=1
selene src || status=1
# thirty-two independent parts, four at a time, the longest first
for part in rest events chances raids town drive throws road race hands fences invasion screens gifts faults 1 chase take two one stops 3 6 2 4 5 settings jobs places keen regular casual; do echo $part; done | xargs -P 4 -I{} sh -c '
	case {} in
	casual|regular|keen) lune run tests/economy {} > build/economy-{}.log 2>&1 ;;
	settings) lune run tests/settings > build/settings.log 2>&1 ;;
	gifts|town|screens) lune run tests/shop {} > build/shop-{}.log 2>&1 ;;
	one|two) lune run tests/race {} > build/race-{}.log 2>&1 ;;
	jobs|places) lune run tests/analytics {} > build/analytics-{}.log 2>&1 ;;
	take|stops) lune run tests/film {} > build/film-{}.log 2>&1 ;;
	road|race|hands) lune run tests/takedowns {} > build/takedowns-{}.log 2>&1 ;;
	fences) lune run tests/fences > build/fences.log 2>&1 ;;
	chase) lune run tests/raids > build/raids.log 2>&1 ;;
	rest|throws|raids|drive|events|chances|faults|invasion) lune run tests/integration {} > build/integration-{}.log 2>&1 ;;
	*) lune run tests/world {}/6 > build/world{}.log 2>&1 ;;
	esac' || status=1
grep -hE "FAIL|SCRIPT ERROR|passed" build/world[1-6].log build/integration-rest.log build/integration-throws.log build/integration-raids.log build/integration-drive.log build/integration-events.log build/integration-chances.log build/integration-faults.log build/integration-invasion.log build/raids.log build/race-one.log build/race-two.log build/takedowns-road.log build/takedowns-race.log build/takedowns-hands.log build/fences.log build/film-take.log build/film-stops.log build/settings.log build/analytics-jobs.log build/analytics-places.log build/shop-gifts.log build/shop-town.log build/shop-screens.log build/economy-casual.log build/economy-regular.log build/economy-keen.log
[ $status = 0 ] && echo "ALL CHECKS PASSED" || echo "CHECKS FAILED"
exit $status
