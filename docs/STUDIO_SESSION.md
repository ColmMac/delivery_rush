# Studio session checklist

Everything here needs Roblox Studio or your Roblox account. Steps 1 to 3 get you playing; the rest can come later.

## Before you start

- Roblox Studio installed and signed in on your computer.
- This repository cloned there, on the branch you want to test.
- To let Claude help live: open the project folder in Claude Code on that computer and connect a Studio MCP server. Without one, paste Output errors into the chat.

## 1. Open and play

1. Open `build/DeliveryRush.rbxl`.
2. Open the Output window, then press Play (F5).
3. Expect: you spawn beside a coral hatchback with £500, and Dot, the guide, points you to it.

Saving is off in an unpublished place, so a warning about data is normal here.

## 2. First playtest

Do these in order. Note anything odd, and copy any red text from Output.

- [ ] Follow the tutorial to the end without outside help. Is each step obvious? Does the highlight sit exactly on the button it means? Note any moment you felt lost.
- [ ] Press **E** by the car. You sit down and the camera moves behind it.
- [ ] The car sits level. Wheels touch the road, spin and steer.
- [ ] It accelerates, brakes, reverses, drifts (Space) and boosts (Shift).
- [ ] Hold a drift round a corner. The car should slide and come back, not spin. With a parcel on board a drift timer appears and the receipt shows a style tip.
- [ ] Crashes, landings and nitro shake the camera. It should feel lively, never sickening.
- [ ] Drive hard into a building and over kerbs. It should not flip or fly.
- [ ] **F** gets you out next to the car. **R** puts a stuck car back on the road.
- [ ] Press **Q**, accept a job, follow the blue line, stop in the ring. The parcel loads after about a second.
- [ ] Press **M**, then try clicking the minimap. The full map shows a solid line to this stop and dashes to the next. Scroll zooms, dragging moves, nothing draws outside the map's frame.
- [ ] Deliver it. The receipt adds up and your cash rises.
- [ ] Cancel a job. Then let one run late: it should pay half.
- [ ] Go to Rush Motors and open the showroom. Buying with too little cash is refused.
- [ ] Traffic moves on the left. Hitting a car throws it aside; a fast close pass gives nitro.
- [ ] Drive across the whole town. Buildings should load before you reach them.

To reach later content quickly, use the built-in test commands. They only exist inside Studio. While playing, switch the view to **Server**, open the command bar and run, for example:

```lua
workspace:SetAttribute("Dev", "cash 100000")
```

Other commands in place of `cash 100000`: `xp 5000`, `raid 1`, `event NightShift`, `event Dash`, `event DriftFever`, `event TownGoal`, `event CrateDrop`, `event RushHour`, `event Surge`, `event Rain`, `funnel`, `car VoltEV`, `car BigStomper`.

- [ ] A raid can be escaped by driving hard, and lost by sitting still.
- [ ] Rain looks like rain, and the road feels slippery but fair.
- [ ] `event NightShift`: the sun sets, lamps, windows and headlights come on, and you can still see where you are going. Everything returns to normal afterwards.
- [ ] `event Dash`: blue light columns are visible from far away and the GPS leads to the nearest.
- [ ] `event DriftFever`: ten seconds of sliding in two minutes should be fun, not a chore.
- [ ] Phone > Career: all four views fill in, and tapping a badge wears it as a title.
- [ ] Phone > Garage > Tune: buy an underglow and a trail. Check them on the car, in daylight and at night.
- [ ] At level 5, hire a courier in the phone's Depot tab. The safe fills and Collect pays you.
- [ ] Buy each car and drive it.

## 3. Phone and multiplayer

- [ ] Test > Device: choose a phone in landscape. Buttons do not overlap each other or Roblox's own.
- [ ] Test > start a local server with 2 players. Each sees the other's car move smoothly, with spinning wheels.
- [ ] Each sees the other's name, title, underglow and trail, and hears their horn.
- [ ] A player who leaves takes their car with them.
- [ ] On a real mid-range phone after publishing: at least 30 fps. The town is about 19,000 parts, so this is the main performance risk.

## 4. Publish and turn on saving

