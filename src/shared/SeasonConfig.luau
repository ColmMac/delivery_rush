--!strict
-- Free 28-day seasons. Themes rotate and come back, so nothing is ever gone for good.
export type Tier = { points: number, cash: number?, boost: number?, unlock: string? }
export type Theme = { name: string, title: string, finish: string, tint: string }

local SeasonConfig = {
	FirstDay = 20808, -- a Monday (21 December 2026) as a UTC day number
	Days = 28,
	CatchUpDays = 7, -- points count double at the end, for anyone who started late
	Points = { quest = 10, shift = 15, weekly = 40, delivery = 1 },
	DeliveriesPerDay = 20, -- deliveries that earn points each day, so nobody feels they must grind
	Themes = {
		{ name = "Frost Run", title = "t_frost", finish = "s_glass", tint = "s_aqua" },
		{ name = "Neon Nights", title = "t_neon", finish = "s_foil", tint = "s_pink" },
		{ name = "Harvest Haul", title = "t_harvest", finish = "s_tread", tint = "s_amber" },
	} :: { Theme },
}

-- Season number since the first one, days left including today, and whether points are doubled
function SeasonConfig.at(day: number): (number, number, boolean)
	local since = math.max(0, day - SeasonConfig.FirstDay)
	local left = SeasonConfig.Days - since % SeasonConfig.Days
	return since // SeasonConfig.Days + 1, left, left <= SeasonConfig.CatchUpDays
end

function SeasonConfig.theme(id: number): Theme
	return SeasonConfig.Themes[(id - 1) % #SeasonConfig.Themes + 1]
end

function SeasonConfig.tiers(id: number): { Tier }
	local theme = SeasonConfig.theme(id)
	return {
		{ points = 40, cash = 300 },
		{ points = 110, boost = 3 },
		{ points = 190, unlock = theme.title },
		{ points = 280, cash = 600 },
		{ points = 370, boost = 5 },
		{ points = 470, unlock = theme.tint },
		{ points = 570, cash = 1000 },
		{ points = 680, boost = 8 },
		{ points = 790, cash = 1500 },
		{ points = 900, unlock = theme.finish },
	}
end

return SeasonConfig
