# What keeps players in the game

What the research says, what was built from it, and what to do next.

**How reliable is this?** Most Roblox pages could not be opened from the build environment, so these points come from search summaries of the linked pages. Check a page before relying on an exact number.

## In order of impact

| # | Finding | In the game now |
|---|---|---|
| 1 | The first minutes decide whether a player ever returns. Teach by doing, one step at a time, with visual cues instead of text. [1][2] | Seven-step tutorial with a guide, spotlights and a practice delivery |
| 2 | Next-day return reflects onboarding; next-week return reflects progression. Roblox's recommendations weigh both, plus playing with friends. [3][4][5] | Next goal always on screen, ranks, badges, friend bonus, weekly table |
| 3 | Progression strengthens a good loop but cannot replace one. Mastery, identity and social ties last longer than numbers going up. [6] | Car mastery, titles, styling, regulars, tips for skill |
| 4 | Good arcade driving rewards risk rather than punishing mistakes, and music carries much of the energy. [7][8] | Near misses, drift and perfect-stop tips, chase music. Late jobs still pay |
| 5 | Convincing engines blend several recordings by revs and load. [9] | Low and high engine loops blended by speed and throttle |
| 6 | You cannot fix what you do not measure. Roblox funnels show the exact step where players leave. [10][11] | Seven funnels, two lifetime ladders, all cash in and out |

One summary said Roblox gives no extra credit for playing past 60 minutes a day. [4] That fits the house rules in [DESIGN_IDEAS.md](DESIGN_IDEAS.md): aim for a good half hour that people want to repeat, not for endless sessions.

## Working within Roblox's analytics limits

- Only published games record events, and only from the server.
- Up to 10 funnels of 100 steps, and three custom fields per event. The game uses 7 funnels.
- About 120 events a minute plus 20 per player online. The game keeps below that and drops the least important first.

## What to do with the first real numbers

1. **Onboarding funnel first.** Find the largest single drop and fix only that.
2. **Then next-day return.** If it is low although the tutorial is finished, the driving loop is not fun enough yet. More rewards will not fix it.
3. **Then next-week return.** Look at the career and car ladders for the point where people stop.
4. Change one thing at a time, and wait for enough players before judging.

## Sources

1. [Onboarding](https://create.roblox.com/docs/production/game-design/onboarding)
2. [Onboarding techniques](https://create.roblox.com/docs/production/game-design/onboarding-techniques)
3. [Retention](https://create.roblox.com/docs/production/analytics/retention)
4. [Recommended For You: valuing long-term retention](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575)
5. [Recommended For You: algorithm and analytics](https://devforum.roblox.com/t/boost-your-discovery-with-the-improved-recommended-for-you-algorithm-and-analytics-for-creators/3587441)
6. [Progression systems are not retention](https://rowatcher.com/news/progression-systems-are-not-retention-roblox-devs-confuse-these)
7. [Crazy Taxi](https://segaretro.org/Crazy_Taxi)
8. [Crazy Taxi: World Tour developers on music and map design](https://automaton-media.com/en/interviews/what-are-the-indispensable-elements-crazy-taxi-world-tour-inherits-developers-talk-about-the-importance-of-music-balancing-freedom-map-design/)
9. [Loop-based car engine design](https://www.audiokinetic.com/en/loop-based-car-engine-design-with-wwise-part-2)
10. [Funnel events](https://create.roblox.com/docs/production/analytics/funnel-events)
11. [Event types](https://create.roblox.com/docs/production/analytics/event-types)
