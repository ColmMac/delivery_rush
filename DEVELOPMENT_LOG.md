# Development log

Overnight session. Newest phase last. Test counts come from `tools/check.sh`.

## Phase 1: Understand the project

- Read all source, tools and tests. Findings are in `OVERNIGHT_AUDIT.md`.
- Baseline: 117 of 117 tests pass, lint is clean, formatting check fails.
- Rebuilt the town data with the existing scripts and got identical files, so the generators are safe to extend.

## Phase 2: Code quality and security

- Saves: a write now succeeds only while this server holds the lock, and reports honestly when it did not. Fixes purchases being confirmed without a save, and late retries re-locking a released profile. Autosaves are spread out.
- Gamepasses: ownership is confirmed with Roblox instead of trusting the client-raised event.
- Teleport check for cars (`VehicleService.movedFairly`), now required to collect supply crates.
- Raids end without a bonus when there is no car to chase.
- Changing car retries seating for a second instead of relying on one attempt.
- Route finding is precomputed: each distance is now a table lookup instead of a full search.
- Tests: 121, all passing. New ones cover each fix above except seating, which needs real Roblox.

## Phase 3: The city

- New landmark library (`tools/assets/landmarks.py`): hospital, cinema, petrol station, school, fire station, library, Ferris wheel, lighthouse, tower crane and a half-built office. They fill plots that were empty, so the map is the same size.
- Shops: some now have flats above them. The yards behind them are market squares or car parks with bins, food trucks and stalls.
- Roads: traffic lights at the ten busiest junctions, stop lines, denser zebra crossings, and centre lines that stop short of crossings. Street-name signs at corners.
- Two new stop kinds, Medical and Civic, give 106 delivery stops in place of 98.
- Saved parts on containers, fences, lamps and pines. The city is 20,418 parts, up 5% from 19,369.
- Checked: lint, 121 tests, Blender renders. The traffic lights are static until Phase 8.
- Not checked: frame rate and streaming on a real device.

## Phase 4: Vehicles

- Four new cash vehicles, built with the existing generator: Bramble 4x4 (£4,800, fragile jobs), Colt 72 (£13,500, drifts), Titan 750 box truck (£34,000, slow, best pay per job) and Aurora X (£150,000, end goal).
- Each car can now set its own drift grip, steering speed, body lean and nitro size. Cars that set nothing drive as before.
- Steering turns in more gently at speed. Small taps no longer dart the car sideways.
- Camera: higher behind tall vehicles, eases out after passing an obstacle, look-back (C or right stick click), a short shake on impact (off when reduced motion is on).
- On foot: "Call my car" button (C or D-pad left) and a tag floating over the parked car. When the car is stuck, a hint explains how to reset.
- Dearer cars need a courier level. The server enforces it and the showroom shows it. In the pacing simulation the level always arrives before the money does.
- Showroom: turning preview, and a line saying what each car is good at.
- Checked: 137 tests, including every car's handling at 60, 30 and 20 fps.
- Not checked: how the cars feel to drive. That needs a person in Studio.

## Phase 5: Delivery variety

- Order twists on about a third of offers: Big tipper, In a hurry, Heavy load (slows the car while loaded) and the rare Golden order (2.75x). They sit in one table in `DeliveryConfig` and get their own receipt line.
- New Medical run type from the hospital and pharmacy. Its speed tip is worth up to 100% of the fee.
- Rush Shift: an optional 8-minute challenge with bronze, silver and gold medals, a cooldown and a saved best score. Timed and counted on the server (`ShiftService`).
- A new player's first job is close, short and has 50% more time.
- Civic buildings are delivery targets.
- Zenith V12 went from £60,000 to £75,000 because average income rose by about 13%.
- Checked: 148 tests, including medals, cooldown, level lock and pay lines.

## Phase 6: UI

