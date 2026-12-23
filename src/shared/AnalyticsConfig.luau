--!strict
--[[
	Everything the Creator Hub dashboards will show. Roblox allows 10 funnels per game; this uses 9.
	Keep the order of steps: logging a later step also counts every earlier one as done.
	Renaming or reordering steps after launch splits your history, so add new ones at the end.
]]
return {
	-- once per player, ever (Analytics > Funnels > Onboarding)
	Onboarding = {
		"Joined",
		"Game loaded",
		"Got in the car",
		"Started driving",
		"Opened the phone",
		"Accepted a job",
		"Collected a parcel",
		"First delivery",
		"First upgrade",
		"Tutorial finished",
		"Second delivery",
	},
	-- a fresh run each time the first step happens
	Funnels = {
		Delivery = { "Accepted", "Collected", "Delivered", "On time" },
		Dealership = { "Opened", "Looked at a car", "Bought a car" },
		Upgrades = { "Opened garage", "Opened tuning", "Bought upgrade" },
		RobuxShop = { "Saw an item", "Pressed buy", "Purchased" },
		TownEvent = { "Event started", "Took part", "Won" },
		Rewards = { "Opened rewards", "Claimed something" },
	},
	-- lifetime ladders: how far does each player ever get?
	Career = { 1, 3, 5, 10, 25, 50, 100, 250, 500, 1000 }, -- deliveries
	CarLadder = 4, -- cars bought with cash
	-- interface actions a client may report; anything else is ignored
	Reports = {
		Ready = { "Touch", "Desktop", "Gamepad" },
		Phone = { "Jobs", "Garage", "Depot", "Career", "Rewards", "Shop" },
		Tune = true,
		Map = true,
		Dealer = true, -- true = any vehicle id or nothing
		Prompt = true,
	} :: { [string]: { string } | boolean },
}
