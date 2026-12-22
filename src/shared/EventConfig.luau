--!strict
-- Things that shake up the routine: town-wide events and raider chases.
return {
	FirstEventAfter = 90,
	Gap = { 150, 260 }, -- seconds between events
	Town = {
		RushHour = { weight = 3, duration = 150, title = "Rush hour!", icon = "🔥", body = "Every delivery pays 50% more", payMultiplier = 1.5 },
		Surge = { weight = 3, duration = 180, title = "Surge pricing", icon = "📈", body = "%s pickups pay double", payMultiplier = 2 },
		Rain = { weight = 3, duration = 150, title = "Downpour", icon = "🌧️", body = "Slippery roads, 30% better pay", payMultiplier = 1.3, grip = 0.7 },
		CrateDrop = {
			weight = 4,
			duration = 120,
			title = "Supply drop!",
			icon = "🎁",
			body = "Crates have landed around town. Grab one!",
			crates = 5,
			cash = { 150, 320 },
		},
	},

	Raid = {
		MinLevel = 3,
		MinDeliveries = 5,
		Chance = { Standard = 0.1, Express = 0.14, LongDistance = 0.22, VIP = 0.35, Fragile = 0, MultiDrop = 0.12, Medical = 0, Secure = 1 },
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
