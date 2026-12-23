# Delivery Rush

A Roblox delivery-driving game: open the courier app, pick a job, collect, race the clock, get paid, buy a faster car.

![The high street](assets/previews/city_highstreet.jpg)

**Status:** playable build. It has been run and tested in Roblox Studio by script (see the end of [DEVELOPMENT_LOG.md](DEVELOPMENT_LOG.md)), but **no person has judged how it plays yet**, and it has not run on a real phone.
Start with [docs/STUDIO_SESSION.md](docs/STUDIO_SESSION.md).

## Play it

Open `build/DeliveryRush.rbxl` in Roblox Studio and press Play. The whole town is in the file, so nothing needs importing or uploading.

To edit scripts with live sync, install [Rojo](https://rojo.space) 7 and its Studio plugin, then:

```bash
rojo serve
```

| Action | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Drive / brake and reverse | W / S | RT / LT | GAS / BRAKE |
| Steer | A / D | Left stick | < > |
| Drift | Space | X | DRIFT |
| Horn | H | L3 | 📢 |
| Nitro | Shift | A | 🔥 |
| Get in / out | E / F | prompt | prompt / Get out |
| Reset car | R | D-pad down | Reset |
| Phone / garage | Q / G | Y | Jobs button |
| Dealership (when there) | B | D-pad up | prompt |
| Accept the suggested job | T | D-pad right | Accept |
| Call my car (on foot) | C | D-pad left | Call my car |
| Look back | C | R3 | drag |
| Route to the next car you can afford | N | | Show me |

## What is in it

- **Jobs:** three offers at a time from eight kinds: standard, express, long haul, VIP, multi-drop, fragile, medical and secure cargo. About a third carry a twist, such as a big tipper, a heavy load or a rare golden order. Pay depends on distance, type, level, car, time left and on-time streak.
- **Cars:** Pip (free), Haulster (£2,500), Bramble 4x4 (£4,800), Strada S (£8,000), Colt 72 (£13,500), Kestrel GT (£20,000), Titan 750 (£34,000), Zenith V12 (£75,000), Aurora X (£150,000), plus two optional gamepass cars. Four upgrades and resprays for each.
- **Town:** 106 delivery stops, traffic that obeys working lights, pedestrians, day and night, landmarks.
- **Rush Shift:** an optional eight-minute challenge with medals.
- **Events:** AI raiders who chase you for your parcel, rush hour, surge pricing, supply drops, rain, traffic with near-miss nitro.
- **Pace:** a live meter shows how fast you are doing. Faster deliveries pay up to 80% more.
- **Reasons to return:** weekly City Sprint time trial, 12 landmarks to find, daily calendar, playtime rewards, daily and weekly quests, levels, streak rewards, lifetime milestones with earned paints and underglow.
- **Depot:** from level 5, hire couriers who earn a small income. The long-term use for cash.
- **Shop:** gamepasses and products, all hidden until you add their IDs.

## Layout

| Path | Contents |
|---|---|
| `src/shared` | Configuration and shared rules. Balance lives in the `*Config.luau` files |
| `src/server` | Money, jobs, vehicles, saving, raids, events, purchases |
| `src/client` | Driving, camera, navigation, UI, traffic, sound |
| `assets/roblox` | Models used by the game, built from native Roblox parts |
| `assets/blender`, `assets/fbx` | Blender sources and FBX exports of the same models (optional upgrade) |
| `assets/audio` | Original sound effects, ready to upload |
| `tools` | Scripts that generate the town, cars, FBX and audio |
| `tests` | Automated checks |

Progress notes are in `DEVELOPMENT_LOG.md`, the starting audit in `OVERNIGHT_AUDIT.md` and the hand-over in `OVERNIGHT_REPORT.md`.

`CityData.luau`, `VehicleGeometry.luau` and everything in `assets/` are generated. Edit `tools/`, then rebuild:

```bash
python3 tools/assets/build_data.py && lune run tools/assets/bake && rojo build -o build/DeliveryRush.rbxl
```

FBX, `.blend` files and previews need the `bpy` Python package (Blender 5.x):

```bash
cd tools/assets && python build_blender.py export previews city
```

## Checks

Needs `rojo`, `lune`, `selene` and `stylua`:

```bash
tools/check.sh
```

Balance tables (income per minute, upgrade payback): `lune run tools/economy/report`. Traffic timings after moving roads or lights: `lune run tools/traffic/search`.

This lints the code, checks the map and thousands of random jobs, runs every car through the handling model at 60, 30 and 20 fps, estimates progression pace, then starts the real server and client scripts in a small **imitation** of the Roblox engine where a bot completes deliveries and attacks the remotes.

That catches script errors and rule mistakes. It cannot show how the game feels, performs or looks in Roblox.

## Trust model

Clients send requests such as "accept job J12" and never amounts. The server owns cash, prices, job state and rewards. Arrival is judged from the car's position on the server, and legs finished implausibly fast are held back. Players do simulate their own car's physics, which is normal for responsive driving, so a cheat could still move faster than intended within that limit.