1. File > Publish to Roblox. Keep it **private** for now.
2. Game Settings > Security > enable **Studio Access to API Services**.
3. Play, earn some cash, stop, play again. Cash, cars and level should return.

## 5. Sounds

Until this is done there is no engine sound; menus use sounds bundled with Roblox.

**With the script** (all 37 at once). It has not been run against Roblox yet, so add `--list` to the end of the command first to see what it would do.

1. On the Creator Hub, open Credentials (API keys) and create a key with the Assets API, read and write. Keep it private.
2. Find your user ID: the number in your Roblox profile's address.
3. In the project folder, run this with your own key and number:

```bash
ROBLOX_API_KEY=your-key python3 tools/audio/upload.py --user 123456
```

4. It writes the new IDs into `src/shared/SoundConfig.luau`. If it stops part way, run it again; finished files are skipped.
5. Rebuild with `rojo build -o build/DeliveryRush.rbxl`.

If a group owns the game, use `--group` with the group's number.

**By hand:** upload the files in `assets/audio` on the Creator Hub (Development Items > Audio), then paste each number into `id` in `src/shared/SoundConfig.luau`. `file` on each line names its file.

Roblox limits audio uploads per month. Its documentation says 100 free every 30 days; older posts say fewer for accounts without ID verification.

Then listen for: engine pitch following speed without clicks, skids and nitro not drowning the music, and whether the music is still pleasant after 20 minutes. Volumes are in `SoundConfig.luau`.

## 6. Funnels

Roblox records these only from a **published** game, and they take a while to appear.

- In Studio, `workspace:SetAttribute("Dev", "funnel")` prints what would have been sent.
- When live: Creator Hub > your game > Analytics > Funnels. *Onboarding* shows where new players stop. The others are Delivery, Dealership, Upgrades, RobuxShop, TownEvent and Rewards.
- Cash in and out is under Analytics > Economy.
- The steps are listed in `src/shared/AnalyticsConfig.luau`. Do not reorder them once the game is live, or old and new numbers will mix.

## 7. Shop (optional)

Items with `id = 0` stay hidden, so this can wait until the game is fun.

1. On the Creator Hub, open the game > Monetization. Create the passes and developer products listed in `src/shared/MonetizationConfig.luau`.
2. Paste each number into `id`.
3. Test every purchase in Studio, where test purchases are free. Rejoin and check that passes still work.
4. Icons for the two pass cars are ready: `assets/previews/car_VoltEV.png` and `assets/previews/car_BigStomper.png`.

## 8. Blender meshes (optional)

The game already has native-part models. The FBX versions have softer edges and far fewer objects, so they may also run faster.

1. In ServerStorage, create a Folder named `MeshAssets`.
2. Home > Import 3D > choose, for example, `assets/fbx/Vehicles/Hatchback.fbx`. The palette texture is `assets/fbx/DeliveryRushPalette.png`.
3. Keep the imported Model named exactly `Hatchback` and move it into `MeshAssets`.
4. Press Play. Output reports how many models were swapped.

Try one car and one house first. Check size, direction and colour before importing the rest. This swap has never run on a real import, so expect to adjust it.

## Keeping Studio edits

With `rojo serve` running, files in `src/` overwrite the scripts in Studio, so edit scripts in the files. `MeshAssets` is not managed by Rojo: save it in your place file.

## What to tune first

| If this feels wrong | Change |
|---|---|
| Too twitchy or too heavy | `steerLow`, `steerHigh`, `grip` in `VehicleConfig.luau` |
| Too bouncy | `SAG`, `DAMPING_RATIO` in `VehicleDynamics.luau` |
| Timers too tight or loose | `refSpeed` (lower is easier), `grace` in `DeliveryConfig.luau` |
| Money too fast or slow | `basePay`, `payPerStud`, `LevelPayBonus` in `DeliveryConfig.luau` |
| Events too often, prizes too big | `Gap`, `prize`, `goal` in `EventConfig.luau` |
| Badges, mastery or regulars too slow | `CareerConfig.luau` |
| Too much or too little screen shake | `src/client/Drive/Feel.luau` |
| Raids too hard or frequent | `Raid` in `EventConfig.luau` |
| Slow on phones | `StreamingTargetRadius` in `default.project.json` |
