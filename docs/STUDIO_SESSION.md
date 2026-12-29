# Studio session checklist

Everything here needs Roblox Studio or your Roblox account. Steps 1 to 3 get you playing; the rest can come later.

## Before you start

- Roblox Studio installed and signed in on your computer.
- This repository cloned there, on the branch you want to test.
- To let Claude help live: open the project folder in Claude Code on that computer and connect a Studio MCP server. Without one, paste Output errors into the chat.

## 1. Open and play

1. Open `build/DeliveryRush.rbxl`.
2. Open the Output window, then press Play (F5).
3. Expect: after the opening chase you are sitting in a coral hatchback with £500, and one prompt says **Drive!**

Saving is off in an unpublished place, so a warning about data is normal here.

## 2. First playtest

Do these in order. Note anything odd, and copy any red text from Output.

A new player first sees the opening chase (any key or **Skip** ends it). It plays on the first visit only; in Studio, where nothing is saved, it plays every time. Set `IntroEveryVisit` in `GameConfig.luau` to change that.

- [ ] Follow the prompts at the bottom: drive, turn, get a job, slow down in the ring, deliver it. Each one is a few words with the key to press (or an arrow on the button on a phone), and a cheer when you have done it.
- [ ] Menu buttons pop up as you play: Garage and Map after the first delivery, Rewards after two, the rest after three.
- [ ] After the first delivery an arrow leads you to your first upgrade, and after the second to the daily gift.
- [ ] Nothing gets you out of the car: not Space, F or E. After Reset Character in the Roblox menu you are back in it.
- [ ] The car sits level. Wheels touch the road, spin and steer.
- [ ] It accelerates, brakes, reverses, drifts (Space) and boosts (Shift).
- [ ] Hold Shift for a second and a half at speed: the nitro tile fills, the car glows and **CHARGED!** shows. Hit a traffic car: it blows up and you drive on.
- [ ] Drive hard into a building and over kerbs. It should not flip or fly.
- [ ] **F** gets you out next to the car. **R** puts a stuck car back on the road.
- [ ] Press **N** for the job list and choose one, follow the blue line, roll slowly through the ring. The parcel loads in just over half a second, without stopping.
- [ ] Deliver it. The results screen adds up and your cash rises. Buy a part from it, then drive off: it closes.
- [ ] Cancel a job. Then let one run late: it should pay half.
- [ ] Press **G** for the garage. The car turns on its stand, and any car, part or look can be tried on. Buying with too little cash is refused. A bought car is yours to drive at once, and My cars switches back.
- [ ] Traffic moves on the left. Hitting a car throws it aside; a fast close pass gives nitro.
- [ ] Drive across the whole town. Buildings should load before you reach them.

To reach later content quickly, use the built-in test commands. They only exist inside Studio. While playing, open the command bar and run, for example:

```lua
workspace:SetAttribute("Dev", "cash 100000")
```

Other commands in place of `cash 100000`: `xp 5000`, `raid 1`, `event CrateDrop`, `event RushHour`, `event Surge`, `event Rain`, `event BigOrder`, `event Race`, `race`, `car VoltEV`, `car BigStomper`.

- [ ] A raid can be escaped by driving hard, and lost by sitting still. The raiders come from behind or round a corner, follow over the grass, and a charged nitro blows them up.
- [ ] `event BigOrder`: a green plate (above the small map, on a phone under the wallet) says how many parcels are in the bar. Deliver one and it counts up.
- [ ] `breakdown` puts somebody stranded just ahead. Take a long haul from the job list: there is always one on the way.
- [ ] Open and close the job list ten times quickly, with N, the button and the cross, and take a job from it.
- [ ] Rain looks like rain, and the road feels slippery but fair.
- [ ] At level 5, hire a courier in the phone's Depot tab. The safe fills and Collect pays you.
- [ ] Buy some cars and drive them. Each has its own weight and grip.
- [ ] In the garage, open Performance, Looks and Body kit. Fit something from each. The car on the street changes too.
- [ ] Drive to the speedway north of town, stop on the start line and press **T**. Drive a lap for a medal.
- [ ] Run `event Race` and press **Y**. After a minute you are on the grid. Drive the three laps, and you end up on the road outside the track. `race` skips the minute. The first time, a plate at the bottom explains the nitro; `forget takedown` shows it again next race. Drive through one of the others, then blow one up.
- [ ] Open Goals. The season, ranks, town book and titles all show, and a delivery moves them.
- [ ] Jobs shows a different picture for each kind of delivery.
- [ ] Hold A or D at speed with W held, then straighten up. You get a slide, then a short boost.

## 3. Phone and multiplayer

- [ ] Test > Device: choose a phone in landscape. Buttons do not overlap each other or Roblox's own. Steer in the slot at the left; past its glowing end the car drifts.
- [ ] Plug in a controller, or use Test > Controller emulator: every key cap on the screen turns into a controller button, and back when you press a key. The touch buttons go while it is used.
- [ ] Test > start a local server with 2 players. Each sees the other's car move smoothly, with spinning wheels.
- [ ] Two Roblox friends in one server both see +10% beside their cash. This has only been checked with imitation players.
- [ ] With 2 players, run `race`. They go through each other; a charged nitro throws the other one over, and they can drive on.
- [ ] A player who leaves takes their car with them.
- [ ] Between jobs, a new player sees a goal under the track at the top. Finishing a goal pays out and shows the next one.
- [ ] With 3 parcels delivered, the next one is chased by a single raider.
- [ ] On a real mid-range phone after publishing: at least 30 fps. The town is about 21,000 parts, so this is the main performance risk.

