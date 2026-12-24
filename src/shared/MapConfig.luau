--!strict
-- The places you can work in. They share one world, far apart, so going from one to the other needs no loading screen.
local CityData = require(script.Parent.CityData)

export type Map = {
	id: string,
	name: string,
	about: string,
	pay: number, -- every delivery and crate is multiplied by this
	level: number, -- needed before it can be bought
	price: number, -- paid once
	bounds: { x0: number, x1: number, z0: number, z1: number },
	arrive: { x: number, z: number }, -- where you appear when you travel there
	crates: { x: number, z: number, reach: number }, -- supply crates land round here
	areas: { any },
	districts: { any },
}

local MapConfig = {}

MapConfig.List = {
	{
		id = "Pinebrook",
		name = "Pinebrook",
		about = "Country town",
		pay = 1,
		level = 1,
		price = 0,
		bounds = CityData.Bounds,
		arrive = CityData.Points.player,
		crates = { x = 0, z = 0, reach = 700 },
		areas = CityData.Areas,
		districts = CityData.Districts,
	},
	{
		id = "Manhaven",
		name = "Manhaven",
		about = "Big city, 2x cash",
		pay = 2,
		level = 20,
		price = 400000,
		bounds = CityData.Metro.Bounds,
		arrive = CityData.Points.metro,
		crates = { x = 9000, z = 0, reach = 800 },
		areas = CityData.Metro.Areas,
		districts = CityData.Metro.Districts,
	},
} :: { Map }

MapConfig.Home = MapConfig.List[1]
MapConfig.ById = {} :: { [string]: Map }
for _, map in MapConfig.List do
	MapConfig.ById[map.id] = map
end

-- The map a place belongs to
function MapConfig.at(x: number): Map
	local best, nearest = MapConfig.Home, math.huge
	for _, map in MapConfig.List do
		local away = math.max(map.bounds.x0 - x, x - map.bounds.x1, 0)
		if away < nearest then
			best, nearest = map, away
		end
	end
	return best
end

return MapConfig
