# Studio session checklist

Everything here needs Roblox Studio or your Roblox account. Steps 1 to 4 get you playing; the rest can come later.

## Before you start

- Roblox Studio installed and signed in on your computer.
- This repository cloned there, on the branch you want to test.
- To let Claude help live: open the project folder in Claude Code on that computer and connect a Studio MCP server. Without one, paste Output errors into the chat.

## 1. Open and play

1. Open `build/DeliveryRush.rbxl`.
2. Open the Output window, then press Play (F5).
3. Expect: you spawn beside a coral hatchback, with £500 and a phone button on the right.

Saving is off in an unpublished place, so a warning about data is normal here.

## 2. Run the self-test

1. Press Play and get into the car.
2. Switch the view to **Server**, open the command bar and run:

```lua
workspace:SetAttribute("Dev", "check")
```

3. Output lists each check as `ok` or `FAIL`: models, pivots, sounds, wheels on the ground, saving and frame rate. Paste any `FAIL` lines into the chat.

Some lines start with `--`. Those are notes, such as a sound that has no file yet.

## 3. First playtest

Do these in order. Note anything odd, and copy any red text from Output.

- [ ] Press **E** by the car. You sit down and the camera moves behind it.
- [ ] The car sits level. Wheels touch the road, spin and steer.
- [ ] It accelerates, brakes, reverses, drifts (Space) and boosts (Shift).
- [ ] Drive hard into a building and over kerbs. It should not flip or fly.
- [ ] **F** gets you out next to the car. **R** puts a stuck car back on the road.
- [ ] Press **Q**, accept a job, follow the blue line, stop in the ring. The parcel loads after about a second.
- [ ] Deliver it. The receipt adds up and your cash rises.
- [ ] Cancel a job. Then let one run late: it should pay half.
- [ ] Go to Rush Motors and open the showroom. Buying with too little cash is refused.
- [ ] Traffic moves on the left. Hitting a car throws it aside; a fast close pass gives nitro.
- [ ] Drive across the whole town. Buildings should load before you reach them.

To reach later content quickly, use the built-in test commands. They only exist inside Studio. While playing, switch the view to **Server**, open the command bar and run, for example:

```lua
workspace:SetAttribute("Dev", "cash 100000")
```

Other commands in place of `cash 100000`: `time 22` (night; 0 to 24 is the hour), `fresh` (new-player checklist again), `xp 5000`, `raid 1`, `event CrateDrop`, `event RushHour`, `event Surge`, `event Rain`, `car VoltEV`, `car BigStomper`.

- [ ] A raid can be escaped by driving hard, and lost by sitting still.
- [ ] Rain looks like rain, and the road feels slippery but fair.
- [ ] At level 5, hire a courier in the phone's Depot tab. The safe fills and Collect pays you.
- [ ] Buy each car and drive it.

**Newer features.** Getting in, deliveries, the pace meter, the full map, City Sprint, night and the showroom were run in Studio in the fourth session. The rest has only been tested outside it.

- [ ] The loading screen appears, then lifts by itself.
- [ ] The first-shift checklist ticks along, pays £500 once and is replaced by "Next: Haulster".
- [ ] Traffic cars stand on the road, stop at red and queue without overlapping. Lights change.
- [ ] Pedestrians walk the pavement at the right height and hop aside when you drive at them or press **H**.
- [ ] `time 19`: dusk falls. Lamps light the pavement from the lamp heads, headlights come on, and you can still read the road.
- [ ] The big wheel turns with level cabins, and the lighthouse sweeps at night.
- [ ] A crash shakes the camera and makes a sound. Output shows no "failed to load sound" lines; if it does, change that `fallback` in `SoundConfig.luau`.
- [ ] Start a Rush Shift from the Jobs tab. The timer runs and a medal is paid at the end.
- [ ] **Pace meter:** collect a parcel and drive fast, then slowly. The needle should follow without twitching, and the receipt should be close to the bonus shown.
- [ ] Stop in the white middle of the ring for "Perfect stop!".
- [ ] Press **M** for the full map.
- [ ] `workspace:SetAttribute("Dev", "time 22")`: windows light up, and none is too bright.
- [ ] Drive past a landmark (a **?** on the minimap). It pays once and the **?** becomes its icon.
- [ ] Level 3 or above: Jobs, City Sprint, **Race**. Follow the purple route to the finish. Note your time against gold.
- [ ] Holding **Shift** for nitro does not lock the mouse.
- [ ] Claim a milestone in Rewards, then fit its underglow or paint in the Garage. A second player sees both.
- [ ] On foot, **C** brings your car to a sensible spot.

## 4. Phone and multiplayer

- [ ] Test > Device: choose a phone in landscape. Buttons do not overlap each other or Roblox's own.
- [ ] Test > start a local server with 2 players (`tests/studio/TwoPlayers.server.luau` does this by script). Allow a few seconds after joining, then each sees the other's car move smoothly, with spinning wheels.
- [ ] A player who leaves takes their car with them.
- [ ] On a real mid-range phone after publishing: at least 30 fps. The town is about 20,400 parts, so this is the main performance risk.

### Letting a script play

`tests/studio/Autopilot.client.luau` drives the car, delivers and runs the City Sprint. It is not part of the game. Copy it into StarterPlayerScripts of a **copy** of the place and press Play. In the **Client** view run `workspace:SetAttribute("Auto", "deliver 2")` or `"sprint"`. Results go to the `AutoLog` value under your player.

## 5. Publish and turn on saving

1. File > Publish to Roblox. Keep it **private** for now.
2. Game Settings > Security > enable **Studio Access to API Services**.
3. Play, earn some cash, stop, play again. Cash, cars and level should return.

## 6. Sounds

Until this is done there is no engine sound; menus use sounds bundled with Roblox.

1. Upload the files in `assets/audio` on the Creator Hub (Development Items > Audio).
2. Give the game permission to use them if asked.
3. Paste each number into `id` in `src/shared/SoundConfig.luau`. The comment on each line names its file.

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
| Raids too hard or frequent | `Raid` in `EventConfig.luau` |
| Slow on phones | `StreamingTargetRadius` in `default.project.json` |