- Phones: panels and text are about 35% larger than before on a typical handset. Short screens get a shorter phone panel with the same text size, and the jobs button sits beside the wallet, away from both thumbs.
- "Next job" card: after a delivery the best-paid nearby offer can be accepted with one tap or T, without opening the phone.
- Loading screen with a progress bar and tips. It lifts when the save has loaded, or after 25 seconds at most.
- Hints name the controls actually in use (keyboard, gamepad or touch). Opening the phone with a gamepad selects its first button.
- Buttons respond to the mouse. Job cards show their twist and an outline in its colour.
- The loading-screen test failed when this phase was first committed, because the imitation engine lacked three calls it uses. Fixed in the next commit.
- Checked: approximate screenshots in Chromium at 1280x720 and 844x390. Roblox's own text rendering still needs a look in Studio.

## Phase 7: Progression

- Eight lifetime milestones with 26 tiers (`MilestoneConfig`), claimed from the Rewards page. Players with existing saves keep their delivery count and best streak.
- Cosmetic unlocks: six special paints (copper, chrome, gold and others) and six underglow colours. Both are earned from milestones and cannot be bought.
- Streak rewards at 5, 10, 15 and 20 on-time deliveries, then every ten.
- Vehicle levels came with Phase 4.
- The save gains five optional fields. Older saves load unchanged and bad values are repaired as before.
- Checked: 161 tests.

## Phase 8 – World immersion

**Done**
- **Traffic obeys traffic lights.** 32 cars on 8 loops brake, queue and pull away. Timings are precomputed from server time, so every client agrees without networking. `tools/traffic/search.luau` finds the schedules; tests check a full 288 s cycle for overlaps and red-light running.
- **Traffic lights change**, on a shared 24 s cycle. **Pedestrians** walk the pavements near the camera and hop aside, shouting, when you mount the kerb. They are decoration: no collisions, no penalty.
- **Day and night** over 20 minutes, with a small pool of real lamp lights near the camera and headlights on player vehicles after dark.
- The big wheel turns, the lighthouse sweeps at night and fountains spray.

**Bugs found and fixed**
- Traffic cars had no saved pivot, so Roblox would have positioned them by the middle of the model, half sunk into the road. The test engine wrongly assumed the origin and hid it; both are fixed. The cargo box on the van was affected in the same way.

**Needs Studio**: night brightness, lamp light position, how pedestrians look up close, and frame rate on a phone.

## Phase 9 – Audio and game feel

- Seven new original sounds, synthesised in `tools/audio/synth.py`: crash, nitro, whoosh, horn, level up, coins, night ambience.
- Crashes sound harder the more speed you lose; near misses rise in pitch with the combo; the receipt counts up with a coin tick; crickets replace street noise at night.
- Horn on H, L3 or the touch button. Pedestrians hop aside for it. Only the driver hears it for now.
- Controller rumble on impact (off when the player asks for reduced motion). A speaker button on the phone mutes the game for the session.
- **No asset IDs were invented.** Every `id` in `SoundConfig` is still 0. Until the wavs are uploaded, one-shot sounds fall back to files bundled with Roblox, and the engine, skid, rain, city and night loops are silent.

**Needs Studio**: whether each bundled fallback file still exists in the current client, and the volume balance.

## Phase 10 – Economy balancing

`tools/economy/report.luau` prints income per minute by job type and car, upgrade payback and courier payback. It assumes a player who averages 62% of top speed; nobody has played this to confirm it.

| Finding | Change |
|---|---|
| VIP paid about 1.7x the next best ordinary job per minute | Base £240 → £215, per stud 0.27 → 0.21, tighter clock |
| Secure cargo came second by a wide margin | Base £260 → £230, per stud 0.24 → 0.21 |
| Express was almost never late, so "tight clock" was untrue | Reference speed 38 → 43, slightly higher pay; never less than 16 s |
| Maxing all four parts cost about 3x the car | Upgrade cost cut by about 30% |
| Gamepass cars were upgraded at starter-car prices (£800 for a tier 4 engine) | They now count as an £8,000 car |
| The tenth courier needed 41 hours to repay itself | £45 a minute instead of £30, price growth 1.28 instead of 1.35; the tenth now takes 17 hours |

Pacing after the changes: second car at about 8 minutes, Strada 22, Kestrel 50, Zenith 121, Aurora 231. Starting money stays at £500.

