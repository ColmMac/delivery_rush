---
tags: [design]
---

# Jobs

Three offers at a time. Pick one, drive to the shop, stop in the ring for a second, then race to the door.

![[Job list]]

## What a job pays

- Base pay, plus distance, plus a little for the empty drive to the pickup
- Up to 35% tip for time left on the clock
- 3% for each on-time delivery in a row, up to ten
- 2% for each level, and the car's own bonus from [[Car list]]
- Late parcels still pay half

Fragile parcels lose value with every hard knock. Secure cargo always brings [[Events and raiders|raiders]].

Code: `src/shared/DeliveryConfig.luau`, `src/server/JobGenerator.luau`, `src/server/DeliveryService.luau`.
