---
tags: [design, rules]
---

# Shop and fairness

Many players are children, so these are fixed rules.

- No paid random boxes
- No fake discounts and no false countdowns
- The price is always shown before you press
- Everything needed to progress can be earned by playing, see [[Progress]]
- Offers never appear while driving. The Starter Pack badge comes only when the car stands still between jobs
- Missing a day never takes anything away, see [[Daily rewards]]

## The Season Pass

It has to keep the same rules:

- The free track is complete on its own, and nothing on it was moved to the paid one
- Every prize can be seen before buying, and the days left are always shown
- Paid looks are free to fit, and never change speed or pay
- Each set comes back in a later season, so there is no "last chance"
- A second pass bought in the same season is kept for the next one

It is a **developer product**, not a gamepass, because it is bought again each season.

## Looks for Robux

Hex pulse and Nebula cost 199 Robux each and cannot be bought with cash. They are **gamepasses**: bought once, kept for good, on every car. The four **Rainbow** and four **Thunder** effects (glow style, tyre smoke, nitro flames, skid marks) work the same way, for 99 Robux each. **Molten** and **Starlight** are the matching sets to earn by playing. The rules still hold: they are only looks, the price is on the card, and there are other animated wraps and effects to earn by playing.

## Packs

The **Rainbow Pack** and **Thunder Pack** cost 299 Robux and bring all four effects of their set, which are 396 one by one. They are two bright banners in the shop, with a picture of everything inside; a press on a picture tries it on. The single effects and wraps are sold in the garage, not in the shop. Pet Simulator's packs were the starting point: one loud colour, sun rays, everything in view and one price button. Left out on purpose: its countdowns, "limited" labels and random contents.

- The saving is worked out from the real prices, never typed in
- Someone who already has part of a set is not sold the pack, because buying the rest one by one costs less

## What else is sold

| Item | Robux | What it does |
|---|---|---|
| Starter Pack | 99 | £15,000, 30 minutes of 2x cash and the Airmail wrap. Once per player |
| Courier+ VIP | 399 | +25% cash, gold name tag, VIP title and the Gilded wrap |
| Depot Manager | 199 | The safe holds three times as much, couriers work 12 hours while you are away. See [[Depot]] |
| Armoured Cargo | 149 | Half damage, and raiders need 60% longer to grab |
| Volt EV, Big Stomper | 449, 599 | Legendary cars with legendary pay, +120% and +145%. They never fall behind the best car you have bought |
| Custom number plate | 149 | Up to 8 letters and numbers, checked by Roblox's filter |
| Horn Pack | 99 | Four horns. The classic horn is free for everyone |
| Cash packs | up to 2,999 | £8,000 to £1,600,000. Each bigger one is a better deal |
| Treat the Town | 149 | 2x cash for the whole server for 10 minutes, with the buyer's name. A player's own 2x waits meanwhile |
| Rush hour, supply drop, invasion | 79 each | Starts when the town is free. If the buyer leaves first, it waits in their save |

The **Streak Saver** is offered on the job list after a streak of three or more is lost, until the next delivery is finished.

## The Starter Pack badge

A round picture on the right edge, above the speedometer: the player's own car in the Airmail wrap, the price, and what is in the pack. A press or **U** opens the shop on the pack, so everything in it is seen before paying.

- It comes from the third delivery on, like the shop, and only while the car stands still between jobs. It slides away when the car drives off
- It is hidden during a delivery, a race, the garage and any open window
- It never comes back once the pack is owned
- No countdown and no "best deal" label: it costs the same every day

Code: `src/client/UI/StarterOffer.luau`.

## Gifts

**Gift** at the top of the shop turns the prices into present buttons, which lets a player buy it for somebody **in the same server**.

- The card has seven ready-made messages. Children never write or read free text here
- The present opens when the other player stops or is in the menu, never during a delivery
- If they leave, it waits in a mailbox and comes back with them
- If they already have it, they get cash: £200 for each Robux
- Every gift needs **its own developer product**, because Roblox passes cannot be bought for somebody else

## Built, but switched off

- **Courier Club**, a monthly subscription: £2,500 and 10 minutes of 2x cash a day, and a title. Needs an id in `Club.subscription`
- **Reward ads**: 10 minutes of 2x cash, three a day. Needs `Ads.on` and an id for `AdBoost`
- **Private servers**: a button in the shop. Needs `PrivateServers = true`

Everything is listed in `src/shared/MonetizationConfig.luau`, and **all of it is hidden** until the Roblox numbers are filled in. The full list to create is in [[Robux products]].

Code: `MonetizationService`, `GiftService`, `Treat` and `Personal` on the server; `UI/Gifts`, `UI/Personal` `UI/ShopPage` and `UI/SeasonPage` on the client. Test: `lune run tests/shop`.
