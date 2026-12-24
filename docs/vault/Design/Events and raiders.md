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
| Big order | Fill one bar together, and everybody who helped is paid |
| UFO invasion | Rare. Saucers patrol the roads and lift whoever drives through their beam |

An event has to be shorter than the time between them, or the next one comes late.

## One thing at a time

Raiders, breakdowns and next minute deliveries happen to one player, decided when the parcel is loaded. Something happens every 5 to 7 deliveries, whatever kind they are: raiders 70% of the time, a breakdown or a next minute delivery 15% each. If there is no room for it on that trip, one of the others comes instead. `Personal` in `EventConfig.luau` sets this.

Secure cargo is always chased, and then the count starts again. Fragile parcels and a regular's own order are left in peace, and what was due waits for the next delivery.

One strip under the delivery track shows the thing to mind right now: raiders, the minute running out or the state of a fragile parcel.

## Raiders

They chase you for 95 seconds and shoot at your car, which has a health bar for as long as the chase lasts. If the trip is too short for a proper chase, the drop-off moves across town, and the pay and the time limit go up with it.

- **Each hit takes 15% of the health, and it does not come back during the chase.** Seven hits and the parcel is stolen: no pay, and **the streak is gone**. Cash and the car stay, and new jobs come at once.
- After a hit nobody hits again for 2.5 seconds, so one bad moment is not the end.
- Getting away, or reaching the door, adds 50% to the pay.
- **The first chase always comes on the second job**, with one raider, 60 seconds and hits that take 5%. If it is lost, it comes back until the player escapes one.
- Two cars come, each with a job: one sits on your bumper, one leans on your door, one gets in front and brakes. A third turns up ahead after 30 seconds.
- Each has a masked man who leans out and fires. The closer they are, the more often they hit. After five shots he reloads and the car drops back: the time to get away.
- Below 45% the car smokes.
- **Stopping is the worst thing to do.** Shots hit far more often, more cars join in and nobody drops back. Sitting still loses the parcel in about half a minute.
- They take turns to ram, at most once in 3 seconds. All of them ramming at once pinned the car, which was no chase at all.

A slow driver loses about half of the chases, an average one about one in five and a good one hardly any. `lune run tests/raids` measures this; run it after changing any number under `Raid` in `EventConfig.luau`.

> [!warning] Ramming must not save the player
> Ramming a stopped car hard pushes it out of the raiders' reach. That is why a stopped car only gets a small shove.

## Roadside breakdown

Now and then a car stands smoking beside the way, with a wrench over it and on the minimap. Pull over and press **E** to help, or drive on: nothing is lost. The delivery clock waits for up to a minute.

A repair is two of three small jobs: join the wires, tighten the bolts, top up the coolant. It pays more when it takes under 16 seconds. The server times it and pays once.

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

Code: `src/shared/EventConfig.luau`, `src/server/EventService.luau`, `RaidService.luau`, `RaiderBrain.luau`, `BreakdownService.luau`, `UfoService.luau`, `Moments.luau`, `src/shared/SaucerPath.luau`, `src/client/UI/Repair.luau`, `src/client/World/Invasion.luau`, `Saucer.luau`, `Stranded.luau`.
