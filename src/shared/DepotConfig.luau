--!strict
-- The courier depot: a long-term home for spare cash. Hired couriers earn a little while you play,
-- and a quarter of that while you are away, up to a cap. Driving always pays better.
local Depot = {
	MinLevel = 5,
	MaxCouriers = 10,
	PayPerMinute = 30, -- per courier
	CapMinutes = 60, -- the safe holds this many minutes of income
	OfflineShare = 0.25,
	OfflineHours = 4,
	FirstCost = 15000,
	CostGrowth = 1.35,
}

function Depot.cost(couriers: number): number
	return math.floor(Depot.FirstCost * Depot.CostGrowth ^ couriers / 250 + 0.5) * 250
end

function Depot.rate(couriers: number): number
	return Depot.PayPerMinute * couriers
end

function Depot.cap(couriers: number): number
	return Depot.rate(couriers) * Depot.CapMinutes
end

-- Money in the safe after `minutes` more of earning
function Depot.earn(couriers: number, banked: number, minutes: number): number
	return math.min(Depot.cap(couriers), banked + Depot.rate(couriers) * minutes)
end

return Depot
