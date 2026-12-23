---
tags: [design, cars]
aliases: [Car references]
---

# Car look

The target for every car: crisp folded panels, clear glass and a cabin worth looking into. The five pictures below are the references. They are from another game: match the quality, never copy its names, signs or models.

![[cars.jpg|700]]
*All 32 cars as they are in the game.*

> [!note] The reference pictures are only on the computer they were added on
> They belong to somebody else, so `Images/References` is left out of the shared repository.

## The references

### Police saloon
![[car-1.png|600]]
![[car-2.webp|600]]
Flat panels that meet at sharp folds. Black sills, slatted grille, lamps set in dark surrounds.

### Blue fastback taxi
![[car-3.webp|600]]
Long sloping rear window, lettering on the door, a sign on the roof.

### Yellow taxi van
![[car-4.webp|600]]
Upright and roomy. Big windows show the seats and the load.

### Yellow taxi buggy
![[car-5.webp|600]]
No doors or roof, just a frame. Everything inside is on show.

## What makes it work

- **Folds, not curves.** Few large flat panels with a narrow bevel where they meet. Gloss does the rest.
- **You can see in.** Seats with coloured inserts, big white dials, a steering wheel, a parcel hanging from the mirror, and the driver.
- **Black outlines.** Sills, window seals, door gaps and grilles are black, so the shape reads from far away.
- **Real lamps.** Dark surround, separate lenses, an amber strip.
- **Small true details.** Number plate, door handles, wipers, aerial, bright wheels with many spokes.

## Our own touches

- Each car keeps its own character and a plate of its own, such as PIP 01 or V12.
- The things inside are parcels, because this is a delivery game.
- The Trekka is now an open dune buggy.

![[buggy.jpg|600]]

## Rules when adding a car

- An ordinary avatar must fit under the roof. The build tool lowers the seat to help.
- Anything of the driver's that would poke through the roof or a side window is hidden. In narrow cars that is often the arm by the window.
- Town traffic has dark windows, because nobody is inside.

## Sharp pictures in the garage

Roblox does not smooth the edges of small 3D pictures, which made the cars look jagged and blurry. Each picture is now several copies on top of each other, each moved by part of a pixel, so the edges come out smooth. Weaker devices use fewer copies. Code: `src/client/UI/Preview.luau`.

See [[Garage]], [[Body kits and looks]], [[Making models]] and [[Car list]].
