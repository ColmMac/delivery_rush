---
tags: [design, driving]
---

# Driving

The aim: **slight turns always grip**, and a drift is there the moment you ask for one. It holds its angle through a whole corner, then straightens in about half a second.

## How a drift works

| Action | Result |
|---|---|
| Tap or briefly hold the wheel | The car turns and grips, with no slide |
| Hold full lock through a long bend, at speed with the gas on | After 0.75 s the tail swings out by itself, to about 24° |
| Tap Space while steering | The tail swings out at once, up to about 41° |
| Steer into the corner | Tightens the slide |
| Steer the other way | Opens it up. Held, it swings into a slide on the other side |
| Let go of the wheel, or brake | Straightens up |

A slide never becomes a spin, because the game holds the angle. A long drift costs a little speed, and pays back with a boost.

## Not hitting walls

- The town has wide avenues, and corners have room to run wide.
- A glancing blow slides the car along the wall and keeps most of its speed.
- Lamp posts, signs, bins, benches and similar break away instead of stopping you.
- The camera follows where the car is *going*, not where its nose points, so you see the exit of the corner.

## Effects

Thick dark skid marks, heavy white tyre smoke, body roll, underglow and a boost at the end of a slide.

## Where to change it

`src/shared/VehicleDynamics.luau`. The numbers at the top are the ones to try.

| Name | Now | What it does |
|---|---|---|
| `SWING_SPEED`, `SWING_TIME` | 52, 0.75 | How fast and how long before steering alone starts a slide |
| `DRIFT_ANGLE` | 24° | Slide angle by steering |
| `WIDE_ANGLE` | 41° | Slide angle with the handbrake |
| `SWAP_TIME` | 0.45 | How long opposite lock takes to swing the slide to the other side |
| `DRIFT_TURN` | 2.1 | How sharply a drift can bend the path |
| `DRIFT_BITE` | 1.06 | How much tighter a slide turns than gripping |

`lune run tests/driftcheck` prints how four kinds of car drift with the current numbers.

See also [[Car physics]] and [[Controls]].