**Recommended next, once there are real players**: compare measured pay per minute with the report, and tighten Standard and Long haul clocks, which are still generous.

## Phase 11 – Onboarding

- A four-step "first shift" checklist (get in, accept, collect, drop off) runs until the first delivery. On phones it is a single line. Nothing blocks the player and there is no pop-up to dismiss.
- The first delivery pays a £500 welcome bonus, once, from the server.
- Afterwards the same spot shows the next car to save for. When it is affordable, N or a tap points the GPS at Rush Motors.

## Phase 12 – Final QA

- `tools/check.sh` passes in full for the first time: build, format, lint, 53 world checks, 128 integration checks.
- Every effect tied to a town model now also handles models that stream in after the client starts. Before this, a slow join could have left lights unlit or the wheel still.
- The type checker (`luau-lsp`) still lists about 30 warnings, such as union narrowing it cannot follow. They were read through and none points to a runtime fault. It is not part of `check.sh`.
- Reviewed again: every remote goes through `Network.handle` with a cooldown; no client can send an amount; `StartShift`, `ClaimMilestone` and `SetGlow` check type, ownership and state. The welcome bonus depends on the saved delivery count.
- Known gap: leaving and rejoining clears the seven-minute Rush Shift cooldown. The most it gains is an earlier start.
- README, Studio checklist and design notes updated. New Studio commands: `time N` and `fresh`.

## After Phase 12 – Playing together

- "Couriers of the week" board beside the spawn: most delivery money earned this week, in a separate ordered store for each week. Unsaved sessions are never submitted.
- Friend bonus: 10% more delivery pay while a Roblox friend is in the same server.
- Fallback sounds now use only bundled files the game already relied on. A web search suggested `swoosh` is no longer supported and could not confirm two others. Nitro is silent until its wav is uploaded.
- The cinema was renamed to Lumen to avoid a real chain's name.
- `World/Quality.luau`: when the frame rate stays under 32 for three four-second windows, the client drops shadows, pedestrians, lamp lights and distant traffic in two steps. The thresholds have not been measured on a device.
- Other players hear your horn, from your car.

## Second session – Discovery, customers and a self-test

- **Bug fixed:** Roblox's mouse lock uses Shift, the same key as nitro, and was left on. It is now off in the place settings.
- **Sights:** 12 landmarks to find by driving past. Each pays £150 (scaled by level) once and turns from **?** to its icon on the minimap. The server judges position and ignores teleports. New "Sightseer" milestone and the Postcard paint.
- **Customers:** the receipt ends with a named customer, a star rating and a short comment that reflects how the drop went. It never changes the pay. An address always has the same name.
- **Self-test for Studio:** `workspace:SetAttribute("Dev", "check")` checks models, pivots, wheel contact, sounds, saving and frame rate in the real engine and prints the result. It has only been run in the imitation engine so far.
- **Closed gap:** the Rush Shift cooldown is now saved, so rejoining no longer clears it. Leaving partway through a shift also counts.
- **City Sprint:** a time trial from the Jobs page (level 3). One nine-point route a week, the same for everyone, timed by the server from the moment the car crosses the start line. Medal times follow the car's own top speed, so the starter car can win gold. Each medal pays once a week. The gold pace (60% of top speed on average) is modelled, not driven, and may need changing after a playtest.
- **Bug fixed:** the Jobs page did not redraw when the player's level or car changed, so the Rush Shift card could stay hidden.
- Looked at the town's part count (about 20,400) and left it alone: most of it is identical simple parts, which Roblox draws together. Measure with the self-test before cutting detail.

## Third session – Review of every system, and the pace meter

**Pace (requested):** the faster a parcel arrives, the more it pays, up to 80% on top of the fee (130% for medical runs). It replaces the old speed tip, which stopped at 35%. `shared/Pace.luau` holds the rule. The delivery card shows a live meter (Running late, Steady, Quick, Blazing) that projects the finish from the driving so far and shows the bonus it would earn. The server alone decides the pay. In the pay model this raises income by 5 to 18%, more for faster driving. In simulated drives the meter was within 8 points of the real result.

