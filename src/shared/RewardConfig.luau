--!strict
-- Free rewards: daily calendar, playtime milestones, quests and level-ups.
export type Reward = { cash: number?, boost: number? } -- boost = minutes of 2x delivery cash
export type Quest = { id: string, stat: string, text: string, goal: number, cash: number, xp: number, minLevel: number }

return {
	-- Miss a day or two and you keep your place; a longer break starts the week again.
	Daily = {
		{ cash = 250 },
		{ cash = 400 },
		{ boost = 10 },
		{ cash = 750 },
		{ cash = 1000 },
		{ boost = 20 },
		{ cash = 3000 },
	} :: { Reward },
	DailyGraceDays = 2,

	-- minutes played today -> reward; ends after an hour on purpose
	Playtime = {
		{ minutes = 3, cash = 100 },
		{ minutes = 8, cash = 200 },
		{ minutes = 15, boost = 5 },
		{ minutes = 25, cash = 450 },
		{ minutes = 40, cash = 700 },
		{ minutes = 60, cash = 1200, boost = 10 },
	} :: { { minutes: number, cash: number?, boost: number? } },
	-- Cash for keeping an on-time streak alive; after the last entry it repeats every `StreakEvery`
	StreakRewards = { [5] = 150, [10] = 400, [15] = 700, [20] = 1000 },
	StreakEvery = 10,
	StreakRepeat = 1200,

	-- Rush Shift: on-time drops inside Duration seconds
	Shift = {
		Duration = 480,
		Cooldown = 420,
		MinLevel = 2,
		Medals = {
			{ name = "Bronze medal", icon = "🥉", drops = 4, cash = 250, xp = 60 },
			{ name = "Silver medal", icon = "🥈", drops = 6, cash = 650, xp = 120 },
			{ name = "Gold medal", icon = "🥇", drops = 9, cash = 1500, xp = 220 },
		},
	},

	LevelScale = 0.08, -- free cash grows with level so it stays worth collecting
	LevelUpCash = 120, -- x new level

	DailyQuestCount = 3,
	DailyQuests = {
		{ id = "d_del", stat = "deliveries", text = "Complete 6 deliveries", goal = 6, cash = 400, xp = 60, minLevel = 1 },
		{ id = "d_time", stat = "onTime", text = "Deliver 5 parcels on time", goal = 5, cash = 450, xp = 70, minLevel = 1 },
		{ id = "d_cash", stat = "cash", text = "Earn £1,500 from deliveries", goal = 1500, cash = 400, xp = 60, minLevel = 1 },
		{ id = "d_dist", stat = "distance", text = "Drive 8 km on the job", goal = 8000, cash = 350, xp = 50, minLevel = 1 },
		{ id = "d_exp", stat = "Express", text = "Complete 3 Express jobs", goal = 3, cash = 550, xp = 80, minLevel = 2 },
		{ id = "d_long", stat = "LongDistance", text = "Finish 2 long hauls", goal = 2, cash = 600, xp = 80, minLevel = 3 },
		{ id = "d_raid", stat = "raidsEscaped", text = "Escape 2 raider chases", goal = 2, cash = 800, xp = 100, minLevel = 4 },
		{ id = "d_frag", stat = "perfectFragile", text = "Deliver a fragile parcel with no damage", goal = 1, cash = 600, xp = 80, minLevel = 3 },
		{ id = "d_crate", stat = "crates", text = "Collect 2 supply crates", goal = 2, cash = 500, xp = 60, minLevel = 2 },
	} :: { Quest },
	WeeklyQuests = {
		{ id = "w_del", stat = "deliveries", text = "Complete 40 deliveries", goal = 40, cash = 4000, xp = 500, minLevel = 1 },
		{ id = "w_cash", stat = "cash", text = "Earn £15,000 from deliveries", goal = 15000, cash = 4500, xp = 500, minLevel = 1 },
		{ id = "w_time", stat = "onTime", text = "35 on-time deliveries", goal = 35, cash = 5000, xp = 600, minLevel = 1 },
	} :: { Quest },
}
