---
tags: [building]
---

# Making models

Everything is made by programs, so it can be changed and made again.

## The town

```bash
bash tools/assets/build.sh
```

About 20 seconds. It works out the plan (`build_data.py`), shapes the land round it in Blender's Python (`terrain.py`), packs both (`bake.luau`) and builds the game file.

| File | Makes |
|---|---|
| `city.py` | The plan of the town |
| `outskirts.py` | Everything outside it |
| `terrain.py` | Hills, river, lakes, sea, and what the ground is made of |
| `homes.py`, `buildings.py` | Houses; shops and landmarks |
| `library.py` | Street furniture and fences |
| `region.py` | Helpers for placing things along roads |

To look at models side by side: `python tools/assets/gallery.py build/gallery.json House`, then bake that file. Parts named `Winter` or `WinterGlow` only show in winter, see [[Map]].

> [!tip]
> The ground must stay level by a road. `terrain.py` sees to that, so a new road or car park needs no work there.

## Cars, parts and plants

Shaped in Blender without opening its window, then packed. For cars:

```bash
blender -b --factory-startup -P tools/cars/build.py -- --out build/cars
lune run tools/cars/bake
```

`tools/parts` (engines, brakes, spoilers and so on) and `tools/nature` (plants) work the same way. Adding `--sheet picture.png` to the car or plant command also saves a picture.

## How they reach players

The server builds the shapes when it starts, or uses uploaded copies where it has their numbers. **Cars, bushes, grass and icons are uploaded. The new trees, tuning parts and body kits are not yet**, see [[Publishing]].
