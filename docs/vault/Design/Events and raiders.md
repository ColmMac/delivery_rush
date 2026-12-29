---
tags: [design]
---

# Events and raiders

The first event comes after about 40 seconds, then a new one starts every 3 and a half minutes. Each is announced once, by a notification. `FirstEventAfter` and `Every` in `EventConfig.luau` set this.

| Event | For everyone in the server |
|---|---|
| Rush hour | Every delivery pays 50% more |
| Surge pricing | One kind of pickup pays double |
| Downpour | Slippery roads, 30% better pay |
| Supply drop | Five crates to find, spread over the whole map and marked on the [[Map]] |
| Deliver together | Fill one bar together, and everybody who helped is paid. The bar has its own plate, see [[Interface#On the road]] |
| UFO invasion | Rare. Saucers patrol the roads and lift whoever drives through their beam |
| Speedway race | A minute to join, then three laps at the [[Speedway]] for cash prizes. About one event in five |

An event has to be shorter than the time between them, or the next one comes late.

## One thing at a time

Raiders, breakdowns and next minute deliveries happen to one player, decided when the parcel is loaded. Something happens every 4 to 6 deliveries, whatever kind they are: raiders half of the time, a breakdown 35% and a next minute delivery 15%. If there is no room for it on that trip, one of the others comes instead. `Personal` in `EventConfig.luau` sets this.

Secure cargo is always chased, and then the count starts again. **Every long haul meets a breakdown**, on top of the rest: what was due waits for the next delivery. Fragile parcels and a regular's own order are left in peace, and what was due waits for the next delivery.

One strip under the delivery track shows the thing to mind right now: raiders, the minute running out or the state of a fragile parcel.

## Raiders

They chase you for 95 seconds. There are two ways to lose the parcel: they shoot the car to pieces, or they stay right beside it for 5 seconds. Both have a bar at the top of the screen. If the trip is too short for a proper chase, the drop-off moves across town, and the pay and the time limit go up with it.

- **Each hit takes 15% of the health, and it does not come back during the chase.** Seven hits and the parcel is stolen: no pay, and **the streak is gone**. Cash and the car stay, and new jobs come at once.
- **The grab bar fills while a raider is within 3 studs of the car**, and is full after 5 seconds in one go. Clear of them it empties in a second and a half. Full means the same as no health left.
- Losing plays a short animation: a masked face snatches the parcel, **Delivery stolen!** fills the screen and the streak burns out. It never takes the controls. Code: `UI/Stolen.luau`.
- **Their cars are solid.** They stop in front, behind and beside a slow car and box it in. They weigh 70% of the player's car and push less hard than they used to. An engine moves them slowly; nitro barges through, and so does steering out before the box closes.
- **They never appear in front of the player.** They start 120 to 250 studs away on a road behind, to the side or behind a building, and drive up.
- **They follow off the road.** From nearby they cut across country, round houses, trees and water. They are 12% slower on grass, and up close always a little slower than the player at full speed.
- **A charged nitro blows them up**, see [[Driving#Nitro takedowns]]. With the last one gone the chase is won.
- After about 3 seconds on a fast car, or 5 on a slow one, they all drop back together for 6 seconds.
- After a hit nobody hits again for 2.5 seconds, so one bad moment is not the end.
- Getting away, or reaching the door, adds 50% to the pay.
- **The first chase always comes on the second job**, with one raider, one parcel for one door, 60 seconds, hits that take 5% and a grab bar that needs 8 seconds. If it is lost, it comes back until the player escapes one. Multi-drops are offered from the third delivery on, and a first chase never lands on one.
- Two cars come, each with a job: one sits on your bumper, one leans on your door, one goes round to the front and brakes. A third joins after 30 seconds.
- Each has a masked man who leans out and fires. The closer they are, the more often they hit. After five shots he reloads and the car drops back: the time to get away.
- Below 45% the car smokes.
- **Stopping is the worst thing to do.** They box the car in, more of them join and nobody drops back. The parcel is gone about 9 seconds after they set off.

Without a single takedown, a slow driver loses about half of the chases, an average one about one in six and a good one hardly any. `lune run tests/raids` measures this; run it after changing any number under `Raid` in `EventConfig.luau`.

> [!warning] A knock must not save the player
> A raider that arrives at speed would punt a parked car out of the box. That is why they slow down before they touch one.

The server moves the raiders as plain numbers. Only the player being chased gets solid cars, made on that player's own computer (`World/Raiders.luau`); everybody else just sees them.

## Roadside breakdown

Now and then, and on every long haul, a car stands smoking beside the way, about half-way between the pickup and the door, with a wrench over it and on the minimap. Pull over and press **E** to help, or drive on: nothing is lost. The delivery clock waits for up to a minute.

A repair is two of three small jobs: join the wires (A to D on the left, jumbled on the right, never straight across), tighten the bolts, top up the coolant. It pays more when it takes under 16 seconds. The server times it and pays once.

## Next minute delivery

Sometimes the customer wants it now: 60 seconds for double pay. The door is picked so that this car, with its parts, needs about 45 seconds if nothing goes wrong. Fast cars go further, sometimes to several doors. `RoutePlan.luau` works it out.

## UFO invasion

Fourteen saucers come down over the roads, each patrolling one lane with a blue beam under it. Drive into the beam and the car goes up 15 studs, once round and back down, facing the same way with most of its speed. The delivery clock gets the time back. The other lane is always free, and passing a beam closely pays a little.

- They never follow anybody, and they arrive at least 200 studs from every car and from where players appear.
- A car that stands still is left alone. After a lift, no beam works on that player for 6 seconds.
- In a beam nobody is shot at and nothing breaks.
- They show on the small map and the road map. `SaucerPath.luau` works out where each one is, for the server and the players alike.

## Opening scene

A man in a black ski mask leans out of the first raider car and shoots at the courier in front. Every shot hits the road. It always plays in late afternoon light. Code: `Intro.luau` and `World/Gunman.luau`.

Code: `src/shared/EventConfig.luau`, `src/server/EventService.luau`, `RaceService.luau`, `RaidService.luau`, `RaiderBrain.luau`, `TakedownService.luau`, `BreakdownService.luau`, `UfoService.luau`, `Moments.luau`, `src/shared/SaucerPath.luau`, `src/client/UI/Repair.luau`, `src/client/World/Invasion.luau`, `Saucer.luau`, `Stranded.luau`.
