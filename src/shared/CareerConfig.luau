--!strict
-- Long-term progress: ranks, badges, car mastery and regular customers. All of it is earned by playing.
export type Badge = { id: string, stat: string, icon: string, name: string, text: string, goals: { number } }

local Badges: { Badge } = {
	{ id = "Parcels", stat = "deliveries", icon = "📦", name = "Parcel Pro", text = "Deliveries completed", goals = { 10, 100, 500 } },
	{ id = "OnTime", stat = "onTime", icon = "⏱️", name = "Always On Time", text = "On-time deliveries", goals = { 10, 75, 400 } },
	{ id = "Streak", stat = "bestStreak", icon = "🔥", name = "On Fire", text = "Best on-time streak", goals = { 5, 15, 40 } },
	{ id = "Money", stat = "cash", icon = "💷", name = "Money Maker", text = "Earned from deliveries", goals = { 5000, 75000, 1000000 } },
	{ id = "Distance", stat = "distance", icon = "🛣️", name = "Road Warrior", text = "Metres driven on the job", goals = { 20000, 250000, 1500000 } },
	{ id = "Drift", stat = "drift", icon = "🌀", name = "Drift King", text = "Seconds drifting with a parcel", goals = { 20, 200, 1200 } },
	{ id = "Bullseye", stat = "bullseye", icon = "🎯", name = "Bullseye", text = "Perfect stops", goals = { 5, 50, 250 } },
	{ id = "Raids", stat = "raidsEscaped", icon = "😈", name = "Getaway Driver", text = "Raider chases escaped", goals = { 2, 20, 100 } },
	{ id = "Fragile", stat = "perfectFragile", icon = "🥚", name = "Safe Hands", text = "Fragile parcels without a scratch", goals = { 2, 15, 75 } },
	{ id = "Express", stat = "Express", icon = "⚡", name = "Speed Demon", text = "Express jobs", goals = { 5, 50, 250 } },
	{ id = "LongHaul", stat = "LongDistance", icon = "🚚", name = "Long Hauler", text = "Long hauls", goals = { 5, 40, 200 } },
	{ id = "VIP", stat = "VIP", icon = "👑", name = "Five-Star Driver", text = "VIP jobs", goals = { 3, 25, 120 } },
	{ id = "Crates", stat = "crates", icon = "🎁", name = "Treasure Hunter", text = "Supply crates found", goals = { 3, 25, 100 } },
	{ id = "Events", stat = "events", icon = "🏙️", name = "Town Hero", text = "Town events won", goals = { 1, 10, 50 } },
	{ id = "Regulars", stat = "regulars", icon = "❤️", name = "Local Favourite", text = "Businesses with 3 hearts", goals = { 1, 8, 25 } },
	{ id = "Quests", stat = "quests", icon = "📋", name = "Goal Getter", text = "Quests finished", goals = { 5, 40, 200 } },
	{ id = "Tuner", stat = "upgrades", icon = "🔧", name = "Tuner", text = "Upgrades fitted", goals = { 4, 20, 60 } },
	{ id = "Cars", stat = "cars", icon = "🚗", name = "Collector", text = "Cars bought at Rush Motors", goals = { 1, 2, 4 } },
}
local BadgeById: { [string]: Badge } = {}
for _, badge in Badges do
	BadgeById[badge.id] = badge
end

local Config = {
	Badges = Badges,
	BadgeById = BadgeById,
	TierNames = { "Bronze", "Silver", "Gold" },
	TierColors = { Color3.fromRGB(205, 137, 84), Color3.fromRGB(190, 202, 220), Color3.fromRGB(250, 200, 80) },
	TierCash = { 200, 1000, 5000 },
	TierXP = { 40, 150, 500 },

	Ranks = {
		{ level = 1, name = "Rookie", icon = "🔰" },
		{ level = 5, name = "Runner", icon = "👟" },
		{ level = 10, name = "Courier", icon = "📬" },
		{ level = 15, name = "Road Pro", icon = "🛞" },
		{ level = 20, name = "Express Ace", icon = "⚡" },
		{ level = 25, name = "Fleet Captain", icon = "🧭" },
		{ level = 30, name = "City Legend", icon = "🌆" },
		{ level = 40, name = "Master Courier", icon = "🏅" },
		{ level = 50, name = "Grandmaster", icon = "🏆" },
		{ level = 60, name = "Rush Royalty", icon = "👑" },
	},

	-- deliveries with one car -> stars, each worth extra pay in that car
	Mastery = { Stars = { 5, 15, 35, 70, 120 }, Pay = 0.02 },
	-- pickups from one business -> hearts, each worth a bigger tip from them
	Regulars = { Hearts = { 2, 5, 10, 18, 30 }, Pay = 0.03, Known = 3 },
	FriendPay = 0.1,
}

-- How many thresholds in `list` has `count` passed, and what is the next one?
function Config.steps(list: { number }, count: number): (number, number?)
	for i, goal in list do
		if count < goal then
			return i - 1, goal
		end
	end
	return #list, nil
end

function Config.rank(level: number): ({ level: number, name: string, icon: string }, { level: number, name: string, icon: string }?)
	local current = Config.Ranks[1]
	for _, rank in Config.Ranks do
		if level < rank.level then
			return current, rank
		end
		current = rank
	end
	return current, nil
end

return Config
