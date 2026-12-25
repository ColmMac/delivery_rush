---
tags: [design]
---

# Jobs

Three offers at a time, each a tall card with a picture of the parcel, the way, the time and the pay. **N** opens the list; it never takes a job for you. Pick one, drive to the shop, slow down in the ring, then race to the door.

![[Job list]]

## In the ring

The car does not have to stop. Anything up to a gentle roll (45 studs a second) counts, and it takes 0.6 seconds. A shove out of the ring only drains the progress slowly, so raiders cannot keep resetting it. Racing straight through does not count.

The moment it is loaded, the parcel flies out of the shop door, turns over twice and lands on the roof, wherever the car has got to. The car dips on its springs and dust puffs up. It takes about 0.4 to 1.2 seconds, depending on the distance and the job, and holds nobody up: the clock, the route and any raiders start as the parcel leaves the door. Only the player who collects it sees the throw.

## A parcel for every job

| Job | Parcel | Throw |
|---|---|---|
| Standard, long haul | Cardboard box | Two turns and a thump |
| Express | Orange tape both ways | Fast, flat and spinning, with an orange streak |
| Fragile | White box marked FRAGILE | A slow, high lob without turning, and a soft landing |
| Multi-drop | A stack, one box for every door | One box after another, and each door takes the top one |
| Secure | Steel case with a red light | One heavy turn, a deep thump and a bigger dip |
| VIP | Purple gift box with a gold bow | One slow turn with gold glitter |

Everybody sees the parcels on the roof. The looks are in `src/shared/Parcels.luau`, the throws in `STYLES` in `ParcelToss.luau`, and both ends of a delivery use them.

## At the door

The parcel leaps off the roof, flies its own way and comes down on the doorstep, where it stays for 14 seconds. A multi-drop throws one at every door. It is not a cutscene: the player keeps driving, the camera only glances over (less at speed, and not at all with reduced motion), and the pay is counted once the parcel has landed. Only the player who delivered it sees it.

The doorsteps are worked out from the building models when the map is built (`step` in `CityData.luau`). Manhaven's blocks have no doors of their own, so there it lands at the foot of the wall. Thirteen places have no building beside the road either, such as the petrol stations, Beacon Square and Rush Motor Works. There a pallet of boxes stands by the road while you are on your way to collect.

**On the roof.** The parcel rests on the measured roof of each car (`RoofSpots.luau`, made by `tools/cars/roofs.luau`). A hat from the garage stands on top of the load, and goes back to the roof after the delivery.

**The shopkeeper.** Somebody waits at every pickup with your parcel in their arms: a cook at restaurants, an apron at shops, a shirt and tie at offices, a hard hat and orange vest at warehouses. The same place always has the same person. They turn to follow your car, crouch while the ring fills, throw, and wave for a few seconds. For a Multi-drop the other boxes wait beside them. At the thirteen places without a building they stand next to the pallet. Only the player on the job sees them. Their faces follow popular Roblox games: Roblox's rounded head, plain black eyes with a glint and a thin smile, never eye whites or beady eyes. Robbers have the same eyes in a ski mask, with a scowl (`Faces.luau`). Code: `src/client/World/ParcelToss.luau` and `Shopkeeper.luau`.

## What a job pays

- Base pay, plus distance, plus a little for the empty drive to the pickup
- Up to 35% tip for time left on the clock
- 3% for each on-time delivery in a row, up to ten
- 2% for each level, and the car's own bonus from [[Car list]]
- Twice as much in [[Manhaven]]
- Late parcels still pay half

A fragile parcel loses half of its pay in the first crash. The second one ends the delivery and the streak. Bumps and scrapes do not count. It adds 25% if there is not a scratch on it. Secure cargo always brings [[Events and raiders|raiders]].

Code: `src/shared/DeliveryConfig.luau`, `src/server/JobGenerator.luau`, `src/server/DeliveryService.luau`.
