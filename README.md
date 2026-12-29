# Deliver or Get Robbed!

A Roblox delivery-driving game: open the courier app, pick a job, collect, race the clock, get paid, buy a faster car.

![The high street](assets/previews/city_highstreet.jpg)

**Status:** playable build, checked by scripts and by scripted play in Roblox Studio. Still to test: a real phone, two players together, and saving.
Start with [docs/STUDIO_SESSION.md](docs/STUDIO_SESSION.md). The design is written up as an Obsidian vault: open the folder `docs/vault`.

## Play it

Open `build/DeliveryRush.rbxl` in Roblox Studio and press Play. The whole town is in the file, so nothing needs importing or uploading.

To edit scripts with live sync, install [Rojo](https://rojo.space) 7 and its Studio plugin, then:

```bash
rojo serve
```

| Action | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Drive / brake and reverse | W / S | RT / LT | GAS / BRAKE |
| Steer | A / D | Left stick | Steering slot at the bottom left |
| Drift | Space | X | Thumb past the glowing end of the slot |
| Nitro | Shift | A | NITRO |
| Blow up another car | Hold nitro 1.5 s, then hit it | same | same |
| Horn | F | Press the left stick | Horn |
| Reset car | R | D-pad down | Reset |
| Job list / garage / maps | N / G / M | Y / D-pad right / View | Buttons; tap the small map for the road map |
| Goals and progress / rewards / depot / shop | J / B / H / K | RB or LB in a menu | Buttons |
| Time trial (on the speedway start line) | T | D-pad up | Button |
| Join / decline a race | Y / X | RB / LB | Buttons |

## What is in it

- **Jobs:** three offers at a time from seven kinds: standard, express, long haul, VIP, multi-drop, fragile and secure cargo. Pay depends on distance, type, level, car, time left and on-time streak.
- **Cars:** 29 to earn, from the free Pip to the £1,500,000 Eclipse LM, plus two optional gamepass cars. Six parts for each, in three stages with their own models.
- **Style:** any paint colour, 26 wraps in ten sets of colours (seven of them animated), wheel designs, window tint, body kits, hats, and moving effects: underglow, tyre smoke, nitro flames and skid marks. Trying a look is free; you pay once, and it is yours for every car.
- **Drifting:** hold A or D at speed, or tap Space while steering. Taps and slight turns grip. A long drift gives a boost when you straighten up.
- **World:** Pinebrook, a small country town with hills, a river and woods round it, a motorway ring, docks, a factory, farmland, and a speedway with races and a weekly time trial. From level 20 players can unlock Manhaven, a New York style city where deliveries pay double.
- **Nitro takedowns:** hold the nitro for a second and a half, then hit a raider, a rival in a race or a traffic car, and it blows up.
- **Events:** AI raiders who box you in, grab for your parcel and shoot at your car, rush hour, surge pricing, supply drops, rain, traffic with near-miss nitro, a shared bar the whole server fills together, three-lap races at the speedway, a rare UFO invasion, broken-down cars to repair, and next minute deliveries.
- **Reasons to return:** an eight-day calendar that waits for you and ends in a free car, a five-stamp weekly shift card, quests that pay out even if you forget to collect them, playtime rewards and +10% pay while a friend is in town.
- **Progress:** 28-day seasons with a free track and an optional paid one, ranks for every kind of delivery, a town book of 112 front doors with a daily regular who tips 50%, and titles worn over your head. The extra season track and two titles cost Robux.
- **Depot:** from level 5, hire couriers who earn a small income. The long-term use for cash.
- **Shop:** a cash track with free steps, gamepasses, cash packs, gifts for other players, treats for the whole town, number plates and horns, all hidden until you add their IDs.

## Layout

| Path | Contents |
|---|---|
| `src/shared` | Configuration and shared rules. Balance lives in the `*Config.luau` files |
| `src/server` | Money, jobs, vehicles, saving, raids, events, purchases, analytics funnels |
| `src/client` | Opening cutscene, play-to-learn prompts, driving, camera, navigation, UI, traffic, sound |
| `assets/roblox` | Models used by the game: the town in native Roblox parts, the land as Roblox terrain, cars and plants as compressed meshes |
| `assets/blender`, `assets/fbx` | Blender sources and FBX exports of the first, blocky version (no longer used for cars and plants) |
| `assets/audio` | Original sound effects, ready to upload |
| `docs/vault` | Obsidian vault about the design, the world and the project. `lune run tools/vault` refreshes its tables |
| `tools` | Scripts that generate the town (`assets`), cars (`cars`), tuning parts and body kits (`parts`), car wraps (`wraps`), plants (`nature`), interface icons (`icons`) and audio |
| `tests` | Automated checks |

`CityData.luau`, `VehicleGeometry.luau` and everything in `assets/` are generated. Edit `tools/`, then rebuild:

```bash
bash tools/assets/build.sh
```

Cars and plants are shaped in Blender 5.x (no window needed), then packed:

```bash
BLENDER=/path/to/blender bash tools/cars/build.sh
blender -b --factory-startup -P tools/nature/build.py -- --out build/nature && lune run tools/nature/bake
blender -b --factory-startup -P tools/wraps/build.py && lune run tools/wraps/bake
```

Add `--sheet picture.png` to the plant command to see the result. `tools/cars/live.py` shows cars in a Blender that is already open.

The interface icons are modelled in Blender too, and rendered at 256 px:

```bash
blender -b --factory-startup -P tools/icons/render.py -- build/icons
blender -b --factory-startup -P tools/icons/pack.py -- build/icons && lune run tools/icons/bake
```

To add one, write its model in `render.py`, list it in `ICONS`, and use its name in a config or with `Kit.icon`.

The flat white icons used in menus are drawn separately, with Chrome or Edge:

```
node tools/icons/glyphs.js && lune run tools/icons/bake glyphs
```

Put `@` before the name to use one: `Kit.icon(parent, "@car", ...)`, coloured with `ImageColor3`.

### How the meshes and icons reach players

The server builds the car and plant meshes from data in the place file when it starts, and players receive them from there. Nothing has to be uploaded to try the game in Studio. In a **published** game this needs "Allow Mesh / Image APIs" in Experience Settings > Security; without it the cars and trees fall back to plain blocks. Uploading the meshes and listing their ids in `src/server/MeshIds.luau` removes both that need and the wait of about 15 seconds after a server starts.

The icons work the same way: one picture unpacked on each player's device. Without that setting the interface falls back to emoji, unless `assets/roblox/Icons.png` has been uploaded and its id put in `SHEET_ID` in `src/client/UI/Icons.luau`. The flat icons fall back to the coloured ones, unless `assets/roblox/Glyphs.png` is uploaded and its id put in `GLYPHS_ID`. Icons drawn since the last upload are listed under `LATER` in the same file (now the UFO); upload `Icons.png` again to empty that list. The cut corners of the panels and the pictures on the Maps screen need the same setting; without it panels are plain and the pictures stay empty.

The map pictures come from screenshots:

```bash
blender -b --factory-startup -P tools/icons/photos.py -- Pinebrook=shot.jpg Manhaven=other.jpg && lune run tools/icons/bake_photos
```

To upload everything instead, run `lune run tools/link_uploads prepare`, open `build/UploadAssets.rbxl`, run `require(game.ServerStorage.UploadAssets:Clone())("upload")` in the command bar and save the file. `lune run tools/link_uploads` then puts the ids in the source.

`tools/assets/build_blender.py` made the older FBX files and has not been updated for the new town.

## Checks

Needs `rojo`, `lune`, `selene` and `stylua`:

```bash
tools/check.sh
```

This lints the code, checks the map and thousands of random jobs, runs every car through the handling model at 60, 30 and 20 fps, estimates progression pace, then starts the real server and client scripts in a small **imitation** of the Roblox engine where a bot completes deliveries and attacks the remotes.

That catches script errors and rule mistakes. It cannot show how the game feels, performs or looks in Roblox.

## Trust model

Clients send requests such as "accept job J12" and never amounts. The server owns cash, prices, job state and rewards. Arrival is judged from the car's position on the server, and legs finished implausibly fast are held back. Players do simulate their own car's physics, which is normal for responsive driving, so a cheat could still move faster than intended within that limit.
