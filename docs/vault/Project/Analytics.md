---
tags: [project]
---

# Analytics

Why do players leave? The game sends ten funnels, and a handful of events at the moment somebody goes. They appear on the Creator Hub under **Analytics**, about a day after the first players. Only the published game sends anything.

## Start here

1. Open **Explore** and pick the event **LeftGame**. Break it down by custom field 1: what players were doing when they left.
2. Break it down by custom field 3: what had gone wrong in the three minutes before.
3. Take the biggest one and open its funnel to see the exact step.
4. Compare with how many players do that thing at all. Most players leave while delivering because that is most of the game. The Raid, Screens and Setback funnels already make that comparison.

## Which chart answers what

| Question | Look at |
|---|---|
| Where do new players give up? | Funnel **Onboarding** |
| Did they leave during a raid? | Funnel **Raid**: everybody missing before "Chase over" left the game |
| Did losing the parcel make them leave? | Funnel **Setback**, split by "What - Parcel stolen" |
| Did they leave in the garage or the shop? | Funnel **Screens**, split by screen: everybody missing before "Closed it" left with it open |
| Did they leave just after closing it? | The same funnel, last step. Or event **LeftAfter** |
| Did they leave during a breakdown? | Event **LeftGame**, "Repairing a breakdown" or "Near a breakdown" |
| Do they bother to help? | Funnel **Breakdown** |
| Did they leave during a race? | Event **LeftDuring**, "In a race": field 2 says which lap and how well it went |
| Was it lag? | Event **LeftQuality**: frame rate and ping |
| Do they look in the garage but not buy? | Funnel **Garage**, split by what they could afford |
| Do they see the price and turn back? | Funnel **Shop** and event **RobuxOffer** |

## The ten funnels

Ten is Roblox's limit. A new one has to replace another.

| Funnel | Steps | Split by |
|---|---|---|
| Onboarding | Joined, game loaded, intro, in the car, drove off, job accepted, collected, delivered, the second job in three steps, then deliveries 3, 5 and 10 | |
| Delivery | Accepted, stopped at the pickup, collected, stopped at the last door, delivered, accepted the next job | Job, deliveries, map |
| Raid | Raiders on their way, chase began, 20 and 40 seconds in, chase over, still here a minute later, delivered | First chase or later, deliveries, car tier |
| Screens | Opened, 10 and 30 seconds in, closed, still here 30 seconds later | Screen, deliveries |
| Setback | Something went wrong, 15 seconds, 1 and 3 minutes later, delivered | What, deliveries |
| Breakdown | On the way, drove up to it, began the repair, first job done, all fixed, delivered | Deliveries |
| Race | Invited, said yes, on the grid, green light, laps 1 and 2, finished, back in town, delivered | Deliveries, what they were doing when asked |
| Garage | Opened, opened a section, tried something, bought something | What they could afford, deliveries |
| Shop | Opened, looked for 5 seconds, tapped a price, bought | Where from, deliveries |
| Starter goals | The six goals, in order | |

> [!important] Two kinds of drop
> In **Raid**, **Screens** and **Setback**, whoever is missing from a step **left the game**. It does not matter if they won or lost. The exceptions are the last "Delivered" steps: those players may simply not have delivered again.
> In the others, a missing player may also have done something else, such as cancelled the job or driven past the breakdown. The events below tell those apart.

What counts as a setback: parcel stolen, parcel smashed, delivered late, missed a next minute delivery, cancelled a job, gave up a repair, gave up a race, blown up in a race, ran out of time in a race, won nothing in a race, time trial failed, caught by a saucer, reset the car.

## When somebody leaves

| Event | Its number | Field 1 | Field 2 | Field 3 |
|---|---|---|---|---|
| LeftGame | Minutes played | Doing | Deliveries so far | What went wrong in the last 3 minutes |
| LeftDuring | Seconds they had been doing it | Doing | How it was going | The delivery underneath |
| LeftAfter | Seconds since the last thing that happened | The last thing | The one before | |
| LeftQuality | Frames per second | Frame rate | Ping | Left, idle for 2 minutes, kicked, or server closed |
| LeftLoading | Seconds waited | | | |

If a player is doing several things at once, "Doing" is the most telling one: a race, then a repair, then raiders, then an open screen, then the rest.

## How things turned out

| Event | Its number | Says |
|---|---|---|
| JobOver | Seconds since accepting | On time, late, cancelled (before or after the pickup), stolen or smashed. Which job, and what happened on the way |
| RaidOver | Seconds | Escaped, blew them all up, shot to pieces, grabbed or called off |
| Breakdown | Seconds the repair took, or 0 | Fixed quickly, fixed, gave up, drove past or called away to a race |
| Race | Place, or 0 | Finished, out of time or gave up |
| Takedown | 1 | What was blown up with the nitro: a raider, a rival in a race or traffic |
| Bought | Price | Car, part or look, which one, and where |
| RobuxOffer | Robux | Which item, bought or closed, and where |

There are also the older ones: Learned, Returned, Invasion, Lap, BigOrder, RankUp, Star, ShiftDone, BookMilestone, RegularServed, SeasonTier, CashTrack, Gift, MapUnlocked and Travelled.

## Good to know

- Skipped steps count as done, so a step that only some players take never goes in front of one that everybody takes.
- Filters look at the **first** step only. That is why the end of a raid is an event, not a filter.
- A "later" step is only sent if the player really was still there. Somebody who delivers and leaves 10 seconds after a setback is not counted as having stayed.
- Roblox accepts 120 requests a minute, plus 20 per player. When it gets close, new runs of Screens are left out whole, because half a run would look like somebody leaving.
- The list of steps is in `AnalyticsConfig.luau`. Once the game is out, only add onboarding steps at the end: saves remember the number.
- The open screen, taps, frame rate and idle time come from the player's own device. They are checked, but a cheater can lie about their own.

## Try it in Studio

Run this in the command bar on the **Server** side while playing, then watch the output:

```lua
workspace:SetAttribute("FunnelLog", true)
```

`lune run tests/analytics` makes somebody leave in every situation and checks what is sent.

Code: `src/server/Analytics.luau`, `src/shared/AnalyticsConfig.luau`, `src/client/Track.luau`.
