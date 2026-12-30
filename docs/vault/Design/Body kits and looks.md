---
tags: [design, garage]
---

# Body kits and looks

Three pages in the [[Garage]]:

| Page | What is on it |
|---|---|
| **Paint and wraps** | Any paint colour, 24 wraps, ten sets of wrap colours, second colour, windows |
| **Wheels and body** | 14 wheel designs in any colour, spoilers, bumpers, skirts, hats |
| **Effects** | Underglow and how it moves, tyre smoke, nitro flames, skid marks |

- **Wraps** go round the whole car, and the paint shows through the gaps. So each one looks different on every paint colour, and can also be given another set of colours.
- **Animated wraps** are the most special looks. Lights move across the car all the time. Equaliser, Storm, Data rain and Magma cost £60,000 to £120,000. **Hex pulse and Nebula are sold for Robux only**, 199 each, and can be tried on by anyone. See [[Shop and fairness]].
- **Bought once, kept for good.** Any look already bought is free to put back on, on any of the player's cars.
- **Effects** are what other players notice on the road, so they are where the most special looks are.
- **Prices go up in clear steps**, from Common to Legendary, so there is always a next one to save for.
- **Windows are see-through**, so each tint also sets how clear the glass is, from Limo (almost black) to Ice (clearest).
- **Body kits** are real models, fitted to each car's shape. The fit is worked out by a tool and stored in `KitFits.luau`.
- Looks never change speed or pay, and anyone can try any of them on.

## Season looks

Never sold on their own. See [[Progress]].

| Season | Free | Season Pass |
|---|---|---|
| Frost Run | Icicles wrap, Aqua windows | Blizzard wrap, Snowdrift smoke, Arctic windows, Frostbite flames, Aurora glow, Snowman |
| Neon Nights | Circuit wrap, Neon pink windows | Synthwave wrap, Neon haze smoke, Laser windows, Plasma flames, Arcade glow, Disco ball |
| Harvest Haul | Tartan wrap, Amber windows | Autumn leaves wrap, Bonfire smoke, Maple windows, Hearth flames, Embers glow, Pumpkin |

Everything with its price is in [[Look list]]. The cars themselves: [[Car look]].

## How it works

Code: `src/shared/StyleConfig.luau` (the list), `src/client/World/Paintwork.luau` (wraps), `src/client/Drive/CarEffects.luau` (effects). Wraps are drawn by `tools/wraps/build.py`: one picture fits every car.

An animated wrap has a second, small picture of when each spot lights up. Only that is redrawn, about 15 times a second, and every car with the same wrap shares it. It costs about 1 ms on a PC each time. It slows down on weak devices, stops for cars far away, and stays still in the menu pictures.

> [!warning] No fast flashing
> Lights fade in and out slowly. Fast flicker can make people with photosensitive epilepsy ill.

> [!warning] Add new choices at the end of a list
> The game is published, and saves remember the position in the list, not the name. Moving or removing a choice would change what players have on their cars.
