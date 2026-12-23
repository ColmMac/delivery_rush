---
tags: [world]
---

# Day and night

A full day takes 20 minutes, about two thirds of it light. Everybody in a server sees the same sky.

![[night.jpg|700]]
![[fuel-night.jpg|700]]

After dark the street lamps nearest you light up, windows glow, and your car has headlights. String lights hang over Main Street in winter. Night is blue, not black: you can always see the road.

> [!example] Look at night in Studio
> While playing, in the command bar on the **Client** side:
> ```lua
> workspace:SetAttribute("ClockOffset", 990 - workspace:GetServerTimeNow() % 1200)
> ```
> Use 300 instead of 990 for midday.

Code: `src/shared/DayCycle.luau`, `src/client/World/DayNight.luau`.
