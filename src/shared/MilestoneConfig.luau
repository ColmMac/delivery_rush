--!strict
-- Lifetime goals. Each tier pays once; some also unlock a paint or underglow (see CosmeticConfig).
export type Tier = { goal: number, cash: number }
export type Milestone = { id: string, name: string, icon: string, stat: string, text: string, tiers: { Tier } }

local List: { Milestone } = {
	{
		id = "deliveries",
		name = "Career courier",
		icon = "📦",
		stat = "deliveries",
		text = "Complete %s deliveries",
		tiers = {
			{ goal = 10, cash = 300 },
			{ goal = 40, cash = 1200 },
			{ goal = 120, cash = 4000 },
			{ goal = 300, cash = 10000 },
			{ goal = 750, cash = 25000 },
		},
	},
	{
		id = "streak",
		name = "On a roll",
		icon = "🔥",
		stat = "bestStreak",
		text = "Reach a streak of %s",
		tiers = { { goal = 5, cash = 300 }, { goal = 12, cash = 1500 }, { goal = 25, cash = 5000 }, { goal = 50, cash = 15000 } },
	},
	{
		id = "distance",
		name = "Road warrior",
		icon = "🛣️",
		stat = "distance",
		text = "Drive %s m on the job",
		tiers = { { goal = 20000, cash = 500 }, { goal = 100000, cash = 2500 }, { goal = 400000, cash = 9000 } },
	},
	{
		id = "raids",
		name = "Untouchable",
		icon = "🚨",
		stat = "raidsEscaped",
		text = "Shake off %s raids",
		tiers = { { goal = 3, cash = 600 }, { goal = 15, cash = 3000 }, { goal = 50, cash = 10000 } },
	},
	{
		id = "fragile",
		name = "Steady hands",
		icon = "🏺",
		stat = "perfectFragile",
		text = "Undamaged fragile drops: %s",
		tiers = { { goal = 3, cash = 600 }, { goal = 15, cash = 3000 }, { goal = 40, cash = 9000 } },
	},
	{
		id = "medals",
		name = "Shift champion",
		icon = "🥇",
		stat = "medals",
		text = "Rush Shift medals won: %s",
		tiers = { { goal = 1, cash = 400 }, { goal = 8, cash = 2500 }, { goal = 25, cash = 9000 } },
	},
	{
		id = "golden",
		name = "Golden touch",
		icon = "🌟",
		stat = "Golden",
		text = "Golden orders delivered: %s",
		tiers = { { goal = 1, cash = 300 }, { goal = 8, cash = 2500 }, { goal = 25, cash = 8000 } },
	},
	{
		id = "medical",
		name = "First responder",
		icon = "🚑",
		stat = "Medical",
		text = "Finish %s medical runs",
		tiers = { { goal = 5, cash = 800 }, { goal = 25, cash = 4000 } },
	},
	{
		id = "sights",
		name = "Sightseer",
		icon = "📸",
		stat = "sights",
		text = "Landmarks found: %s",
		tiers = { { goal = 4, cash = 400 }, { goal = 8, cash = 1200 }, { goal = 12, cash = 4000 } },
	},
}

local ById: { [string]: Milestone } = {}
local Stats: { [string]: boolean } = {}
for _, milestone in List do
	ById[milestone.id] = milestone
	Stats[milestone.stat] = true
end

return { List = List, ById = ById, Stats = Stats }
