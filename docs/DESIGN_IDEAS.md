# Design ideas

**In** means it is coded. The rest are proposals, best first within each section.

## The loops

| Loop | Length | What drives it | State |
|---|---|---|---|
| Delivery | 1 to 3 min | Clock, tip, streak | In |
| Session | 20 to 40 min | Quests, playtime rewards, next car | In |
| Week | Days | Daily calendar, shift card, weekly quest | In |
| Season | 28 days | Free and paid season tracks, ranks, town book | In |
| Collection | Weeks | 29 cars, upgrades, colours | In |
| Depot | Weeks | Hire ten couriers for a steady income | In |

A regular player is modelled to buy the first car after about 5 minutes and the last after about 42 hours (`lune run tests/economy`). After that, the depot and the dearest looks absorb some more. **The game still needs more new things to do at that stage**, not only more to buy.

## Gameplay

**In:** seven delivery kinds, raider chases, rush hour, surge pricing, supply drops, rain (less grip, more pay), courier depot, traffic and near misses, drifting that refills nitro.

1. **Co-op convoy.** Two to four players move one big load; some drive the cargo, others block raiders. Gives friends a reason to join.
2. **Weekly route race.** The same fixed route for everyone, with a leaderboard for each car class.
3. **Food heat.** Hot orders cool as you drive. A gentler version of fragile.
4. **Second district.** Hills, a tunnel or a harbour, opened at level 10.
5. **Raider boss.** A server-wide armoured truck that players chase together for a shared payout.

## Learning by playing

There is no tutorial level. A new player starts behind the wheel and gets one short prompt at a time, chosen from what they are doing right now (`src/shared/TutorialConfig.luau`). A skill is ticked off the first time they do it, nothing blocks them from doing something else, and menu buttons only appear once they are useful. The first delivery gets twice the usual time. Keep every prompt to five words or fewer; a test checks this.

## Coming back

**In:** seven-day calendar that keeps your place however long you are away, five-stamp shift card (any days of the week), playtime rewards that end after an hour, daily and weekly quests, seasons with a free and a paid track, ranks for each delivery kind, a town book with a daily regular customer, titles, +10% pay beside a friend, and a big order the whole server fills together.

None of this has been measured with real players yet.

1. **Regulars with stories.** The daily regular could say a line or two that changes with their hearts.
2. **Badges, a global leaderboard and notifications.** All need the published game.

## Robux

**In (hidden until IDs are added):**

| Moment | Offer |
|---|---|
| A car costs more than you have | The smallest cash pack that covers it, beside the price |
| You just lost a streak | Streak Saver on the receipt, and on the job list until the next delivery |
| Just started | Starter Pack |
| Wants to be nice | Gifts, Treat the Town, starting an event |
| The safe keeps filling up | Depot Manager |
| Wants to earn faster | Courier+ VIP, 2x Cash |
| Wants more choice | Priority Dispatch |
| Raids are too tough | Armoured Cargo |
| Wants to stand out | Volt EV, Big Stomper, Hex pulse and Nebula wraps, number plates, horns |
| Likes the season | Season Pass, on the season page and in the shop |

**Next:** stickers. The monthly club, reward ads and private servers are built but switched off. Cosmetics sell without affecting fairness.

**House rules.** Many players are children, so:

- Everything needed to progress can be earned by playing.
- Offers never appear while driving, and closing one is always easy.
- Prices are always shown. No fake discounts, false countdowns or paid random boxes.
- No punishment for logging off.

These also protect the game: Roblox restricts paid random items, and players leave games that feel like a trap.

## What to measure once live

1. Share of new players who finish a first delivery. Below about 80% means the start is confusing.
2. Players who return the next day.
3. Where players stop on the car ladder.
4. Raid escape rate. Aim for 60 to 75%.
