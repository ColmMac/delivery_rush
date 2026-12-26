---
tags: [world]
---

# Map

Pinebrook, a small country town in early winter, with a ring road round it, then country roads out to the places that make long jobs worth driving. Real hills, a river you can wade through, lakes, fields and woods. The look comes from [[Map look]].

The second map is [[Manhaven]], a big city for late in the game.

```mermaid
graph TD
    Speedway --- Ring[Motorway ring]
    Ridge[North Ridge] --- Ring
    Farmland --- Ring
    Ring --- Town[Pinebrook]
    Ring --- Docks
    Docks --- Works[Motor Works]
    Forest[Forest Way] --- Ring
    Lakeside --- Ring
```

| Place | What is there |
|---|---|
| Main Street | Brick shopfronts, town hall and square with the big tree, bank, fire station, the Dispatch HQ |
| Maple Ridge, Church Hill, Willow Creek, Quarry Side | Neighbourhoods: six kinds of house, gardens, church, school, clinic |
| Highway 27 | Through the middle: diner, pizza, fuel station, grocery, hardware |
| Motorway | A fast ring road with ramps |
| Docks | Cranes, containers and warehouses by the water |
| Motor Works | The factory |
| [[Speedway]] | The race track, north of town. No delivery goes there |
| Farmland, Forest Way, North Ridge, Lakeside | Homes, farms and scenic roads |

![[docks.jpg|420]] ![[factory.jpg|420]]
![[motorway.jpg|420]] ![[highstreet.jpg|420]]
![[diner.jpg|420]] ![[church.jpg|420]]
![[farm.jpg|420]] ![[farmland.jpg|420]]

## Winter

Snow on the roofs, falling snow, wreaths and strings of lights show from December to February and are taken away for the rest of the year. To force it, set `Winter` in `src/shared/GameConfig.luau` to `"On"` or `"Off"`.

![[farmhouse.jpg|420]] ![[farmhouse-no-snow.jpg|420]]

## Guard rails

Rails stand along the roads at the edge of each map, where there is nothing further out. They show the way and stop a car that would leave the map; it slides along instead of sticking. After every eight rails two are left out, which is where raiders come from. Junctions, addresses, trees and town streets are kept free. The rails round the motorway are solid now as well, except for one in ten.

The game places them when a server starts (`src/server/Fences.luau`), so moving a road moves its rails. How many, how far apart and how high: `src/shared/FenceConfig.luau`. `lune run tests/fences` draws where they are, in `build/fences.svg`.

## The map screen

![[map.jpg|700]]

**M** opens it. Tap anywhere to drop a pin and the arrows on the road take you there. The tabs at the top switch between Pinebrook and [[Manhaven]]. It shows districts, your next stop, crates and the race track.

Exact positions are in [[Place list]].

## Changing the map

The town is written as a program, then baked. Edit `tools/assets/city.py` (town), `outskirts.py` (everything outside) or `terrain.py` (hills, water, ground), then rebuild: [[Making models#The town]].
