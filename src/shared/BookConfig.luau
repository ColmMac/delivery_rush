--!strict
-- The town book: every front door in Pinebrook, and how well its owner knows you.
local CityData = require(script.Parent.CityData)
local MapConfig = require(script.Parent.MapConfig)

local BookConfig = {
	Hearts = { 1, 5, 15 }, -- visits needed for each heart
	FreshWeight = 3, -- unvisited doors are this much likelier to be offered
	RegularFrom = 3, -- deliveries before the first regular asks for you
	RegularTip = 1.5, -- pay multiplier, once a day
	-- doors at a given heart -> reward
	Milestones = {
		{ id = "b1_20", heart = 1, doors = 20, boost = 3 },
		{ id = "b1_all", heart = 1, doors = 57, boost = 5 },
		{ id = "b2_20", heart = 2, doors = 20, boost = 5 },
		{ id = "b2_all", heart = 2, doors = 57, boost = 10, unlock = "t_regular" },
		{ id = "b3_20", heart = 3, doors = 20, boost = 10 },
		{ id = "b3_all", heart = 3, doors = 57, boost = 15, unlock = "t_town" },
	} :: { { id: string, heart: number, doors: number, boost: number, unlock: string? } },
}

BookConfig.Doors = {} :: { any }
BookConfig.IsDoor = {} :: { [string]: boolean }
for _, location in CityData.Locations do
	if (location.kind == "House" or location.kind == "Office") and MapConfig.at(location.x) == MapConfig.Home then
		table.insert(BookConfig.Doors, location)
		BookConfig.IsDoor[location.id] = true
	end
end

function BookConfig.hearts(visits: number): number
	local hearts = 0
	for i, needed in BookConfig.Hearts do
		if visits >= needed then
			hearts = i
		end
	end
	return hearts
end

-- How many doors have at least this many hearts
function BookConfig.doorsAt(visits: { [string]: number }, heart: number): number
	local count = 0
	for _, seen in visits do
		if seen >= BookConfig.Hearts[heart] then
			count += 1
		end
	end
	return count
end

-- The town may be rebuilt with fewer doors, so "all" never asks for more than exist
function BookConfig.doorsNeeded(doors: number): number
	return math.min(doors, #BookConfig.Doors)
end

-- Today's regular is the same for everyone, so players can talk about it. 23 must share no factor with the number
-- of doors (112 now), so that every door gets a turn before any repeats; tests/integration checks.
function BookConfig.regular(day: number): any
	return BookConfig.Doors[day * 23 % #BookConfig.Doors + 1]
end

return BookConfig
