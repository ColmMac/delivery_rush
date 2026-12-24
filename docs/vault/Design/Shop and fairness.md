---
tags: [design, rules]
---

# Shop and fairness

Many players are children, so these are fixed rules.

- No paid random boxes
- No fake discounts and no false countdowns
- The price is always shown before you press
- Nothing that is earned by playing is ever sold, see [[Progress]]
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

The **Rainbow Pack** and **Thunder Pack** cost 299 Robux and bring all four effects of their set, which are 396 one by one. They are two bright cartoon blocks at the top of the shop, with a picture of everything inside; a press on a picture tries it on. Pet Simulator's packs were the starting point: one loud colour, sun rays, everything in view and one price button. Left out on purpose: its countdowns, "limited" labels and random contents.

- The saving is worked out from the real prices, never typed in
- Someone who already has part of a set is not sold the pack, because buying the rest one by one costs less

The shop has eighteen passes and seven one-off items, all listed in `src/shared/MonetizationConfig.luau`. **They are all switched off** until their Roblox numbers are filled in. See [[Publishing]].
