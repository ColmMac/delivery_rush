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
			apart = 0.7, -- studs between any two, as a share of how far out they can land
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
		-- saucers over the town, one hunting each player who is not already busy with something (UfoService)
		Invasion = {
			weight = 1, -- about once an hour
			duration = 75,
			title = "UFO invasion!",
			icon = "ufo",
			body = "Keep out of the blue rings!",
			settle = 9, -- seconds before the first beam, for the saucer to arrive and the notice to be read
			gap = { 6, 8.5 }, -- seconds from one beam to the next
			warning = 1.7, -- seconds the ring shows before the beam comes down
			lead = 1, -- how far along the way it aims, as a share of the warning: driving on as before means being caught
			radius = 15,
			height = 15, -- studs a caught car is lifted
			lift = 2.4, -- seconds it is held, which are given back on the delivery clock
			cash = 45, -- for every beam dodged, paid at the end
			xp = 6,
			minDeliveries = 3,
		},
	},
	FriendBonus = 1.1, -- pay while a Roblox friend is in the same server, however many there are

	-- Things that happen to one player during a delivery. One comes round every few deliveries, whatever kind of
	-- delivery that is. It is mostly raiders; the others are there for a change now and then.
	Personal = {
		Every = { 5, 7 }, -- deliveries from one to the next
		Weights = { raid = 70, breakdown = 15, rush = 15 },
	},

	-- The parcel has just been loaded when the customer calls: it has to be there within the minute.
	NextMinute = {
		Time = 60,
		Drive = 45, -- seconds the trip should take this player's car, see RoutePlan
		Pay = 2, -- multiplier when it is on time
	},

	-- Somebody stranded beside the road on the way to the customer
	Breakdown = {
		MinRoute = 550, -- studs; shorter trips have no room for one
		Notice = 330, -- studs away when the player is told
		Near = 75, -- studs within which help can be offered
		Reach = 130, -- the same, as checked by the server: the car needs room to stop
		Cash = 170,
		QuickCash = 60, -- extra for a quick repair
		Quick = 16, -- seconds
		Least = 3, -- no repair can be done faster than this
		XP = 30,
		MostPaused = 60, -- the delivery clock waits this long at most while the player helps
	},

	Raid = {
		Always = { Secure = true }, -- deliveries that are chased every time
		Cooldown = 150, -- seconds before a first chase that was lost is tried again
		Warning = 5, -- seconds between the alert and the first raider moving
		Duration = 95,
		Drive = 100, -- seconds of driving there should be to the last door; the drop-off moves further away if there is not
		FirstDuration = 60, -- the same two for a player's first chase
		FirstDrive = 65,
		TimeSlack = 1.55, -- a chased delivery gets this many times the driving time...
		TimeExtra = 25, -- ...and this many seconds on top
		SpawnDistance = 150,
		SlowSpeed = 12, -- below this you are a sitting duck
		BackupAfter = 3, -- seconds sitting still before another car joins in
		ReinforceAfter = 30, -- seconds into a normal chase when one more turns up, ahead of you
		Most = 3, -- raiders on one player
		FirstAfter = 1, -- deliveries before a player's first, guaranteed chase: it comes on the second job
		EscapeBonus = 0.5, -- share of the pay gained

		-- The car starts every chase with full health. Out of health, the parcel is gone.
		Damage = 0.025, -- health lost for each shot that hits
		FirstDamage = 0.6, -- a player's first chase does this much of it
		ArmouredDamage = 0.5, -- and so does the Armoured Cargo pass
		Range = 60, -- studs they shoot from
		ShotEvery = { 1.1, 1.8 }, -- seconds between the shots of one raider
		HitNear = 0.5, -- how often a shot hits from alongside...
		HitFar = 0.15, -- ...and from the end of the range
		HitStill = 0.95, -- and a car that is not moving
		Clip = 5, -- shots before a raider has to reload
		Reload = 8, -- seconds that takes, dropping back meanwhile: the moment to get away. Half that if the car just sits there
		MendAfter = 5, -- seconds without a hit before the car starts to recover
		Mend = 0.02, -- health a second
	},
}
