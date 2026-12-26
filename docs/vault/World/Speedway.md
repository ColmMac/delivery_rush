---
tags: [world]
---

# Speedway

A race track north of town: a start straight with pits, stands and a big screen, then eleven bends round a small lake.

![[speedway.jpg|700]]

## The track

- The road from town ends at a gap in the outer wall, right beside the start line. Outside of a race anybody can drive in and look round.
- It is walled in everywhere else, so nobody can cut a corner.
- **No delivery starts, ends or leads through here.** `tests/world` fails if one ever does.
- After dark the floodlights light the track.
- The big screen shows the quickest lap on this server, from races and time trials.
- The names on the boards are made up.

## The race

One of the [[Events and raiders|town events]]. Three laps, for everybody who joins.

1. **The invitation** stays for 60 seconds, in both towns, and shows what first place would pay *this* player. **Y** joins and **X** declines, RB and LB on a controller. Players who have not finished their first delivery are not asked.
2. **The grid** has eight cars. When the minute is over the race starts, even with one player, and racers of our own fill the other places. Up to twelve players can join. Players drive their own car and start at the back.
3. **The finish** is filmed from the grandstand: from the front, on the right of the car, in slow motion.
4. **Afterwards** players from [[Manhaven]] are back in Manhaven, and everybody else is on the road just outside the track.

| Place | Cash | XP |
|---|---|---|
| 1st | £1,000, more with level and best car, up to £5,000 | 120 |
| 2nd | 60% of that | 80 |
| 3rd | 35% of that | 60 |
| Others | | 30 |

- Our racers drive cars like the players' and are a little slower than somebody who drives well, so a Pip City can win.
- **Cars go through each other**, players and ours, so nobody is pushed off the track. Walls stay solid. `solid` under `Race` in `EventConfig.luau` turns it back on for ours.
- **A charged nitro still blows others up**, see [[Driving#Nitro takedowns]].
- **Ours catch up a little** when a player leaves them all behind: nothing within 260 studs, 9% faster at most, and slowly in and out. Not while another player is more than 650 studs behind, who would be the one to suffer. `catchUp` in `EventConfig.luau`.
- A delivery waits meanwhile, and its clock stands still.
- A barrier closes the way in until the last player is home, so nobody else gets in the way.
- Leaving pays nothing. The race is over 75 seconds after the first car is home, and whoever is still driving gets the place they are in.
- The server judges everything from where the cars are. A player's own computer only shows the finish at once.

> [!tip] Trying it out
> In Studio, `workspace:SetAttribute("Dev", "race")` puts everybody on the grid, and `"event Race"` shows the invitation first.
> `lune run tests/race one` and `two` play whole races. `lune run tests/racecheck` compares our racers with somebody on a keyboard, for every car: run it after changing how cars drive.

## Time trial

Stop near the start line and press **T**. One lap, twelve checkpoints, back over the line. Not while there is a race.

| Medal | Cash | XP |
|---|---|---|
| Bronze | £300 | 40 |
| Silver | £600 | 80 |
| Gold | £1,200 | 140 |

- The times follow **the car you bring**, so a Pip City can win gold.
- Each medal pays once a week. A gold lap also pays silver and bronze if you have not had them yet. Beating your own time is always allowed.
- The server times the lap and checks that you really drove it.

It replaces the City Sprint from the cloud version, see [[Cloud session merge]].

## Code

| Part | Where |
|---|---|
| Layout and scenery | `tools/assets/speedway.py`: a list of bends; everything else is placed along them |
| The way round, for scripts | `src/shared/RaceTrack.luau` |
| The race | `src/server/RaceService.luau`, our racers `RaceDriver.luau`, numbers under `Race` in `EventConfig.luau` |
| What players see | `src/client/UI/RaceInvite.luau`, `UI/Race.luau`, `Drive/RaceRun.luau`, `World/Racers.luau`, `World/StartLights.luau`, `UI/TakedownTip.luau` (the tip before the first race) |
| Time trial | `src/shared/SpeedwayConfig.luau`, `src/server/SpeedwayService.luau`, `src/client/UI/Speedway.luau` |
