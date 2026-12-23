# Delivery Rush

A Roblox delivery-driving game: open the courier app, pick a job, collect, race the clock, get paid, buy a faster car.

![The high street](assets/previews/city_highstreet.jpg)

**Status:** playable build, checked by scripts only. It has **not yet been playtested in Roblox Studio**.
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
| Nitro | Shift | A | 🔥 |
| Get in / out | E / F | prompt | prompt / Get out |
| Horn | H | Left stick press | 📯 |
| Reset car | R | | Reset |
| Phone / garage | Q / G | | Jobs button |
| Map | M, or click the minimap | D-pad left | tap the minimap |
| Dealership (when there) | B | D-pad up | prompt |

## What is in it

- **Tutorial:** seven steps you learn by doing, with a guide, spotlights and a practice delivery. Ends with cash and a first upgrade. Can be skipped.
- **Jobs:** three offers at a time from seven kinds: standard, express, long haul, VIP, multi-drop, fragile and secure cargo. Pay depends on distance, type, level, car, time left and on-time streak. Drifting with a parcel and stopping dead centre earn tips.
- **Cars:** Pip (free), Haulster (£2,500), Strada S (£8,000), Kestrel GT (£20,000), Zenith V12 (£60,000), plus two optional gamepass cars. Four upgrades and resprays for each.
- **Map:** a live minimap and a zoomable full map with your route, every stop of the job, crates and raiders.
- **Town events:** rush hour, surge pricing, downpour, night shift, supply drop, checkpoint dash, drift fever and a server-wide town challenge. Each has a goal and a prize, and the next one is always announced. Raiders may also chase you for your parcel.
- **Career:** ranks to level 60, 18 badges in three tiers that you can wear as titles, mastery stars for each car, businesses that get to know you, and a next goal that is always on screen.
- **Style:** underglow, trails and horns, bought with cash or earned with gold badges.
- **Playing together:** 10% more pay with a friend in the server, and a weekly table of top drivers.
- **Sound:** 37 original sounds, engines that follow the revs, and music that changes in a chase. Needs uploading once.
- **Analytics:** funnels for the first session, deliveries, dealership, upgrades, shop, events and rewards.
- **Reasons to return:** daily calendar, playtime rewards, daily and weekly quests, levels, streaks.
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
| `assets/audio` | Original sounds and music. `tools/audio/upload.py` uploads them |
| `tools` | Scripts that generate the town, cars, FBX and audio |
| `tests` | Automated checks |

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

This lints the code, checks the map and thousands of random jobs, runs every car through the handling model at 60, 30 and 20 fps, estimates progression pace, then starts the real server and client scripts in a small **imitation** of the Roblox engine where a bot completes deliveries and attacks the remotes.

That catches script errors and rule mistakes. It cannot show how the game feels, performs or looks in Roblox.

## Trust model

Clients send requests such as "accept job J12" and never amounts. The server owns cash, prices, job state and rewards. Arrival is judged from the car's position on the server, and legs finished implausibly fast are held back. Players do simulate their own car's physics, which is normal for responsive driving, so a cheat could still move faster than intended within that limit.
