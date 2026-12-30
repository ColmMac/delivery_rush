---
tags: [design]
---

# Interface

Two looks, from two sets of reference pictures.

![[main-screen.jpg|700]]

## Everywhere but the garage

- **Near-black panels** with two corners cut off, a black outline and a rim. Orange rim for windows, grey for what is in them, gold for the best prize.
- **Heavy italic capitals** with a black outline (Montserrat). Small print is grey.
- **Coloured pictures** for everything you can open, win or deliver.
- **Orange** for the way forward, **green** for accepting, buying and money, **yellow** for the shop and prizes, **blue** for a second choice, **red** to close.
- Every button shows its key, or its controller button: a cap on the corner, or just the letter on the small menu tiles. See [[Controls#The right button for the right device]].

## In the garage

Rounded dark glass, flat white icons, amber for what is chosen, Builder Sans. The user likes it as it is. The prompts of [[Learning to play]] use it too.

## On the road

**Keep it uncluttered.** The left side is only cash, six small tiles and the small map. The track at the top shows the way to the next stop, and clicking it opens the job. Between jobs it shows your level and, under it, what to aim for next. Jobs has no tile: **Choose a job**, N or the track open it.

[[Events and raiders|Town events]] pop up as a notification when they start and then leave. After that they show on the job list, and crates on the small map.

The one exception is **Deliver together**, the bar the whole town fills. It has a plate of its own with a green rim, above the small map on a computer and under the wallet on a phone, away from the delivery track at the top and from the thumbs. It says how many parcels of how many, what to do next, who just brought one, how many were yours and what a full bar pays you. A small mark shows where the bar will be with the parcel in your car. Code: `UI/BigOrder.luau`.

The Starter Pack badge stands above the dial until the pack is owned, and makes way for menus and races. See [[Shop and fairness]].

The dial, nitro and reset are bottom right. On a phone the menu is a line of tiles at the top, clear of the thumbs, with the small map under it at the right: a circle. The Starter Pack badge is on the left there, and makes way for the shared bar. The delivery track is a little smaller there and sits in Roblox's own top bar, between Roblox's buttons and the menu, so that the raiders panel under it leaves the road in view. Where there is no room for it, as on some tablets, it goes below that bar.

## After a delivery

![[results.jpg|700]]

The pay counts up line by line, the total lands with confetti, and **Next up** sells the most expensive car you can afford as soon as there is money for the next one, else the cheapest part the car still needs. Buying plays a sound that rises with each one, then the next part slides in. If you cannot afford it, it shows how much is missing. With every part fitted it offers the next car to save for.

A new player is sent to the garage for their first part, unless they can already afford a car. See [[Learning to play]].

It never takes the controls away: drive off and it closes.

## Goals

![[goals.jpg|700]]

Five tabs: **Today**, **Season**, **Ranks**, **Town book** and **Titles**. See [[Progress]]. Season opens the season pass on a page of its own.

Today has an easy, a medium and a hard one a day, and a gold one for the week. **Refresh** swaps the unfinished daily ones once a day.

## Maps

![[maps.jpg|700]]

A picture of each map, what it pays and what it takes to get in. The road map is one press further, or tap the small map.

## A race

The invitation takes the place of the first notice and asks one question. In a race the wallet, the menu and the delivery make way for a board with place, lap and time, and the finish has nothing on the screen but the picture and the result. See [[Speedway]].

## Settings

A round cog beside Roblox's own buttons at the top left. It is not a tile, so the left side stays as it was. See [[Settings]].

## Shop and season pass

These two are brighter than the rest on purpose, from pictures the user gave: wide banners with the car standing out of the frame, sun rays, round heavy letters, ribbons and fat green price buttons. What is sold and the rules are in [[Shop and fairness]].

- **Shop:** Featured, Bundles, Boosts, Cash, Passes and Cars along the top, each a jump down one long page. **Gift** turns every price into a present button until it is pressed again or the shop is shut
- **Season pass:** step and points, a free row and a pass row, and every prize standing out of its tile. A press on a look tries it on in the garage. Its colours follow the season
- Wraps and effects sold one by one are in the garage only

## Where to change it

- `ShopPage.luau`, `SeasonPage.luau`, `SeasonLook.luau` (colours per season), `PackArt.luau` (bundle banners)
- `Shiny.luau`: the bright cards, buttons, ribbons and stickers. `Looks.luau`: pictures of cars wearing things
- `src/client/UI/Plate.luau`: colours, cut panels, buttons, key caps and windows
- `src/client/UI/Kit.luau`: the garage's look, and the shared column (`Kit.dock`). `Plate` has the same function names, so a screen changes look by requiring the other one
- `RaceInvite.luau`, `Race.luau`: the invitation and what a racer sees
- `Results.luau`, `Goals.luau`, `Maps.luau`, `DailyRewards.luau`, `Phone.luau` (the menu), `Hud.luau`
- Map pictures: `tools/icons/photos.py`, from screenshots
