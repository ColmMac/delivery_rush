---
tags: [design, garage]
---

# Garage

One full-screen menu for everything about cars. The car turns on a lit stand in a workshop. **There is no dealership in town.**

![[garage.jpg|700]]

## Pages

| Page | What it does |
|---|---|
| Change car | Every car, with price and stats. Pick one to see it on the stand. **A bought car is driven at once.** The My cars tab lists only yours, with a Switch to this car button. The bar under the cards scrolls: drag it, use its arrows or the mouse wheel |
| Performance | Six parts, each stock plus three stages. The part itself is shown beside the car. [[Parts and stages]] |
| Paint and wraps | Paint, wraps, second colour, windows. [[Body kits and looks]] |
| Wheels and body | Wheels, spoilers, bumpers, skirts and hats |
| Effects | Underglow, tyre smoke, nitro flames, skid marks. They play on the stand while you look |

## Rules

- **Try before you buy.** Tapping anything puts it on the car straight away, even if you cannot afford it.
- The panel shows how each number changes before you pay. Green means better.
- The price is on the button. If you are short, the button says how much is still to go.
- A look is bought once. After that its card says Owned, and it is free to fit on any car.
- Leaving without buying puts the car back as it was.

The pictures on the cards are drawn to stay sharp. How: [[Car look]].

## Opening it

**G**, or the Garage button. It appears after the first delivery. All keys are in [[Controls]].

The room must stay longer than the camera distance of the biggest car, or the camera ends up behind the wall and the screen goes black.

Code: `src/client/UI/Garage.luau` (menu) and `src/client/World/Workshop.luau` (room, stand and camera). The server checks every purchase in `VehicleService`.
