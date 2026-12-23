---
tags: [design]
---

# Daily rewards

![[daily-rewards.jpg|700]]

"COME BACK EVERY DAY": a dark full screen with eight cards in a row. Days 2 and 8 are big and gold. One yellow button claims today's.

- Day 8 is a **car to keep**, plus cash. Anyone who has it already gets more cash instead.
- **Missing a day loses nothing.** The calendar waits. No streak to break, no countdown.
- Cash grows with level, so it stays worth collecting.

![[Daily reward list]]

It opens from the Rewards button while a gift is waiting, and from the Rewards page after that.

Code: `src/client/UI/DailyRewards.luau`. Rewards: `src/shared/RewardConfig.luau`. Afterwards run `lune run tools/vault` to refresh the table here.
