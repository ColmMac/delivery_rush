--!strict
-- Free rewards: daily calendar, playtime milestones, quests and level-ups.
export type Reward = { name: string?, icon: string?, big: boolean?, cash: number?, boost: number?, car: string?, orCash: number? }
-- boost = minutes of 2x delivery cash; car = a vehicle id, with orCash paid as well to anyone who already owns it
export type Quest = { id: string, stat: string, text: string, goal: number, cash: number, xp: number, minLevel: number, icon: string, tier: number }
-- tier: 1 easy, 2 medium, 3 hard, 4 weekly

return {
	-- However long someone stays away, they carry on from the next day of the calendar.
	Daily = {
		{ name = "Pocket money", icon = "coin", cash = 600 },
		{ name = "Gold stash", icon = "gold", big = true, cash = 1600, boost = 10 },
		{ name = "Cash bundle", icon = "cash", cash = 1000 },
		{ name = "Double cash", icon = "rocket", cash = 500, boost = 10 },
		{ name = "Fat parcel", icon = "gift", cash = 1300 },
		{ name = "Full safe", icon = "safe", cash = 1800 },
		{ name = "Double cash", icon = "rocket", cash = 900, boost = 15 },
		{ name = "Ladybird 63", icon = "car", big = true, car = "Ladybird", cash = 3500, orCash = 3500 },
	} :: { Reward },

	-- minutes played today -> reward; ends after an hour on purpose
	Playtime = {
		{ minutes = 3, cash = 100 },
		{ minutes = 8, cash = 200 },
		{ minutes = 15, cash = 300 },
		{ minutes = 25, cash = 400 },
		{ minutes = 40, cash = 600 },
		{ minutes = 60, cash = 800, boost = 5 },
	},

	-- Free cash grows with level and with the best car bought, just as delivery pay does, so it stays worth collecting
	-- and stays the same small share of what a player earns.
	scale = function(cash: number, level: number, bestPay: number): number
		return cash * (1 + 0.08 * (level - 1)) * bestPay
	end,
	levelUp = function(level: number, bestPay: number): number
		return math.floor(60 * level * bestPay / 5 + 0.5) * 5
	end,

	-- Finish the three daily quests to stamp the shift card. Any five days fill a week. Rewards are 2x cash minutes.
	Shift = { { stamps = 1, boost = 3 }, { stamps = 3, boost = 5 }, { stamps = 5, boost = 10 } },

	-- What tests/economy holds the game to, for someone who plays 40 minutes a day
	Pace = {
		FirstCar = { 4, 11 }, -- minutes
		FirstHour = { 3, 5 }, -- cars bought
		LongestWait = 4.5, -- hours, for the dearest car: about a week of evenings
		All = { 35, 60 }, -- hours for every car, Manhaven and the depot
		Gifts = 0.25, -- share of all money that comes from anything but driving, at most (0.4 for casual players)
		Boosted = 0.14, -- share that comes from 2x cash, at most
	},

	DailyQuestCount = 3,
	-- Easy, medium and hard pay the same whichever one is drawn: about a third on top of the driving it takes
	DailyQuests = {
		{ id = "d_del", stat = "deliveries", text = "Complete 6 deliveries", goal = 6, cash = 300, xp = 50, minLevel = 1, icon = "box", tier = 1 },
		{ id = "d_dist", stat = "distance", text = "Drive 6 km on the job", goal = 6000, cash = 300, xp = 50, minLevel = 1, icon = "gauge", tier = 1 },
		{ id = "d_multi", stat = "MultiDrop", text = "Finish 2 multi-drops", goal = 2, cash = 300, xp = 50, minLevel = 3, icon = "multi", tier = 1 },
		{ id = "d_cash", stat = "cash", text = "Earn £1,500 from deliveries", goal = 1500, cash = 450, xp = 70, minLevel = 1, icon = "cash", tier = 2 },
		{ id = "d_exp", stat = "Express", text = "Complete 3 Express jobs", goal = 3, cash = 450, xp = 70, minLevel = 2, icon = "express", tier = 2 },
		{ id = "d_crate", stat = "crates", text = "Collect 2 supply crates", goal = 2, cash = 450, xp = 70, minLevel = 2, icon = "gift", tier = 2 },
		{ id = "d_vip", stat = "VIP", text = "Look after 2 VIPs", goal = 2, cash = 450, xp = 70, minLevel = 8, icon = "crown", tier = 2 },
		{ id = "d_time", stat = "onTime", text = "Deliver 10 parcels on time", goal = 10, cash = 700, xp = 100, minLevel = 1, icon = "express", tier = 3 },
		{ id = "d_long", stat = "LongDistance", text = "Finish 3 long hauls", goal = 3, cash = 700, xp = 100, minLevel = 3, icon = "truck", tier = 3 },
		{ id = "d_raid", stat = "raidsEscaped", text = "Escape 2 raider chases", goal = 2, cash = 700, xp = 100, minLevel = 4, icon = "raider", tier = 3 },
		{
			id = "d_frag",
			stat = "perfectFragile",
			text = "Deliver 2 fragile parcels with no damage",
			goal = 2,
			cash = 700,
			xp = 100,
			minLevel = 3,
			icon = "fragile",
			tier = 3,
		},
	} :: { Quest },
	WeeklyQuests = {
		{ id = "w_del", stat = "deliveries", text = "Complete 75 deliveries", goal = 75, cash = 4500, xp = 600, minLevel = 1, icon = "multi", tier = 4 },
		{ id = "w_cash", stat = "cash", text = "Earn £25,000 from deliveries", goal = 25000, cash = 4500, xp = 600, minLevel = 1, icon = "gold", tier = 4 },
		{ id = "w_time", stat = "onTime", text = "60 on-time deliveries", goal = 60, cash = 4500, xp = 600, minLevel = 1, icon = "trophy", tier = 4 },
	} :: { Quest },
}
