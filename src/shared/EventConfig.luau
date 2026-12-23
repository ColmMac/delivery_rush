--!strict
-- Things that shake up the routine: town-wide events and raider chases.
return {
	FirstEventAfter = 90,
	Gap = { 120, 200 }, -- seconds between events; the next one is announced so there is always something coming
	Announce = 60, -- show the countdown on the HUD this long before
	LevelBonus = 0.1, -- prizes grow this much per level, up to MaxPrizeLevel
	MaxPrizeLevel = 30,
	-- Every event has a goal for each player and a prize for reaching it. Missing it costs nothing.
	Town = {
		RushHour = { duration = 180, title = "Rush hour", icon = "🔥", body = "Every delivery pays 50% more", payMultiplier = 1.5, goal = 2, unit = "deliveries", prize = 150 },
		Surge = { duration = 210, title = "Surge pricing", icon = "📈", body = "%s pickups pay double", payMultiplier = 2, goal = 2, unit = "deliveries", prize = 150 },
		Rain = { duration = 180, title = "Downpour", icon = "🌧️", body = "Slippery roads, 30% better pay", payMultiplier = 1.3, grip = 0.7, goal = 2, unit = "deliveries", prize = 200 },
		NightShift = { duration = 240, title = "Night shift", icon = "🌙", body = "Lights on! 40% better pay", payMultiplier = 1.4, goal = 2, unit = "deliveries", prize = 200 },
		CrateDrop = { duration = 150, title = "Supply drop", icon = "🎁", body = "Crates have landed around town", crates = 5, perPlayer = 1, cash = { 100, 220 }, goal = 2, unit = "crates", prize = 150 },
		Dash = { duration = 210, title = "Checkpoint dash", icon = "🚩", body = "Drive through every flag, in any order", points = 8, cash = { 40, 40 }, goal = 8, unit = "flags", prize = 300 },
		DriftFever = { duration = 120, title = "Drift fever", icon = "🌀", body = "Slide round corners with the handbrake", goal = 10, unit = "seconds", prize = 300 },
		TownGoal = { duration = 300, title = "Town challenge", icon = "🏙️", body = "Everyone delivers together", together = true, perPlayer = 2, atLeast = 3, goal = 3, unit = "deliveries", prize = 400 },
	},

	Raid = {
		MinLevel = 3,
		MinDeliveries = 5,
		Chance = { Standard = 0.1, Express = 0.14, LongDistance = 0.22, VIP = 0.35, Fragile = 0, MultiDrop = 0.12, Secure = 1 },
		Cooldown = 150, -- seconds between random raids on the same player
		Warning = 5, -- seconds between the alert and the first raider moving
		Duration = 42,
		SpawnDistance = 170,
		GrabRadius = 13,
		GrabTime = 4.5, -- seconds alongside you to snatch the parcel
		CoolTime = 5, -- seconds for a full meter to drain
		StealPenalty = 0.4, -- share of the pay lost
		EscapeBonus = 0.25, -- share of the pay gained
	},
}
