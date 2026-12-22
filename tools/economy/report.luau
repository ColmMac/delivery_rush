--[[ rojo build -o build/DeliveryRush.rbxl && lune run tools/economy/report
	Income tables for balancing. The model player averages 62% of top speed, spends 25 s per job on stops and choosing, and keeps a streak of 5.
]]
local Engine = require("../../tests/engine")
Engine.loadPlace("build/DeliveryRush.rbxl")
local env = Engine.environment({})
local Shared, Server = Engine.service("ReplicatedStorage").Shared, Engine.service("ServerScriptService").Server
local R = function(n)
	return env.require(Shared[n])
end
local City, Config, Vehicles, Stats, Rewards, Depot = R("CityData"), R("DeliveryConfig"), R("VehicleConfig"), R("VehicleStats"), R("RewardConfig"), R("DepotConfig")
local Jobs = env.require(Server.JobGenerator)
local rng = Engine.Random(7)
local PACE, FIXED, STREAK, N = 0.62, 25, 5, 100

-- average pay and minutes for one job type in one car, and how often it is on time
local function sample(car, level, kind)
	local cash, minutes, onTime, xp = 0, 0, 0, 0
	for _ = 1, N do
		local at = City.Locations[rng:NextInteger(1, #City.Locations)]
		local job = Jobs.create(rng, at.x, at.z, level, car.tier, kind, {}, {})
		local speed = car.topSpeed * PACE * rng:NextNumber(0.8, 1.15)
		local stops = #job.dropoffs
		local leg = job.distance / speed + 6 * stops
		local left = job.timeLimit - leg
		cash += Jobs.payout(job, { vehicle = car, timeLeft = left, streak = STREAK, integrity = if kind == "Fragile" then 0.85 else nil }).total
		minutes += (FIXED - 6 + leg + job.pickupDistance / speed) / 60
		onTime += if left > 0 then 1 else 0
		xp += job.xp
	end
	return cash / minutes, onTime / N, xp / minutes, cash / N
end

print("PAY PER MINUTE by job type (share on time)")
local cars = { { "Hatchback", 2 }, { "DeliveryVan", 4 }, { "SportsSedan", 6 }, { "Performance", 9 }, { "Supercar", 14 }, { "Aurora", 20 } }
local heading = string.format("%-13s", "")
for _, c in cars do
	heading ..= string.format("%-13s", Vehicles.ById[c[1]].name:sub(1, 11))
end
print(heading)
for _, id in Config.Order do
	local row = string.format("%-13s", id)
	for _, c in cars do
		local car = Vehicles.ById[c[1]]
		local perMinute, onTime = sample(car, c[2], id)
		row ..= if c[2] >= Config.Types[id].minLevel and car.tier >= Config.Types[id].minTier then string.format("%-13s", string.format("£%d (%d%%)", perMinute, onTime * 100)) else string.format("%-13s", "-")
	end
	print(row)
end

print("\nVEHICLES: Standard-to-Long-haul income, and minutes of driving the next car costs")
for _, car in Vehicles.List do
	local level = math.max(car.level or 1, 4)
	local total = 0
	for _, id in { "Standard", "Express", "LongDistance", "MultiDrop" } do
		total += (sample(car, level, id)) / 4
	end
	local tune = 0
	for l = 1, Stats.MaxUpgrade do
		tune += Stats.upgradeCost(car.id, l)
	end
	local fast = table.clone(car)
	fast.topSpeed = Stats.effective(car.id, { Engine = 5 }).topSpeed
	local after = 0
	for _, id in { "Standard", "Express", "LongDistance", "MultiDrop" } do
		after += (sample(fast, level, id)) / 4
	end
	print(string.format("%-14s £%-7d tier %d  £%d/min   price = %3d min of driving   full engine £%d: +£%d/min, all parts £%d", car.name, car.price, car.tier, total, car.price / total, tune, after - total, tune * 4))
end

print("\nFREE CASH, level 1")
local daily, play = 0, 0
for _, r in Rewards.Daily do
	daily += r.cash or 0
end
for _, r in Rewards.Playtime do
	play += r.cash or 0
end
print(`calendar £{daily} a week, playtime £{play} a day`)
print("\nDEPOT: hours for each courier to pay for itself")
local line = ""
for c = 0, Depot.MaxCouriers - 1 do
	line ..= string.format("%.1f  ", Depot.cost(c) / Depot.PayPerMinute / 60)
end
print(line)
