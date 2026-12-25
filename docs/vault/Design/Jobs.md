---
tags: [design]
---

# Jobs

Three offers at a time, each a tall card with a picture of the parcel, the way, the time and the pay. **N** opens the list; it never takes a job for you. Pick one, drive to the shop, slow down in the ring, then race to the door.

![[Job list]]

## In the ring

The car does not have to stop. Anything up to a gentle roll (45 studs a second) counts, and it takes 0.6 seconds. A shove out of the ring only drains the progress slowly, so raiders cannot keep resetting it. Racing straight through does not count.

## At the door

The parcel leaps off the roof, turns over twice and thumps down on the doorstep, where it stays for 14 seconds. A multi-drop throws one at every door. It is not a cutscene: the player keeps driving, the camera only glances over (less at speed, and not at all with reduced motion), and the pay is counted once the parcel has landed. Only the player who delivered it sees it.

The doorsteps are worked out from the building models when the map is built (`step` in `CityData.luau`). Manhaven's blocks have no doors of their own, so there it lands at the foot of the wall. Code: `src/client/World/ParcelToss.luau`.

## What a job pays

- Base pay, plus distance, plus a little for the empty drive to the pickup
- Up to 35% tip for time left on the clock
- 3% for each on-time delivery in a row, up to ten
- 2% for each level, and the car's own bonus from [[Car list]]
- Twice as much in [[Manhaven]]
- Late parcels still pay half

A fragile parcel loses half of its pay in the first crash. The second one ends the delivery and the streak. Bumps and scrapes do not count. It adds 25% if there is not a scratch on it. Secure cargo always brings [[Events and raiders|raiders]].

Code: `src/shared/DeliveryConfig.luau`, `src/server/JobGenerator.luau`, `src/server/DeliveryService.luau`.
