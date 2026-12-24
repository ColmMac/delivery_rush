--!strict
--[[
	28-day seasons with two tracks of prizes on the same points: one free for everyone, and one for the Season Pass
	(MonetizationConfig). The pass has prizes of its own and never takes any from the free track. Bought late, it also
	pays every step already reached. Themes rotate and come back, so nothing is ever gone for good.
]]
export type Tier = { points: number, cash: number?, boost: number?, unlock: string? }
export type Theme = { name: string, title: string, tint: string, wrap: string, pass: Prizes }
export type Prizes = { title: string, smoke: string, tint: string, flame: string, glow: string, topper: string, wrap: string } -- the paid track

local SeasonConfig = {
	FirstDay = 20808, -- a Monday (21 December 2026) as a UTC day number
	Days = 28,
	CatchUpDays = 7, -- points count double at the end, for anyone who started late
	Points = { quest = 10, shift = 15, weekly = 40, delivery = 1 },
	DeliveriesPerDay = 20, -- deliveries that earn points each day, so nobody feels they must grind
	Themes = {
		{
			name = "Frost Run",
			title = "t_frost",
			tint = "s_aqua",
			wrap = "s_icicles",
			pass = {
				title = "p_frost",
				smoke = "p_snowdrift",
				tint = "p_arctic",
				flame = "p_frostbite",
				glow = "p_aurora",
				topper = "p_snowman",
				wrap = "p_blizzard",
			},
		},
		{
			name = "Neon Nights",
			title = "t_neon",
			tint = "s_pink",
			wrap = "s_circuit",
			pass = {
				title = "p_neon",
				smoke = "p_haze",
				tint = "p_laser",
				flame = "p_plasma",
				glow = "p_arcade",
				topper = "p_disco",
				wrap = "p_synthwave",
			},
		},
		{
			name = "Harvest Haul",
			title = "t_harvest",
			tint = "s_amber",
			wrap = "s_tartan",
			pass = {
				title = "p_harvest",
				smoke = "p_bonfire",
				tint = "p_maple",
				flame = "p_hearth",
				glow = "p_embers",
				topper = "p_pumpkin",
				wrap = "p_leaves",
			},
		},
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
		{ points = 40, cash = 600 },
		{ points = 110, boost = 3 },
		{ points = 190, unlock = theme.title },
		{ points = 280, cash = 1200 },
		{ points = 370, boost = 5 },
		{ points = 470, unlock = theme.tint },
		{ points = 570, cash = 2000 },
		{ points = 680, boost = 8 },
		{ points = 790, cash = 3000 },
		{ points = 900, unlock = theme.wrap },
	}
end

-- The paid track: one more prize on each of the same steps
function SeasonConfig.paid(id: number): { Tier }
	local prizes = SeasonConfig.theme(id).pass
	local out: { Tier } = {
		{ points = 0, unlock = prizes.title },
		{ points = 0, unlock = prizes.smoke },
		{ points = 0, cash = 2000 },
		{ points = 0, unlock = prizes.tint },
		{ points = 0, unlock = prizes.flame },
		{ points = 0, boost = 10 },
		{ points = 0, unlock = prizes.glow },
		{ points = 0, unlock = prizes.topper },
		{ points = 0, cash = 4000 },
		{ points = 0, unlock = prizes.wrap },
	}
	for i, tier in SeasonConfig.tiers(id) do
		out[i].points = tier.points
	end
	return out
end

return SeasonConfig
