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
| Supply drop | Five crates to find, marked on the [[Map]] |
| Big order | Fill one bar together, and everybody who helped is paid |

An event has to be shorter than the time between them, or the next one comes late.

## Raiders

They chase you for the parcel. Stay away for 42 seconds, or drive well enough that they cannot stay alongside.

- **The first chase always comes on the second job.** Random chases start at level 3.
- Escaping untouched adds 25% to the pay.
- Each grab takes more: 35% of the pay, then 65%, then 90%. The third grab ends the chase.
- **Stopping is the worst thing to do.** They grab almost twice as fast, a second car joins in, and they do not back off. Sitting still loses 90% of the pay in about 20 seconds.
- While you keep moving they back off after each bump, which is the moment to boost away. The first chase grabs more slowly.

The numbers are under `Raid` in `EventConfig.luau`: `FirstAfter`, `Bites`, `GrabTime`, `SlowFactor`, `BackupAfter`.

> [!warning] Ramming must not save the player
> Ramming a stopped car hard pushes it out of the raiders' reach. That is why a stopped car only gets a small shove.

## Opening scene

A man in a black ski mask leans out of the first raider car and shoots at the courier in front. Every shot hits the road. It always plays in late afternoon light. Code: `Intro.luau` and `World/Gunman.luau`.

Code: `src/shared/EventConfig.luau`, `src/server/EventService.luau`, `RaidService.luau`, `RaiderBrain.luau`.
