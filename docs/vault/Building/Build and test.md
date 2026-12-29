---
tags: [building]
---

# Build and test

Needs `rojo`, `lune`, `stylua` and `selene`.

| Do this | Command |
|---|---|
| Build the game file | `rojo build -o build/DeliveryRush.rbxl` |
| Every check | `bash tools/check.sh` |
| Only the game rules and menus | `lune run tests/integration` |
| Raider chases and next minute trips | `lune run tests/raids` |
| Whole [[Speedway]] races | `lune run tests/race one`, then `two` |
| Are our racers fair, for every car | `lune run tests/racecheck` |
| The settings page | `lune run tests/settings` |
| Rebuild the map | `bash tools/assets/build.sh` |
| One of six parts of the world checks | `lune run tests/world 1/6` |
| How cars drift | `lune run tests/driftcheck` |
| Nitro takedowns, raiders out of sight, touch steering, prompts, the job list | `lune run tests/takedowns road`, `race`, `hands` |
| Where the guard rails are, with a drawing in `build/fences.svg` | `lune run tests/fences` |
| Refresh the tables in this vault | `lune run tools/vault` |

The checks run the real scripts in a small imitation of Roblox. They find broken rules and errors. They cannot tell you how it feels or looks, so play it in Studio too: [[Studio test log]].

## Shortcuts while testing in Studio

In the command bar while playing, on either side (**Server** or **Client**). The output window says `[Dev] done` when it worked:

```lua
workspace:SetAttribute("Dev", "cash 100000")
```

`fragile` puts a fragile parcel on your roof at once. `breakdown` gives you a long trip with somebody stranded 220 to 420 studs ahead. Both replace the delivery you are on.

Also `xp 5000`, `deliveries 10`, `raid 1`, `car Supercar`, `map Manhaven` (or `map Pinebrook`), and `event` with `RushHour`, `Surge`, `Rain`, `CrateDrop`, `BigOrder` or `Race`. `race` skips the invitation and goes straight to the grid. They do nothing in the published game.
