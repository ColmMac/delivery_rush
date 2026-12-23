---
tags: [building]
---

# Making models

Everything is made by programs, so it can be changed and made again.

## The town

```bash
python tools/assets/build_data.py
lune run tools/assets/bake
rojo build -o build/DeliveryRush.rbxl
```

`city.py` is the town, `outskirts.py` everything outside it, `library.py` the buildings and street furniture.

## Cars, parts and plants

Shaped in Blender without opening its window, then packed. For cars:

```bash
blender -b --factory-startup -P tools/cars/build.py -- --out build/cars
lune run tools/cars/bake
```

`tools/parts` (engines, brakes, spoilers and so on) and `tools/nature` (plants) work the same way. Adding `--sheet picture.png` to the car or plant command also saves a picture.

## How they reach players

The server builds the shapes when it starts, or uses uploaded copies where it has their numbers. **Cars, plants and icons are uploaded. The new tuning parts and body kits are not yet**, see [[Publishing]].
