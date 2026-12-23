---
tags: [building]
---

# How the code is laid out

| Folder | What it holds |
|---|---|
| `src/shared` | Settings and rules used by both sides. Balance is in the `*Config.luau` files |
| `src/server` | Money, jobs, cars, travel between maps, saving, raids, events, purchases |
| `src/client/Drive` | Driving, camera, effects |
| `src/client/World` | Traffic, crashes, weather, lights, the garage room |
| `src/client/UI` | Every menu and the main screen |
| `assets/roblox` | The town, cars, parts and plants, ready to use |
| `tools` | Programs that make the assets |
| `tests` | Automatic checks |

## Who decides what

The server owns money, prices, jobs and rewards. A player's game asks ("accept this job") and never states amounts. Each player's own device moves their car, so driving feels instant; the server checks that trips were not impossibly fast.

## Good to know

> [!warning] Models arrive empty
> With streaming on, a building or lamp appears on a player's device **before its parts do**, and it forgets where its base was. Scripts that need a position use the `Base` attribute stored by the map tool. Forgetting this is what left the street lamps dark.

- There are two maps in one world. Ask `MapConfig.at(x)` on the server or `Here.map()` on a player's device which one something is on.
- Files marked GENERATED are written by tools. Change the tool instead: [[Making models]].
- Tables in this vault are generated too: `lune run tools/vault`.
