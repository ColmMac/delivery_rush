# Overnight report

## 1. Summary

All twelve phases have been implemented. The game has more to drive, more to deliver, a livelier town, clearer screens, long-term goals, and a guided start.

**Nothing has been played in Roblox Studio.** Everything was checked with scripts, an imitation of the Roblox engine and approximate screenshots. Treat how it feels, looks, sounds and performs as unknown until you have worked through `docs/STUDIO_SESSION.md`.

All work is on the branch `claude/quirky-galileo-oshn3j`. Nothing was merged to `main`. The brief asked for separate branches for large changes; this environment only allows pushing to one, so each phase is its own commit or shares one with its neighbour.

## 2. Files

| Area | New | Main changes |
|---|---|---|
| Server | `MilestoneService`, `ShiftService`, `LeaderboardService`, `FriendService`, `SightService`, `SprintService`, `SelfTest` | saving, deliveries, economy, vehicles, raids, purchases |
| Shared | `MilestoneConfig`, `CosmeticConfig`, `TrafficSignals`, `DayCycle`, `WalkPaths`, `SightConfig`, `SprintConfig`, `Customers` | delivery, vehicle, reward, sound and depot settings, traffic paths, route finding |
| Client | `UI/Onboarding`, `World/Ambience`, `CarFinder`, `CityModels`, `DayNight`, `Pedestrians`, `Quality`, `src/first/Loading` | HUD, phone, showroom, controls, camera, effects, audio, traffic |
| Tools | `tools/assets/landmarks.py`, `tools/economy/report.luau`, `tools/traffic/search.luau` | city, vehicle and audio generators, test engine |
| Assets | 7 sounds, landmark and vehicle models with previews | rebuilt `City.rbxm`, `Vehicles.rbxm`, `Props.rbxm`, `build/DeliveryRush.rbxl` |
| Docs | `OVERNIGHT_AUDIT.md`, `DEVELOPMENT_LOG.md`, this file | README, Studio checklist, design notes |

Full list: `git diff --stat 097d4ea`.

## 3. Features added

- **Town:** hospital, cinema, school, fire station, library, petrol station, big wheel, lighthouse and more. 106 delivery stops, stop lines and crossings. Working traffic lights that 32 cars obey, pedestrians, day and night.
- **Vehicles:** Bramble 4x4, Colt 72, Titan 750 and Aurora X. Cars differ in drift, steering, lean and nitro. Call-my-car, look-back and impact shake.
- **Deliveries:** medical runs, four order twists including rare golden orders, Rush Shift with medals.
- **Interface:** readable phone screens, one-tap next job, loading screen, hints for the controls in use, mute button.
- **Progression:** nine lifetime milestones, earned paints and underglow, streak rewards, vehicle level gates.
- **Playing together:** weekly leaderboard board at the spawn, 10% friend bonus.
- **Pace meter:** faster deliveries pay up to 80% more, shown live while you drive. Neat parking adds up to 10%.
- **City Sprint:** a weekly time trial with medals set for the car you drive.
- **Discovery and character:** 12 landmarks to find, and named customers who rate each drop.
- **Slow devices:** scenery extras step down automatically.
- **Feel:** crash, nitro, horn, coin and night sounds, controller rumble.
- **First minutes:** four-step checklist, £500 first-delivery bonus, next-car goal.
- **Balance:** changes and reasons are in the Phase 10 log entry.

## 4. Bugs found and fixed

1. A failed save could be reported as successful, so a purchase could be confirmed without being saved.
2. A late save retry could lock or overwrite a save that another server held.
3. Gamepass ownership trusted an event the client can raise. It is now checked with Roblox.
4. Teleporting cars could collect every supply crate.
5. Raids never ended for a player with no car, then paid an escape bonus.
6. Traffic cars and the cargo box had no saved pivot, so Roblox would have placed them half sunk.
7. Changing car relied on a single attempt to seat the player.
8. The VIP, Secure and gamepass-upgrade prices were out of line with the rest.
9. Slow route searches when creating offers; all players autosaving at once.
10. `tools/check.sh` failed on formatting. It now passes.

## 5. Remaining bugs and risks

- **Phone performance is the largest unknown.** The town is about 20,400 parts, 5% more than before, plus pedestrians and lights. The game now drops shadows and extras by itself when the frame rate stays below 32, but that rule is a guess until measured.
- Until the wavs in `assets/audio` are uploaded, the engine, skid, rain, nitro, city and night sounds are silent. No asset IDs were invented.
- Pedestrians and traffic are drawn by each player's own machine. Knocking a car aside is seen only by the driver who hit it.
- Players simulate their own cars, so a cheat could drive somewhat too fast within the server's tolerance.
- The type checker still lists about 30 warnings. They were read and judged harmless.

## 6. Tests performed

| Check | Result |
|---|---|
| Rojo build, StyLua, Selene | Pass, no lint warnings |
| `tests/world` (map, traffic, jobs, handling, pacing) | 60 of 60 |
| `tests/integration` (real scripts in the imitation engine, including attacks on the remotes) | 162 of 162 |
| Interface screenshots at 1280x720 and 844x390 | Looked at; approximate, drawn in a browser |
| Blender renders of town and vehicles | Looked at; not Roblox lighting |

The session began with 117 tests and ends with 222. **Not done:** Studio play, real multiplayer, real saving, purchases, frame rate, sound.

## 7. Needs testing in Studio

`docs/STUDIO_SESSION.md` has the full checklist. The most likely to need adjusting:

1. Frame rate on a mid-range phone.
2. How each car drives, above all the Colt's drift and the Titan's weight.
3. Brightness at night (`time 900` jumps to dusk).
4. Traffic and pedestrian height, and lamp light positions.
5. The leaderboard board at the spawn: position, readability, and scores once the game is published.
6. Saving, loading and shop purchases in a published private place.

## 8. Incomplete

- Uploading sounds and creating shop items. Both need your Roblox account.
- Other clients do not see a car another player knocked aside.
- Standard and Long haul clocks are still generous. They were left alone until real players can be measured.

## 9. Recommended next steps

1. Open `build/DeliveryRush.rbxl` in Studio and do sections 1 to 4 of the checklist. Section 2 is a one-line self-test that prints what works in the real engine.
2. Fix whatever that shows before adding anything.
3. Upload the audio and paste the IDs into `SoundConfig.luau`. The engine sound will change the feel most.
4. Publish privately and test saving with a second account.
5. Then consider co-op convoys or a second district, described in `docs/DESIGN_IDEAS.md`.
