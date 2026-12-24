--!strict
-- Things that shake up the routine: town-wide events and raider chases.
return {
	FirstEventAfter = 40,
	Every = 210, -- seconds from the start of one event to the start of the next; each must be shorter than this
	Town = {
		RushHour = { weight = 3, duration = 100, title = "Rush hour!", icon = "flame", body = "Every delivery pays 50% more", payMultiplier = 1.5 },
		Surge = { weight = 3, duration = 110, title = "Surge pricing", icon = "chart", body = "%s pickups pay double", payMultiplier = 2 },
		Rain = { weight = 2, duration = 100, title = "Downpour", icon = "rain", body = "Slippery roads, 30% better pay", payMultiplier = 1.3, grip = 0.7 },
		CrateDrop = {
			weight = 5, -- the one that is not about deliveries
			duration = 100,
			title = "Supply drop!",
			icon = "gift",
			body = "Find the crates in town!",
			crates = 5,
			cash = { 150, 320 },
		},
		-- everyone's parcels fill one bar; everybody who helped is paid, in full if it was filled in time and half if not
		BigOrder = {
			weight = 2,
			duration = 180,
			title = "Big order!",
			icon = "friends",
			body = "Deliver together, fill the bar!",
			base = 2,
			perPlayer = 2,
			most = 20,
			cash = 500,
			xp = 40,
		},
	},
	FriendBonus = 1.1, -- pay while a Roblox friend is in the same server, however many there are

	Raid = {
		MinLevel = 3,
		MinDeliveries = 5,
		Chance = { Standard = 0.1, Express = 0.14, LongDistance = 0.22, VIP = 0.35, Fragile = 0, MultiDrop = 0.12, Secure = 1 },
		Cooldown = 150, -- seconds between random raids on the same player
		Warning = 5, -- seconds between the alert and the first raider moving
		Duration = 42,
		SpawnDistance = 170,
		GrabRadius = 13,
		GrabTime = 4.5, -- seconds alongside a moving car to snatch some of the load
		SlowSpeed = 12, -- below this you are a sitting duck...
		SlowFactor = 1.8, -- ...and they grab this much faster
		BackupAfter = 3, -- seconds sitting still before a second car joins in
		FirstAfter = 1, -- deliveries before a player's first, guaranteed chase: it comes on the second job
		FirstGrabFactor = 1.5, -- a player's first chase is this much slower to snatch
		CoolTime = 5, -- seconds for a full meter to drain
		Bites = { 0.35, 0.65, 0.9 }, -- share of the pay gone after each grab; the last one ends the chase
		BitePause = 2.5, -- seconds after a grab before they can start the next
		EscapeBonus = 0.25, -- share of the pay gained
	},
}
