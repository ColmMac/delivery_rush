--!strict
-- Landmarks to discover by driving past. Saves store the id, so never reuse one.
export type Sight = { id: string, name: string, icon: string, x: number, z: number, radius: number }

local List: { Sight } = {
	{ id = "wheel", name = "The Rush Wheel", icon = "🎡", x = 178, z = -597, radius = 85 },
	{ id = "bandstand", name = "The Bandstand", icon = "🎶", x = -178, z = -597, radius = 85 },
	{ id = "park", name = "Orchard Park", icon = "🌳", x = 360, z = -477, radius = 135 },
	{ id = "westgreen", name = "West Green", icon = "⛲", x = -597, z = 360, radius = 135 },
	{ id = "hospital", name = "St Bloom Hospital", icon = "🏥", x = -169, z = 412, radius = 75 },
	{ id = "cinema", name = "Lumen Cinema", icon = "🎬", x = -77, z = 412, radius = 75 },
	{ id = "fuel", name = "Rush Fuel", icon = "⛽", x = -169, z = 548, radius = 75 },
	{ id = "school", name = "Sunnyside School", icon = "🏫", x = -77, z = 548, radius = 75 },
	{ id = "fire", name = "The Fire Station", icon = "🚒", x = -169, z = 646, radius = 75 },
	{ id = "library", name = "The Town Library", icon = "📚", x = -77, z = 646, radius = 95 },
	{ id = "crane", name = "The Unfinished Tower", icon = "🏗️", x = 398, z = 396, radius = 105 },
	{ id = "lighthouse", name = "The Lighthouse", icon = "🗼", x = 798, z = 798, radius = 130 },
}
local ById: { [string]: Sight } = {}
for _, sight in List do
	ById[sight.id] = sight
end

return { List = List, ById = ById, Cash = 150, XP = 25 }
