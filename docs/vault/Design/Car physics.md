---
tags: [design, driving]
---

# Car physics

> [!bug] What was wrong
> Cars sank through the ground, and hitting one flung it backwards. Traffic had no weight; it was moved by script.

## Now

Traffic and parked cars get a real body when you are near. A crash is an ordinary collision between two heavy things.

- The other car weighs about 60% of yours. It is shoved the way it was hit, rubs to a halt and stays upright.
- After a moment it waits until you are 24 studs clear, then pulls back into its lane.
- Each body stands on four round skids, so it rides up kerbs. A flat box stopped dead against them like a wall.

## Measured in Studio

| Test | Result |
|---|---|
| Parked car hit at 70 | Moved about 21 studs. Nobody left the ground |
| Moving taxi hit from behind at 90 | Both slowed together, bumpers touching, and stopped upright |
| Car hit side-on at 80 | I dropped to 47, it slid about 30 studs |
| Car shoved at a kerb | Climbed the kerb and stopped on the pavement |
| Lamp post hit at 80 | It flew about 65 studs. I lost 3 |

Speeds are studs per second. Multiply by 0.85 for the speedometer.

## Files

- `src/client/World/Bodies.luau`: the body itself
- `src/client/World/Traffic.luau`, `ParkedBodies.luau`: who gets one, and when
- `src/client/World/Breakables.luau`: street furniture
- `src/client/Drive/DriveController.luau`: how your own car takes a hit

> [!note]
> Shoved cars are worked out on each player's own device. Two friends can see the same traffic car in different places after a crash.
