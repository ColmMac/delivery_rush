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
			title = "Deliver together!",
			icon = "friends",
			body = "Every parcel anyone delivers fills the bar",
			base = 2,
			perPlayer = 2,
			most = 20,
			cash = 500,
			xp = 40,
		},
		-- saucers over the roads, each with a beam that lifts whoever drives through it (UfoService)
		Invasion = {
			weight = 1, -- about once an hour
			duration = 90,
			title = "UFO invasion!",
			icon = "ufo",
			body = "Steer round the blue beams!",
			saucers = 14, -- on each map
			apart = 0.3, -- between any two, as a share of how far out they can be
			clear = 200, -- studs from anybody, and from where players appear, when they arrive
			patrol = 45, -- studs each way along the lane
			settle = 7, -- seconds to come down before the beams go on
			radius = 9, -- of a beam: it fills one lane and leaves the other
			minSpeed = 8, -- a car slower than this is left alone
			near = 32, -- passing this close without being caught is a dodge
			height = 15, -- studs a caught car is lifted
			lift = 2.4, -- seconds it is held, which are given back on the delivery clock
			rest = 6, -- seconds after that in which no beam can catch it again
			cash = 60, -- for every beam dodged, paid at the end
			xp = 6,
		},
		-- three laps of the speedway for everybody who joins, from either map. Racers of our own fill the grid (RaceService)
		Race = {
			weight = 4,
			duration = 60, -- seconds to join in; then it starts, with however many there are
			title = "Speedway race!",
			icon = "flag",
			body = "3 laps, 8 cars. Your own car, your own pace",
			laps = 3,
			cars = 8, -- on the grid, or more when more players join
			most = 12, -- players; there are this many boxes on the tarmac
			countdown = 5, -- seconds of lights once everybody is in place
			-- For first place, scaled with level and best car like other rewards, but never more than `cap`
			cash = 1000,
			cap = 5000,
			shares = { 1, 0.6, 0.35 }, -- of that, for first, second and third
			xp = { 120, 80, 60, 30 }, -- the last one goes to everybody else who finishes
			longest = 300, -- seconds; whoever is still driving then is placed where they are
			after = 75, -- the same, from the moment the first car is home
			show = 5, -- seconds from a player's finish until they are taken back
			solid = false, -- whether the cars in a race bump into each other. Walls always count, and so does nitro (TakedownConfig)
			-- A player who has the race to themselves is given somebody to look over their shoulder for: ours drive a
			-- little faster than they normally can. Never while another player is far behind, who would pay for it.
			catchUp = {
				from = 260, -- studs the leading player is ahead of the best of ours before anything happens...
				full = 1000, -- ...and where they try their hardest
				most = 0.09, -- how much faster they are then
				behind = 650, -- studs between the first and the last player still racing that switch it off
				ease = 0.2, -- how much of it can come or go in a second, so that nobody sees it
			},
		},
	},
	FriendBonus = 1.1, -- pay while a Roblox friend is in the same server, however many there are

	-- Things that happen to one player during a delivery. One comes round every few deliveries, whatever kind of
	-- delivery that is. It is mostly raiders; the others are there for a change now and then.
	Personal = {
		Every = { 4, 6 }, -- deliveries from one to the next
		Weights = { raid = 50, breakdown = 35, rush = 15 },
	},

	-- The parcel has just been loaded when the customer calls: it has to be there within the minute.
	NextMinute = {
		Time = 60,
		Drive = 45, -- seconds the trip should take this player's car, see RoutePlan
		Pay = 2, -- multiplier when it is on time
	},

	-- Somebody stranded beside the road on the way to the customer
	Breakdown = {
		Always = { LongDistance = true }, -- deliveries that meet one every time
		MinRoute = 550, -- studs; shorter trips have no room for one
		Along = { 0.35, 0.7 }, -- how far along the trip they are, as a share of it: never at the start, never at the door
		Widest = { 0.22, 0.8 }, -- the same where there is no room in between, for a delivery that must have one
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
		-- Where they come from: a road out of sight, round a corner or behind the player. Then they drive up.
		SpawnDistance = { 120, 250 }, -- studs away, at least and at most
		SpawnView = 65, -- degrees either side of straight ahead in which one only appears if something hides the spot
		SlowSpeed = 12, -- below this you are a sitting duck
		BackupAfter = 3, -- seconds sitting still before another car joins in
		ReinforceAfter = 30, -- seconds into a normal chase when one more turns up
		Most = 3, -- raiders on one player
		FirstAfter = 1, -- deliveries before a player's first, guaranteed chase: it comes on the second job
		EscapeBonus = 0.5, -- share of the pay gained

		-- How fast they are, as a share of the player's top speed: from far away, on the way in and up close
		FarPace = 1.18,
		NearPace = 1.04,
		ClosePace = 0.97, -- below 1, so a clear road and a foot on the floor shakes them off
		Gain = 1.25, -- on the way in they go this much faster than the player does...
		Slowest = 42, -- ...and at least this fast, studs a second

		-- Off the road: they follow wherever the player goes, and cut across country to get there
		Cut = 260, -- studs from a player who has left the road within which they stop following it themselves
		Margin = 16, -- studs further from the road than the player that they may stray
		RoughPace = 0.88, -- of their speed on grass

		-- How hard they push the player's car
		Shove = {
			Weight = 0.7, -- against our own car
			Power = 60, -- studs a second squared they can speed up or brake with
			Knock = 11, -- the fastest one runs into a moving car...
			Nudge = 2, -- ...and into one that has all but stopped
			Give = 16, -- the fastest an engine can push one back; nitro has no such limit
		},

		-- The other way to lose: with a raider right beside the car they grab the parcel, and once the bar is full it is gone
		GrabTime = 5, -- seconds in one go that takes
		FirstGrabTime = 8, -- the same in a player's first chase
		ArmouredGrab = 1.6, -- the Armoured Cargo pass makes both this many times as long
		GrabReach = 3, -- studs between the two cars, bumper or door
		HoldFast = 3.2, -- seconds they stay on a car at full speed before they all drop back...
		HoldSlow = 5.5, -- ...and on one at a fifth of it, which is long enough
		Regroup = 6, -- seconds they stay back then
		LetGo = 1.5, -- seconds clear of them for a full bar to empty

		-- The car starts every chase with full health and never recovers during it. Out of health, the parcel and the
		-- streak are gone.
		Damage = 0.15, -- health lost for each shot that hits
		FirstDamage = 0.05, -- the same in a player's first chase
		ArmouredDamage = 0.5, -- the Armoured Cargo pass takes this share of it
		Range = 60, -- studs they shoot from
		ShotEvery = { 1.6, 2.6 }, -- seconds between the shots of one raider
		HitNear = 0.13, -- how often a shot hits from alongside...
		HitFar = 0.02, -- ...and from the end of the range
		HitStill = 0.6, -- and a car that is not moving
		HitPause = 2.5, -- seconds after a hit in which every shot misses, so that one bad moment is not the end
		Clip = 5, -- shots before a raider has to reload
		Reload = 8, -- seconds that takes, dropping back meanwhile: the moment to get away. Half that if the car just sits there
	},
}
