--!strict
-- What the townspeople drive: an everyday car in an everyday colour, always the same one for the same seed.
local PaintConfig = require(script.Parent.PaintConfig)

local StreetCars = {}

local DARK = 2 -- "Limo" windows: nobody is modelled inside, and an empty driving seat would show

local CARS = { "Hatchback", "Civet", "Fielder", "PipGTi", "Civet", "Bean", "Crumpet", "SportsSedan", "Ladybird", "BlackCab", "Marlin", "Hatchback" }
local VANS = { "DeliveryVan", "Wanderer", "DeliveryVan", "Mule" }

local CABS = { "SportsSedan", "Civet", "Fielder", "SportsSedan" } -- Manhaven's yellow taxis
local CAB_PAINT = "e8b32a"
local TAXI_SIGN = 2 -- among the hats in StyleConfig

function StreetCars.cab(seed: number): (string, { [string]: string | number })
	return CABS[seed % #CABS + 1], { paint = CAB_PAINT, topper = TAXI_SIGN, tint = DARK }
end

function StreetCars.pick(seed: number, van: boolean?): (string, { [string]: string | number })
	local rng = Random.new(seed)
	local list = if van then VANS else CARS
	local id = list[rng:NextInteger(1, #list)]
	if id == "BlackCab" then
		return id, { tint = DARK }
	elseif id == "DeliveryVan" and rng:NextNumber() < 0.6 then
		return id, { tint = DARK } -- white van, naturally
	end
	return id, { paint = PaintConfig[rng:NextInteger(1, #PaintConfig)].color:ToHex(), tint = DARK }
end

return StreetCars
