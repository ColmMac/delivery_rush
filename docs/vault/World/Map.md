---
tags: [world]
---

# Map

A central town, a motorway ring around it, then country roads out to the places that make long jobs worth driving.

```mermaid
graph TD
    Speedway --- Ring[Motorway ring]
    Ridge[North Ridge] --- Ring
    Farmland --- Ring
    Ring --- Town[Town Centre]
    Ring --- Docks
    Docks --- Works[Motor Works]
    Forest[Forest Way] --- Ring
    Southside --- Ring
```

| Place | What is there |
|---|---|
| Town Centre | Wide avenues, shops, offices, glass towers, the Dispatch HQ |
| Motorway | A fast ring road with ramps |
| Docks | Cranes, containers and warehouses by the water |
| Motor Works | The factory |
| [[Speedway]] | The race track, north of town |
| Farmland, Forest Way, North Ridge, Southside | Homes, farms and scenic roads |

![[docks.jpg|420]] ![[factory.jpg|420]]
![[motorway.jpg|420]] ![[highstreet.jpg|420]]

## The map screen

![[map.jpg|700]]

**M** opens it. Tap anywhere to drop a pin and the arrows on the road take you there. It shows districts, your next stop, crates and the race track.

Exact positions are in [[Place list]].

## Changing the map

The town is written as a program, then baked. Edit `tools/assets/city.py` (town) or `tools/assets/outskirts.py` (everything outside), then rebuild: [[Making models#The town]].
