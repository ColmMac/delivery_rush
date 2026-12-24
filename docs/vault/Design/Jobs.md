---
tags: [design]
---

# Jobs

Three offers at a time, each a tall card with a picture of the parcel, the way, the time and the pay. **N** opens the list; it never takes a job for you. Pick one, drive to the shop, slow down in the ring, then race to the door.

![[Job list]]

## In the ring

The car does not have to stop. Anything up to a gentle roll (45 studs a second) counts, and it takes 0.6 seconds. A shove out of the ring only drains the progress slowly, so raiders cannot keep resetting it. Racing straight through does not count.

## What a job pays

- Base pay, plus distance, plus a little for the empty drive to the pickup
- Up to 35% tip for time left on the clock
- 3% for each on-time delivery in a row, up to ten
- 2% for each level, and the car's own bonus from [[Car list]]
- Twice as much in [[Manhaven]]
- Late parcels still pay half

A fragile parcel loses half of its pay in the first crash. The second one ends the delivery and the streak. Bumps and scrapes do not count. It adds 25% if there is not a scratch on it. Secure cargo always brings [[Events and raiders|raiders]].

Code: `src/shared/DeliveryConfig.luau`, `src/server/JobGenerator.luau`, `src/server/DeliveryService.luau`.
