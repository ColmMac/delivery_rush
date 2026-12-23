--!strict
-- What the townspeople drive: an everyday car in an everyday colour, always the same one for the same seed.
local PaintConfig = require(script.Parent.PaintConfig)

local StreetCars = {}

local CARS = { "Hatchback", "Civet", "Fielder", "Trekka", "Civet", "Bean", "Crumpet", "SportsSedan", "Ladybird", "BlackCab", "Marlin", "Hatchback" }
local VANS = { "DeliveryVan", "Wanderer", "DeliveryVan", "Mule" }

function StreetCars.pick(seed: number, van: boolean?): (string, { [string]: string | number })
	local rng = Random.new(seed)
	local list = if van then VANS else CARS
	local id = list[rng:NextInteger(1, #list)]
	if id == "BlackCab" then
		return id, {}
	elseif id == "DeliveryVan" and rng:NextNumber() < 0.6 then
		return id, {} -- white van, naturally
	end
	return id, { paint = PaintConfig[rng:NextInteger(1, #PaintConfig)].color:ToHex() }
end

return StreetCars
