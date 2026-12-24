---
tags: [design]
---

# Daily rewards

![[daily-rewards.jpg|700]]

A wide window with eight cards in a row. Day 2 is the blue "big reward", day 8 the gold "jackpot". One big green button claims today's.

- Day 8 is a **car to keep**, plus cash. Anyone who has it already gets more cash instead.
- **Missing a day loses nothing.** The calendar waits. No streak to break, no countdown.
- Cash grows with level, so it stays worth collecting.
- One week of gifts is worth a car early on and a helping hand later. All gifts together stay under a quarter of income, see [[Economy]].

![[Daily reward list]]

It opens from the Rewards button while a gift is waiting, and from the Rewards page after that.

Code: `src/client/UI/DailyRewards.luau`. Rewards: `src/shared/RewardConfig.luau`. Afterwards run `lune run tools/vault` to refresh the table here.
