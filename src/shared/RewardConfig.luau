--!strict
-- Free rewards: daily calendar, playtime milestones, quests and level-ups.
export type Reward = { name: string?, icon: string?, big: boolean?, cash: number?, boost: number?, car: string?, orCash: number? }
-- boost = minutes of 2x delivery cash; car = a vehicle id, with orCash paid as well to anyone who already owns it
export type Quest = { id: string, stat: string, text: string, goal: number, cash: number, xp: number, minLevel: number, icon: string, tier: number }
-- tier: 1 easy, 2 medium, 3 hard, 4 weekly

return {
	-- However long someone stays away, they carry on from the next day of the calendar.
	Daily = {
		{ name = "Pocket money", icon = "coin", cash = 250 },
		{ name = "Gold stash", icon = "gold", big = true, cash = 1000, boost = 10 },
		{ name = "Cash bundle", icon = "cash", cash = 500 },
		{ name = "Double cash", icon = "rocket", boost = 15 },
		{ name = "Fat parcel", icon = "gift", cash = 750 },
		{ name = "Full safe", icon = "safe", cash = 1000 },
		{ name = "Double cash", icon = "rocket", boost = 25 },
		{ name = "Ladybird 63", icon = "car", big = true, car = "Ladybird", cash = 3000, orCash = 4000 },
	} :: { Reward },

	-- minutes played today -> reward; ends after an hour on purpose
	Playtime = {
		{ minutes = 3, cash = 100 },
		{ minutes = 8, cash = 200 },
		{ minutes = 15, boost = 5 },
		{ minutes = 25, cash = 450 },
		{ minutes = 40, cash = 700 },
		{ minutes = 60, cash = 1200, boost = 10 },
	},
	LevelScale = 0.08, -- free cash grows with level and with the best car bought, so it stays worth collecting
	LevelUpCash = 80, -- x new level

	-- Finish the three daily quests to stamp the shift card. Any five days fill a week. Rewards are 2x cash minutes.
	Shift = { { stamps = 1, boost = 5 }, { stamps = 3, boost = 10 }, { stamps = 5, boost = 15 } },

	DailyQuestCount = 3,
	DailyQuests = {
		{ id = "d_del", stat = "deliveries", text = "Complete 6 deliveries", goal = 6, cash = 400, xp = 60, minLevel = 1, icon = "box", tier = 1 },
		{ id = "d_time", stat = "onTime", text = "Deliver 5 parcels on time", goal = 5, cash = 450, xp = 70, minLevel = 1, icon = "express", tier = 3 },
		{ id = "d_cash", stat = "cash", text = "Earn £1,500 from deliveries", goal = 1500, cash = 400, xp = 60, minLevel = 1, icon = "cash", tier = 2 },
		{ id = "d_dist", stat = "distance", text = "Drive 8 km on the job", goal = 8000, cash = 350, xp = 50, minLevel = 1, icon = "gauge", tier = 1 },
		{ id = "d_exp", stat = "Express", text = "Complete 3 Express jobs", goal = 3, cash = 550, xp = 80, minLevel = 2, icon = "express", tier = 2 },
		{ id = "d_long", stat = "LongDistance", text = "Finish 2 long hauls", goal = 2, cash = 600, xp = 80, minLevel = 3, icon = "truck", tier = 3 },
		{ id = "d_raid", stat = "raidsEscaped", text = "Escape 2 raider chases", goal = 2, cash = 800, xp = 100, minLevel = 4, icon = "raider", tier = 3 },
		{
			id = "d_frag",
			stat = "perfectFragile",
			text = "Deliver a fragile parcel with no damage",
			goal = 1,
			cash = 600,
			xp = 80,
			minLevel = 3,
			icon = "fragile",
			tier = 3,
		},
		{ id = "d_crate", stat = "crates", text = "Collect 2 supply crates", goal = 2, cash = 500, xp = 60, minLevel = 2, icon = "gift", tier = 2 },
	} :: { Quest },
	WeeklyQuests = {
		{ id = "w_del", stat = "deliveries", text = "Complete 75 deliveries", goal = 75, cash = 6000, xp = 800, minLevel = 1, icon = "multi", tier = 4 },
		{ id = "w_cash", stat = "cash", text = "Earn £25,000 from deliveries", goal = 25000, cash = 6500, xp = 800, minLevel = 1, icon = "gold", tier = 4 },
		{ id = "w_time", stat = "onTime", text = "60 on-time deliveries", goal = 60, cash = 7000, xp = 900, minLevel = 1, icon = "trophy", tier = 4 },
	} :: { Quest },
}