**Fixed**
- A fourth pop-up used to delete the first one unread. Messages now queue.
- Hitting traffic hard played the crash sound twice.
- Cars that drove out of range could keep smoking and humming; a half-loaded car could collect spare emitters.
- B on a controller got you out of the car even with the phone open. It now closes the phone first.
- Mute was forgotten on rejoining. It is now saved.

**Added**
- Perfect stop: loading or unloading within 6 studs of the middle of the ring adds up to 10% of the fee.
- Full map: M, View/Select on a controller, or a tap on the minimap. Other couriers nearby appear in purple.
- About 60% of the town's windows light up through dusk and go off at dawn.
- Confetti for on-time drops, levels and medals. Long drifts are called out.
- Notices when Rush Shift, City Sprint and the depot unlock.
- `tests/world` takes `town` or `cars` so its halves run side by side in `check.sh`.

## Fourth session – First run in Roblox Studio

Everything under "Tested in Studio" ran in the real engine on a Windows PC, driven by scripts and simulated keys. Nobody has judged the feel of the driving, no real phone was used, and nothing was heard.

**Fixed: found in Studio, retested there**

| Problem | Fix |
|---|---|
| Roblox's menu buttons covered the cash card. The game read the height of Roblox's top bar at start-up, when it is still 0 | Layout follows the bar's real size and updates when it changes |
| On phones "Get out" sat on DRIFT, the job card covered the Jobs button and the checklist, and the hint covered DRIFT | New touch layout. No overlaps on six emulated phones and tablets; an iPhone 7 had a 5-pixel one, since narrowed but not measured again |
| Getting in threw the car about 4.5 studs and could spin it right round | The car is held for 0.2 s while the driver is attached: 0.06 studs at most over five tries |
| You spawned with your back to the car, and E did nothing while it was off screen | The camera turns to the car, and E asks the server (`EnterVehicle`), which checks the distance |
| A car on its roof stayed there | It is put back on its wheels after 1.5 s |
| A car bought at Rush Motors said "In use" and could not be driven | The button now says "Drive it" and works |
| The showroom stayed open after driving away, when the server would no longer sell | It closes by itself |
| Notices after a delivery appeared behind the receipt | They wait for it to close |
| Parked cars crept downhill, about 0.05 studs a second | Suspension pushes along the ground's own slope; no movement in 10 s |
| At night windows glared white and headlights were weak | Warmer, dimmer windows; wider, brighter headlights |
| `Dev "time 22"` moved the clock 22 seconds instead of to 22:00 | 0 to 24 now means the hour |
| The close button was an empty box | A character the font has |

**Tested in Studio**

- Start-up: no red errors. Self-test in the car: 29 of 29. Sounds without files are notes, not failures.
- Starter car: 0 to 83 studs a second in about 6 s; brakes, reverse, drift and nitro respond. Crashes at up to 180 studs a second, drops and kerbs never flipped it.
- Three deliveries by the autopilot. The receipt paid a little more than the meter showed each time (£110 for £98, £84 for £70, and a bonus of 12% of the fee where 4% was shown). In the last, the meter never moved more than 0.2 points of share between frames. Perfect stops worked.
- City Sprint finished in the starter car: 149.5 s, bronze.
- Frame rate: 59 to 60 on this PC; 60 with a Galaxy A16 emulated. The emulator changes the screen, not the speed of the processor, so this says nothing about a real phone.
- Two players: both drive, each sees the other move as smoothly as their own car (0 frozen frames of 586), and a leaver's car goes too. In the first few seconds after joining other players jump about. Roblox's own walking characters did the same, so it is not the car code.

**Not tested**: how it feels; sound; a real phone; a published server with saving; raids, rain, the depot, Rush Shift and other cars at speed in Studio; the floating "Your car" and destination tags, which the screenshot tool cannot show.

**Worth asking a player**: a full handbrake turn drops the starter car from 97 to 16 studs a second, and the body hardly leans in corners.

New tools: `tests/studio/Autopilot.client.luau` and `tests/studio/TwoPlayers.server.luau`. Automated checks: 228.
