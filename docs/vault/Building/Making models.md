---
tags: [building]
---

# Making models

Everything is made by programs, so it can be changed and made again.

## The town

```bash
bash tools/assets/build.sh
```

About 30 seconds. It works out the plan (`build_data.py`), shapes the land round it in Blender's Python (`terrain.py`), packs both (`bake.luau`) and builds the game file.

| File | Makes |
|---|---|
| `city.py` | The plan of the town |
| `metro.py` | All of [[Manhaven]] |
| `outskirts.py` | Everything outside it |
| `terrain.py` | Hills, river, lakes, sea, and what the ground is made of |
| `homes.py`, `buildings.py` | Houses; shops and landmarks |
| `library.py` | Street furniture and fences |
| `region.py` | Helpers for placing things along roads |

To look at models side by side: `python tools/assets/gallery.py build/gallery.json House`, then bake that file. Parts named `Winter` or `WinterGlow` only show in winter, see [[Map]].

> [!tip]
> The ground must stay level by a road. `terrain.py` sees to that, so a new road or car park needs no work there.

## Cars

```bash
BLENDER="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" bash tools/cars/build.sh
rojo build -o build/DeliveryRush.rbxl
```

About 40 seconds. Four Blenders shape the cars side by side without opening a window, then the body kits are fitted to the new shapes and everything is packed. The style to aim for is in [[Car look]].

| File | Makes |
|---|---|
| `specs.py` | The numbers for each car. **Start here** to change one |
| `body.py` | Panels, roof, windows and door gaps |
| `cabin.py` | Seats, dials, steering wheel, parcels |
| `extras.py` | Lamps, grilles, plates, lettering, wings |
| `wheels.py` | Rims and tyres |
| `buggy.py` | The open Trekka |
| `bake.luau` | Packs the result, and sets paint shine and glass |

To see a car while working on it, open Blender and use `live.py`: `live.show(["Hatchback"], "C:/out.png")`. It works through Blender's MCP server too.

> [!tip]
> `live.py` uses Blender's simple Workbench renderer. The EEVEE renderer froze on this computer.

## Parts and plants

`tools/parts` (engines, brakes, spoilers and so on) and `tools/nature` (plants) are also shaped in Blender without a window, then packed. Adding `--sheet picture.png` to the plant command also saves a picture.

## How they reach players

The server builds the shapes when it starts, or uses uploaded copies where it has their numbers. **All of them were uploaded on 29 December 2026**, and so were the icons. A model that changes has to be sent again, see [[Publishing]].
