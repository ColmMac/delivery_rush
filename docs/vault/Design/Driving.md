---
tags: [design, driving]
---

# Driving

The aim: **pressing A or D at speed starts a drift straight away**, while a quick tap, a slight push of the stick, or rocking between A and D to stay straight still grips. It holds its angle through a whole corner, then straightens in about half a second.

## How a drift works

| Action | Result |
|---|---|
| Tap A or D (up to about 0.2 s), or push the stick part way | The car turns and grips |
| Go back and forth between A and D | The car weaves and grips. Only the first turn of a slow weave can slide |
| Hold A or D, at speed with the gas on | The tail swings out: about 10° after 0.4 s, 20° after 0.5 s, 25° after 0.6 s |
| Tap Space while steering | The tail swings out at once, up to about 41° |
| Steer into the corner | Tightens the slide |
| Steer the other way | Catches the slide and grips. With Space held it swings to the other side |
| Let go of the wheel, or brake | Straightens up. A slide that has only just begun is cancelled, so a tap stays a tap |

A slide never becomes a spin, because the game holds the angle. A long drift costs a little speed, and pays back with a boost.

### With a thumb

On a touch screen the car answers at once, and only a thumb past full lock starts a slide: after 0.1 s, and wider the further it goes. Steering normally never slides. Keyboard and controller do not notice any of this.

## Nitro takedowns

**Hold the nitro for 1.5 seconds, then hit another car: it blows up.** The same rules everywhere (`src/shared/TakedownConfig.luau`):

| Who | When | What happens |
|---|---|---|
| [[Events and raiders#Raiders\|Raiders]] | Any time, your own or somebody else's | Out of the chase for good. Without any left the chase is won. £60 and 8 XP |
| The others in a [[Speedway#The race\|race]] | Players and our racers | A player is thrown over, lands with 45% of their speed and cannot be hit again for 6 seconds. Ours stop for 2 seconds |
| Traffic and parked cars | Outside a race | £15, at most every 10 seconds |

- The nitro button fills a ring, the car starts to glow and spit embers, and **CHARGED!** says it is ready. The next car in reach is outlined. It stays ready for 1.6 seconds after the nitro has run out.
- Cars do not have to bump, only to get within 2.5 studs. In a race they go through each other.
- A takedown gives 35% of the nitro back, so several in a row are possible. They are counted.
- The bang is after the arcade racers: a white flash, a ring of nitro over the road, two balls of fire, wheels and panels in the colour of the car, and a wreck that rolls over burning. Only the wreck is in slow motion; the player drives on at full speed.
- The first race of all explains it once, with the right button for the device (`UI/TakedownTip.luau`).

Code: `Drive/Takedown.luau` (charging and hitting), `World/Blast.luau` (the bang), `UI/TakedownBanner.luau`, `src/server/TakedownService.luau` (what comes of it).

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
| `SWING_SPEED`, `SWING_TIME` | 34, 0.2 | How fast and how long before steering alone starts a slide |
| `WEAVE_GAP`, `WEAVE_TIME` | 0.8, 0.6 | Steering the other way within the first counts as a correction, and then needs the second before it can slide |
| `COMMIT_TIME` | 0.45 | How old a slide must be before it lingers after you let go |
| `DRIFT_ANGLE` | 24° | Slide angle by steering |
| `WIDE_ANGLE` | 41° | Slide angle with the handbrake |
| `SWAP_TIME` | 0.08 | How long opposite lock takes to swing the slide over, with the handbrake |
| `DRIFT_TURN` | 2.1 | How sharply a drift can bend the path |
| `DRIFT_BITE` | 1.06 | How much tighter a slide turns than gripping |
| `THUMB_TIME` | 0.1 | Touch only: how long past full lock before the tail goes |
| `THUMB_WIDE` | 0.55 | Touch only: how wide a thumb can open a slide. 1 is as wide as the handbrake |
| `THUMB_RATE`, `THUMB_TURN` | 26, 1.3 | Touch only: how fast the wheel follows the thumb, and how much quicker the car turns in |

`lune run tests/driftcheck` prints how four kinds of car drift with the current numbers.

See also [[Car physics]] and [[Controls]].
