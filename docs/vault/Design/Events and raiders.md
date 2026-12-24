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
| UFO invasion | Rare. Saucers mark rings on the road and lift whoever is still in them |

An event has to be shorter than the time between them, or the next one comes late.

## One thing at a time

Raiders, breakdowns and next minute deliveries happen to one player, decided when the parcel is loaded. Something happens every 5 to 7 deliveries, whatever kind they are: raiders 70% of the time, a breakdown or a next minute delivery 15% each. If there is no room for it on that trip, one of the others comes instead. `Personal` in `EventConfig.luau` sets this.

Secure cargo is always chased, and then the count starts again. Fragile parcels and a regular's own order are left in peace, and what was due waits for the next delivery. The saucers leave alone anybody who is being chased, against the clock, helping, carrying something fragile, or still new.

One strip under the delivery track shows the thing to mind right now: raiders, a beam, the minute running out or the state of a fragile parcel.

## Raiders

They chase you for 95 seconds and shoot at your car, which has a health bar for as long as the chase lasts. If the trip is too short for a proper chase, the drop-off moves across town, and the pay and the time limit go up with it.

- **Out of health, the parcel is stolen and the delivery is over.** Only its pay is lost: the streak, the cash and the car stay as they were, and new jobs come at once.
- Getting away, or reaching the door, adds 50% to the pay.
- **The first chase always comes on the second job**, with one raider, 60 seconds and shots that do 60% of the damage. If it is lost, it comes back until the player escapes one.
- Two cars come, each with a job: one sits on your bumper, one leans on your door, one gets in front and brakes. A third turns up ahead after 30 seconds.
- Each has a masked man who leans out and fires. The closer they are, the more often they hit. After five shots he reloads and the car drops back: the time to get away.
- Five seconds without a hit and the car starts to recover. Below 45% it smokes.
- **Stopping is the worst thing to do.** Hardly a shot misses, more cars join in and nobody drops back. Sitting still loses the parcel in about half a minute.
- They take turns to ram, at most once in 3 seconds. All of them ramming at once pinned the car, which was no chase at all.

`lune run tests/raids` measures how drivers of different skill get on; run it after changing any number under `Raid` in `EventConfig.luau`.

> [!warning] Ramming must not save the player
> Ramming a stopped car hard pushes it out of the raiders' reach. That is why a stopped car only gets a small shove.

## Roadside breakdown

Now and then a car stands smoking beside the way, with a wrench over it and on the minimap. Pull over and press **E** to help, or drive on: nothing is lost. The delivery clock waits for up to a minute.

A repair is two of three small jobs: join the wires, tighten the bolts, top up the coolant. It pays more when it takes under 16 seconds. The server times it and pays once.

## Next minute delivery

Sometimes the customer wants it now: 60 seconds for double pay. The door is picked so that this car, with its parts, needs about 45 seconds if nothing goes wrong. Fast cars go further, sometimes to several doors. `RoutePlan.luau` works it out.

## UFO invasion

A blue ring appears on the road where you are heading, and 1.7 seconds later the beam comes down. Turn or brake to dodge. A caught car goes up 15 studs, once round and back down, facing the same way with most of its speed, and the delivery clock gets the time back. Each dodge pays a little.

## Opening scene

A man in a black ski mask leans out of the first raider car and shoots at the courier in front. Every shot hits the road. It always plays in late afternoon light. Code: `Intro.luau` and `World/Gunman.luau`.

Code: `src/shared/EventConfig.luau`, `src/server/EventService.luau`, `RaidService.luau`, `RaiderBrain.luau`, `BreakdownService.luau`, `UfoService.luau`, `Moments.luau`, `src/client/UI/Repair.luau`, `src/client/World/Invasion.luau`, `Saucer.luau`, `Stranded.luau`.
