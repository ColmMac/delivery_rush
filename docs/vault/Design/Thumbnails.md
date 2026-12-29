---
tags: [design]
---

# Thumbnails

Ten pictures for the Roblox page, 1920 x 1080, in `assets/thumbnails`. They are built in Blender from the game's own cars, town, plants and saucer. People, faces and effects were made for the pictures.

## What works on Roblox now

Looked at on 24 December 2026: the *Top Trending* and *Trending Sports & Racing* charts, and three references (a taxi chase, *Crash Down a Hill*, a car sale on a phone). The charts show square pictures; ours are wide, so the subject sits near the middle where it can. This is what the popular ones have in common, not proof of why they are popular.

| Pattern | Seen in | Used in |
|---|---|---|
| One big face with a strong feeling | Be a teacher!, Do Not Fart., the taxi chase | 1, 2, 5, 10 |
| Something going wrong at this very moment | Crash Down a Hill, Real Plane Damage, Bike Engine | 1, 2, 5, 8, 10 |
| A thief or villain you can read at once | Sneaky Thief, the taxi chase | 1, 2, 7 |
| Money or a result you can see | Sneaky Thief, the car sale | 3, 6, 9 |
| Your own hands in the picture | Bike Engine, Thrift Off!, the car sale | 3, 7 |
| Christmas and snow | a large share of the names in both charts | 4 |
| Few words or none, thick outlined capitals | nearly all | 4, 6, 9 |
| Bright subject against blue sky, or lit against the dark | nearly all | all |

## The ten

| | Picture | Shows |
|---|---|---|
| 1 | `getaway` | Raiders chase the free Pip down the high street |
| 2 | `tug_of_war` | A raider and the courier pull at one parcel |
| 3 | `payday` | The pay on a phone, a Zenith V12 behind |
| 4 | `snow_drift` | A Kestrel GT in fairy lights, with the game's name |
| 5 | `abduction` | The UFO invasion |
| 6 | `upgrade` | Free first car, £1.5M last car |
| 7 | `behind_the_wheel` | Seven seconds left, a raider ahead |
| 8 | `overloaded` | A Mule in the air with far too many parcels |
| 9 | `big_city` | Manhaven at night, where deliveries pay double |
| 10 | `special_delivery` | The van comes through the customer's fence |

## Rules

From Roblox's [thumbnail guide](https://create.roblox.com/docs/production/publishing/thumbnails):

- **No gun pointed at a person or at the viewer.** The raiders in the game shoot, but in the pictures they only grab.
- Show what is in the game. Cars here smoke but never burn, so nothing is on fire.
- Keep the bottom edge free of anything important: the player count covers it.
- 16:9, and under 3 MB for the personalised ones on the Home page.

> [!tip] Which to use
> Up to ten fit on the game's page, and two to five can compete on the Home page. Start with five that differ most: 1, 3, 5, 6 and 10. Leave them for at least a week before changing any. Put 4 away after the winter.

## Making them again

```bash
blender -b --factory-startup -P tools/thumbnails/build.py -- --only getaway --draft
```

`--draft` makes a small quick one in `build/thumbnails`. Without it the full picture goes to `assets/thumbnails`. `--blend` saves the scene as well, to change by hand. `--relight` only repeats the colours and lettering.

The game's name on cars, caps and titles is `NAME` in `tools/cars/specs.py`. Change it there, build the cars, then make the pictures again.

| File | Makes |
|---|---|
| `scenes.py` | The ten pictures. **Start here** |
| `people.py` | Courier, raiders, customers and their faces |
| `kit.py` | Town, cars, sky, mountains, smoke, light |
| `finish.py` | Glow, colour and lettering |

See [[Car look]], [[Map look]], [[Events and raiders]] and [[Publishing]].
