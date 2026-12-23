---
tags: [project]
---

# Studio test log

## 23 December 2026

Played by script in Roblox Studio, in a copy of the game file.

**Seen working**
- Starts with no errors at about 62 frames a second on this PC. All 32 car models ready in about 10 seconds
- Drift by steering alone, crashes, kerbs and lamp posts: numbers in [[Car physics]]
- [[Garage]] on a wide window, at 1920 by 1080 and as a phone
- [[Daily rewards]], including claiming day 1
- Buying and fitting an engine stage
- [[Map]] screen and night lighting
- A whole [[Speedway]] lap, steered by script at a steady speed: 52.3 seconds in a Pip City, gold, paid

**Found and fixed**
- G did not open the garage
- You could drive through a car that was returning to its lane
- Night was almost black and no street lamp lit up
- Cars shoved sideways stopped dead against kerbs
- The garage was too bright, and hints covered its cards
- The pay button was hard to read on short screens

**Not tested yet**
- A real phone, two players together, saving, and a lap driven by hand. The scripted lap never slowed for corners, so gold will be harder for a person

## 23 December 2026, after the first real play

**Checked in Studio**
- A 0.35 second tap at speed turns the car 17° with at most 3° of slide. Space while steering still drifts to over 30°
- Arrows start at the car with the target ahead, behind, and from a back garden 60 studs off the road
- The raiders came on the second job. Sitting still lost 35%, 65%, then 90% of the pay in about 23 seconds
- All 24 garage parts stand on top of their stand. They used to sink by half their height, because the models are saved without a pivot
- The opening scene with the masked man, start to finish
