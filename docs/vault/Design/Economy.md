---
tags: [design]
---

# Economy

**Money in:** [[Jobs]], [[Daily rewards]], quests, play time, [[Speedway]] medals and races, crates, the [[Depot]].
**Money out:** cars, [[Parts and stages]], [[Body kits and looks]], couriers, and [[Manhaven]] (£400,000, once).

- Players start with £300 and the Pip City.
- Car prices run from £2,000 to £1,500,000. Better cars pay more for each job, so a car helps to buy the next.
- From level 20, [[Manhaven]] pays double for every delivery. It costs about as much as a supercar, so it is a real choice.
- Levels go to 30. After that, extra experience earns courier stars.
- Bonuses **add up**, they do not multiply: 2x cash in a rush hour (+50%) pays 2.5x, not 3x. Only Manhaven multiplies the total.
- Quests, gifts, crates and season cash grow with level, so they stay worth having.

## How fast it should go

Quick at the start, then slower and slower. The targets are in `RewardConfig.Pace`:

| Moment | Target |
|---|---|
| First car | 4 to 11 minutes |
| Cars bought in the first hour | 3 to 5 |
| Longest wait for one car | under 4.5 hours |
| Every car | 35 to 60 hours |
| Share of income from gifts | under 25% |

`lune run tests/economy` plays the whole game through with everything that pays: jobs, events, races, quests, gifts, boosts, the depot. Add `casual`, `regular` or `keen` for the kind of player, and `pass` for the paid season track. At the last count, 40 minutes a day bought every car in about 42 hours, or 75 days. **Before 24 December 2026 it took 10 hours, or 14 days.**

> [!warning] How well these players drive is a guess
> Set the figures at the top of `tests/economy.luau` from real numbers once the game is live.

The world tests play through thousands of random jobs and check the pace. They fail if a car takes far too long, or no time at all, to earn. Run them after changing a price: [[Build and test]].

> [!note] Why stages cost what they do
> The first prices made players spend so much on parts that cars came too slowly. Cutting them to 5%, 9% and 20% of the car's price went too far: two jobs nearly filled a car. They are now 5%, 14% and 35%, so the first stage is a quick treat and the last has to be saved for. Fitting everything to the first car costs about £4,800.
