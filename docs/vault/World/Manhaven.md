---
tags: [world]
aliases: [Second map, City map]
---

# Manhaven

The late-game map: a big New York style city in the same winter as [[Map|Pinebrook]]. Every delivery there pays **twice the cash**. It was built from the pictures in [[City look]].

![[city-square.jpg|700]]

## Getting there

- Reach **level 20**, then pay **£400,000** once. A notice says when it can be unlocked.
- Open the map with **M**, choose the **Manhaven 2x** tab and press the green button. After that you can travel both ways for free.
- You arrive on the bridge with the skyline ahead.
- You cannot travel in the middle of a delivery or a [[Speedway]] run.
- The game remembers which map you were on. See [[Saving]].

![[city-unlock.jpg|700]]
![[city-bridge.jpg|700]]

## What pays double

The delivery itself, with its tips and bonuses. It shows as its own line, **Manhaven 2x**, on the receipt, and job cards already show the doubled price. Supply crates pay double as well. Experience is not doubled. It multiplies the total, after every other bonus has been added up.

![[city-receipt.jpg|700]]
![[city-jobs.jpg|700]]

## Places

| Place | What is there |
|---|---|
| The Bridge | Blue steel suspension bridge, where you arrive |
| Beacon Square | Billboards, the tower of adverts, glowing red steps, café tables, crowd barriers |
| Crown Tower | The tallest tower, with a plaza, flags, ice rink and tree |
| Grand Terminal | Stone station with arched windows and a clock |
| Exchange | Columned stone hall among the offices |
| Brownstone Row | Brick terraces with steps up to coloured doors |
| Central Green | Park with a drive through it, pond, fountain and low stone wall |
| Uptown, Battery, Pier Side | More blocks, the south end, and the warehouses by the water |

98 buildings, 126 delivery stops and 97 junctions. The streets are a grid of wide avenues and narrower cross streets, with a green cycle lane, red bus lanes, yellow signals on grey arms, steam stacks, subway entrances, food carts and yellow cabs.

![[city-avenue.jpg|420]] ![[city-brownstones.jpg|420]]
![[city-terminal.jpg|420]] ![[city-tower-plaza.jpg|420]]
![[city-park.jpg|420]] ![[city-night.jpg|420]]

![[city-map.jpg|700]]

## Good to know

- Both maps are in the same game file, 9,000 studs apart, so friends on either map share a server.
- The regular customer and the town book's doors are only in Pinebrook. The [[Speedway]] is too.
- Nobody walks the pavements yet. The reference pictures have crowds. See [[To do]].

## Changing it

- Price, level and pay: `src/shared/MapConfig.luau`
- Streets and buildings: `tools/assets/metro.py`, then rebuild. See [[Making models#The town]]
- Travelling and unlocking: `src/server/TravelService.luau`
- To jump there while testing: [[Build and test#Shortcuts while testing in Studio]]
