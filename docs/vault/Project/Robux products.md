---
tags: [project]
---

# Robux products

All of these except `AdBoost` were created on 29 December 2026, with regional pricing off, and their numbers are in the game. The list stays here as the record of names and prices. To add one, create it on the Creator Hub and paste its number into `src/shared/MonetizationConfig.luau`, in place of `id = 0` on the line with that key. An item without a number stays hidden.

## Gamepasses (22)

| Name | Robux | Key |
|---|---|---|
| Courier+ VIP | 399 | `CourierPlus` |
| Priority Dispatch | 149 | `PriorityDispatch` |
| Overdrive | 199 | `Overdrive` |
| Armoured Cargo | 149 | `ArmouredCargo` |
| Depot Manager | 199 | `DepotManager` |
| Volt EV | 449 | `VoltEV` |
| Big Stomper | 599 | `BigRig` |
| Custom number plate | 149 | `NumberPlate` |
| Horn Pack | 99 | `HornPack` |
| Hex pulse wrap | 199 | `HexPulseWrap` |
| Nebula wrap | 199 | `NebulaWrap` |
| Rainbow glow | 99 | `RainbowGlow` |
| Rainbow smoke | 99 | `RainbowSmoke` |
| Rainbow flames | 99 | `RainbowFlames` |
| Rainbow tyre marks (Roblox censored "Rainbow skid marks") | 99 | `RainbowMarks` |
| Thunder glow | 99 | `ThunderGlow` |
| Thunder smoke | 99 | `ThunderSmoke` |
| Thunder flames | 99 | `ThunderFlames` |
| Thunder skid marks | 99 | `ThunderMarks` |
| Starter Pack | 99 | `StarterPack` |
| Rainbow Pack | 299 | `RainbowPack` |
| Thunder Pack | 299 | `ThunderPack` |

## Developer products (20)

| Name | Robux | Key |
|---|---|---|
| Season Pass | 399 | `SeasonPass` |
| Glovebox Cash | 49 | `CashSmall` |
| Briefcase | 149 | `CashMedium` |
| Safe | 399 | `CashLarge` |
| Vault | 799 | `CashMega` |
| Bank Van | 1299 | `CashVan` |
| Town Bank | 2999 | `CashBank` |
| 2x Cash | 59 | `Boost30` |
| Streak Saver | 25 | `StreakSaver` |
| Treat the Town | 149 | `TownTreat` |
| Start a Rush Hour | 79 | `StartRush` |
| Start a Supply Drop | 79 | `StartCrates` |
| Start a UFO Invasion | 79 | `StartInvasion` |
| Ad reward | 15 | `AdBoost` |
| Track: Cash Roll | 39 | `Track2` |
| Track: 2x Cash | 59 | `Track3` |
| Track: Long 2x Cash | 99 | `Track5` |
| Track: Full Safe | 199 | `Track6` |
| Track: Gold Stack | 399 | `Track7` |
| Track: Volt EV and Cash | 799 | `Track8` |

`AdBoost` is only needed for reward ads. The cash track appears once all six of its products have a number. Leave those out of the Store tab, so nobody buys a step out of turn. Steps 1 and 4 are free and need no product.

## Gift products (22)

Also developer products, one for each thing that can be given away. Their numbers go in the `Gifts` list. For these, **turn regional pricing off** and leave them out of the Store tab. Otherwise somebody in a cheaper country could sell cheap gifts to others.

| Name | Robux | Key in `Gifts` |
|---|---|---|
| Gift: Season Pass | 399 | `SeasonPass` |
| Gift: Starter Pack | 99 | `StarterPack` |
| Gift: Courier+ VIP | 399 | `CourierPlus` |
| Gift: Priority Dispatch | 149 | `PriorityDispatch` |
| Gift: Overdrive | 199 | `Overdrive` |
| Gift: Armoured Cargo | 149 | `ArmouredCargo` |
| Gift: Depot Manager | 199 | `DepotManager` |
| Gift: Volt EV | 449 | `VoltEV` |
| Gift: Big Stomper | 599 | `BigRig` |
| Gift: Custom number plate | 149 | `NumberPlate` |
| Gift: Horn Pack | 99 | `HornPack` |
| Gift: Hex pulse wrap | 199 | `HexPulseWrap` |
| Gift: Nebula wrap | 199 | `NebulaWrap` |
| Gift: Rainbow Pack | 299 | `RainbowPack` |
| Gift: Thunder Pack | 299 | `ThunderPack` |
| Gift: Glovebox Cash | 49 | `CashSmall` |
| Gift: Briefcase | 149 | `CashMedium` |
| Gift: Safe | 399 | `CashLarge` |
| Gift: Vault | 799 | `CashMega` |
| Gift: Bank Van | 1299 | `CashVan` |
| Gift: Town Bank | 2999 | `CashBank` |
| Gift: 2x Cash | 59 | `Boost30` |

You can start with only a few: a gift button appears only for the gifts that have a number.

## Later

- **Courier Club**: a subscription, 249 Robux a month. Its id looks like `EXP-…` and goes in `Club.subscription`
- **Reward ads**: turn them on under Monetization on the Creator Hub, then fill in `AdBoost` and set `Ads.on = true`
- **Private servers**: turn them on in the game's settings, then set `PrivateServers = true`
- **Free trials**: Courier+ VIP and Overdrive suit them. The game already handles trials
