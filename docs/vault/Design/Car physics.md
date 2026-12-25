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

## Your own car after a hit

- Walls hardly throw you back: about a tenth of your speed, where it used to be nearly a third.
- Scraping a wall leads the nose along it. Off-centre hits on a car only swing you a little.
- A thud or a heavy crash, sparks, and dust on the hard ones.
- With a fragile parcel, meeting another car at more than 28 cracks it. See [[Jobs]].

- Traffic waits behind you when you stop in the road, far enough back for the camera. It used to lose patience after 5 seconds and drive into you.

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
- `src/client/World/Rig.luau`: joins a drawn car into one piece, so moving it is cheap
- `src/client/World/Breakables.luau`: street furniture
- `src/client/Drive/DriveController.luau`: how your own car takes a hit
- `src/client/World/Impacts.luau`: noise, sparks and fragile parcels

> [!note]
> Shoved cars are worked out on each player's own device. Two friends can see the same traffic car in different places after a crash.