## 4. Publish and turn on saving

1. File > Publish to Roblox. Keep it **private** for now.
   Then turn on **Allow Mesh / Image APIs** in Experience Settings > Security, or the cars and trees will be plain blocks and the icons plain emoji.
2. Game Settings > Security > enable **Studio Access to API Services**.
3. Play, earn some cash, stop, play again. Cash, cars and level should return.

### See where players leave

Funnels fill in only from the published game, about a day after the first events. On the Creator Hub, open the game > Analytics.

| Chart | Shows |
|---|---|
| Funnels > Onboarding | Joined, intro, car, phone, first job, collected, deliveries 1 to 3, first new car |
| Funnels > Delivery | Every job: Accepted, Collected, Delivered. Filter by job type |
| Funnels > Race | Every race: Invited, Joined, On the grid, Green light, Lap 2, Last lap, Finished, On the podium. Filter the last two by place |
| Funnels > Garage | Every garage visit: Opened, Could afford a car, Bought |
| Funnels > Starter goals | The six opening goals, in order: first parcel, upgrade, free cash, 3 parcels, first chase, next car |
| Custom events > DeliveryLost | Why a job ended early: given up, stolen or smashed, and whether the parcel was loaded (2) or not yet (1) |
| Custom events > Takedown | Every nitro takedown: raider, racer or traffic |
| Custom events > Race, Raid, Breakdown | How each of those went |
| Custom events > Learned | The first time each player drives, steers, uses nitro or drifts, and how many deliveries they had made |
| Custom events > Returned | Players coming back, and after how many days |
| Custom events > RankUp, Star, SeasonTier, BookMilestone, RegularServed, BigOrder | Which long-term goals people reach |
| Custom events > LeftGame | Minutes played, how far they got and what they were doing when they left |

The biggest drop between two steps is the first thing to fix. To watch the steps in Studio, set the `FunnelLog` attribute on Workspace to true and read Output.

## 5. Sounds

Until this is done there is no engine sound; menus use sounds bundled with Roblox.

1. Upload the files in `assets/audio` on the Creator Hub (Development Items > Audio).
2. Give the game permission to use them if asked.
3. Paste each number into `id` in `src/shared/SoundConfig.luau`. The comment on each line names its file.

## 6. Shop (optional)

Items with `id = 0` stay hidden, so this can wait until the game is fun.

1. On the Creator Hub, open the game > Monetization. Create the passes and developer products listed in `src/shared/MonetizationConfig.luau`.
2. Paste each number into `id`.
3. Test every purchase in Studio, where test purchases are free. Rejoin and check that passes still work.
4. Icons for the two pass cars are ready: `assets/previews/car_VoltEV.png` and `assets/previews/car_BigStomper.png`.

## 7. Blender meshes (optional)

Cars and plants already use Blender meshes and are not affected by this. For buildings, the FBX files are the older designs, so this only makes sense with FBX files you make yourself.

1. In ServerStorage, create a Folder named `MeshAssets`.
2. Home > Import 3D > choose, for example, your own `HouseTownBrick.fbx`. The older files' palette texture is `assets/fbx/DeliveryRushPalette.png`.
3. Keep the imported Model named exactly `HouseTownBrick` and move it into `MeshAssets`.
4. Press Play. Output reports how many models were swapped.

Try one house first. Check size, direction and colour before importing the rest. This swap has never run on a real import, so expect to adjust it.

## Keeping Studio edits

With `rojo serve` running, files in `src/` overwrite the scripts in Studio, so edit scripts in the files. `MeshAssets` is not managed by Rojo: save it in your place file.

## What to tune first

| If this feels wrong | Change |
|---|---|
| Too twitchy or too heavy | `steerLow`, `steerHigh`, `grip` in `VehicleConfig.luau` |
| Too bouncy | `SAG`, `DAMPING_RATIO` in `VehicleDynamics.luau` |
| Timers too tight or loose | `refSpeed` (lower is easier), `grace` in `DeliveryConfig.luau` |
| Money too fast or slow | `basePay`, `payPerStud`, `LevelPayBonus` in `DeliveryConfig.luau` |
| Raids too hard or frequent | `Raid` and `Personal` in `EventConfig.luau` |
| Takedowns too easy or too rare | `Hold`, `Armed`, `Reach` in `TakedownConfig.luau` |
| Racers catch up too much | `catchUp` under `Race` in `EventConfig.luau`; `most = 0` turns it off |
| Touch steering too quick or too tame | `LOCK`, `FIRST` in `UI/Controls.luau`; `THUMB_...` in `VehicleDynamics.luau` |
| Too many or too few guard rails | `FenceConfig.luau`; `Most = 0` takes the new ones away |
| Slow on phones | `StreamingTargetRadius` in `default.project.json` |
