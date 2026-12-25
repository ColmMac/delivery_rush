--!strict
-- Pure job creation and pay rules (no Instances, unit-tested).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CityData = require(Shared.CityData)
local DeliveryConfig = require(Shared.DeliveryConfig)
local EventConfig = require(Shared.EventConfig)
local MapConfig = require(Shared.MapConfig)
local RoadNetwork = require(Shared.RoadNetwork)

export type Job = {
	id: string,
	type: string,
	item: string,
	pickup: string, -- location ids
	dropoffs: { string }, -- visited in order
	pickupDistance: number,
	distance: number,
	timeLimit: number,
	payment: number, -- before vehicle, tip and streak bonuses
	difficulty: number,
	xp: number,
	mapPay: number, -- what this map multiplies the pay by, added when the delivery is paid
	rush: boolean?, -- turned into a next minute delivery when it was collected
	regularDay: number?, -- set on the job for today's regular customer
}
-- fresh: doors never visited, which come up more often. regular: the door of today's regular, if still to be served.
export type Extras = { fresh: { [string]: boolean }?, freshWeight: number?, regular: string?, regularDay: number? }

local JobGenerator = {}
local serial = 0

local places: { [string]: { [string]: { any } } } = {} -- map id, then kind
for _, location in CityData.Locations do
	local map = MapConfig.at(location.x).id
	places[map] = places[map] or {}
	places[map][location.kind] = places[map][location.kind] or {}
	table.insert(places[map][location.kind], location)
end

local function candidates(map: MapConfig.Map, kinds: { string }): { any }
	local out = {}
	for _, kind in kinds do
		local list = places[map.id][kind]
		table.move(list, 1, #list, #out + 1, out)
	end
	return out
end

local function chooseType(rng: Random, level: number, tier: number, taken: { [string]: number }, newcomer: boolean?)
	local total, pool = 0, {}
	for _, id in DeliveryConfig.Order do
		local t = DeliveryConfig.Types[id]
		if level >= t.minLevel and tier >= t.minTier and not (newcomer and t.stops) then -- one parcel at a time to begin with
			local weight = t.weight / (1 + 2 * (taken[id] or 0)) -- favour variety within one set of offers
			total += weight
			table.insert(pool, { t, weight })
		end
	end
	local roll = rng:NextNumber() * total
	for _, entry in pool do
		roll -= entry[2]
		if roll <= 0 then
			return entry[1]
		end
	end
	return pool[1][1]
end

local function pick(rng: Random, list: { any }): any
	return list[rng:NextInteger(1, #list)]
end

-- Random entry whose distance is inside [lo, hi], else the closest miss
local function pickInBand(
	rng: Random,
	list: { any },
	distanceTo: (any) -> number,
	lo: number,
	hi: number,
	used: { [string]: boolean },
	fresh: { [string]: boolean }?,
	weight: number?
): (any, number)
	local good, best, bestMiss, bestDist = {}, nil, math.huge, 0
	for _, location in list do
		if not used[location.id] then
			local d = distanceTo(location)
			if d >= lo and d <= hi then
				for _ = 1, if fresh and fresh[location.id] then weight or 1 else 1 do
					table.insert(good, { location, d })
				end
			else
				local miss = if d < lo then lo - d else d - hi
				if miss < bestMiss then
					best, bestMiss, bestDist = location, miss, d
				end
			end
		end
	end
	if #good > 0 then
		local choice = pick(rng, good)
		return choice[1], choice[2]
	end
	return best, bestDist
end

function JobGenerator.create(
	rng: Random,
	x: number,
	z: number,
	level: number,
	tier: number,
	forced: string?,
	taken: { [string]: number },
	used: { [string]: boolean },
	newcomer: boolean?,
	extras: Extras?,
	dropId: string?
): Job
	local C = DeliveryConfig
	local map = MapConfig.at(x) -- a job never leaves the map it starts in
	local t = if forced then C.Types[forced] else chooseType(rng, level, tier, taken, newcomer)

	local pickupBand = if newcomer then C.Newcomer.pickup else C.PickupDistance
	local dropBand = if newcomer then C.Newcomer.distance else t.distance
	local pickup, pickupDistance = pickInBand(rng, candidates(map, t.pickups), function(l)
		return RoadNetwork.distance(x, z, l.x, l.z)
	end, pickupBand[1], pickupBand[2], used)
	used[pickup.id] = true
	local dropoffs, distance, last = {}, 0, pickup
	for _ = 1, if t.stops then rng:NextInteger(t.stops[1], t.stops[2]) else 1 do
		local stop, leg = pickInBand(rng, if dropId then { RoadNetwork.LocationById[dropId] } else candidates(map, t.dropoffs), function(l)
			return RoadNetwork.distance(last.x, last.z, l.x, l.z)
		end, dropBand[1], dropBand[2], used, extras and extras.fresh, extras and extras.freshWeight)
		used[stop.id] = true
		table.insert(dropoffs, stop.id)
		distance += leg
		last = stop
	end

	local timeFactor = math.max(C.MinTimeFactor, 1 - C.LevelTimeCut * (level - 1))
	local timeLimit = math.ceil((distance / t.refSpeed + t.grace + 5 * (#dropoffs - 1)) * timeFactor)
	local levelBonus = 1 + C.LevelPayBonus * (level - 1)
	local payment = (t.basePay + distance * t.payPerStud + pickupDistance * C.PickupLegPay) * levelBonus
	local difficulty = t.difficulty + (if distance > 1600 then 1 else 0) + (if timeFactor < 0.88 then 1 else 0)

	serial += 1
	return {
		id = `J{serial}`,
		type = t.id,
		item = pick(rng, C.Items[pickup.kind]),
		pickup = pickup.id,
		dropoffs = dropoffs,
		pickupDistance = math.floor(pickupDistance),
		distance = math.floor(distance),
		timeLimit = timeLimit,
		payment = math.floor(payment / 5 + 0.5) * 5,
		difficulty = math.clamp(difficulty, 1, 5),
		xp = t.xp + math.floor(distance / 100),
		mapPay = map.pay,
	}
end

-- Three distinct offers; the first is always a Standard job so there is an easy option.
function JobGenerator.offers(rng: Random, x: number, z: number, level: number, tier: number, count: number?, newcomer: boolean?, extras: Extras?): { Job }
	local jobs, taken, used = {}, {}, {}
	local total = count or DeliveryConfig.OfferCount
	for i = 1, total do
		local regular = if extras and i == total then extras.regular else nil
		if regular and used[regular] then
			regular = nil -- one of the other jobs already goes there
		end
		local job = JobGenerator.create(rng, x, z, level, tier, if i == 1 or regular then "Standard" else nil, taken, used, newcomer, extras, regular)
		if regular and extras then
			job.regularDay = extras.regularDay
		end
		taken[job.type] = (taken[job.type] or 0) + 1
		table.insert(jobs, job)
	end
	return jobs
end

export type PayoutLine = { label: string, amount: number }
export type Payout = { lines: { PayoutLine }, total: number, onTime: boolean }
export type PayoutContext = {
	vehicle: any, -- VehicleConfig entry
	payBonus: number?, -- instead of the car's own
	timeLeft: number, -- may be negative
	streak: number, -- before this delivery
	integrity: number?, -- fragile cargo, 0-1
	raid: string?, -- "escaped"
	mapPay: number?, -- the whole job is worth this many times as much
	mapName: string?,
	multipliers: { { label: string, factor: number } }?, -- events, boosts, gamepasses
}

-- Itemised payout. Every line is an integer and the lines always add up to the total.
function JobGenerator.payout(job: Job, ctx: PayoutContext): Payout
	local C = DeliveryConfig
	local onTime = ctx.timeLeft >= 0
	local lines: { PayoutLine }, total = {}, 0
	local function add(label: string, amount: number)
		amount = math.floor(amount + 0.5)
		if amount ~= 0 then
			table.insert(lines, { label = label, amount = amount })
			total += amount
		end
	end

	add("Delivery fee", job.payment)
	local vehicle = ctx.vehicle
	add(`{vehicle.name} bonus`, job.payment * ((ctx.payBonus or vehicle.payBonus) - 1 + (if vehicle.bonusFor == job.type then vehicle.bonusAmount else 0)))
	local core = total
	if ctx.integrity and ctx.integrity < 1 then
		add("Damage", -core * (1 - ctx.integrity))
	elseif ctx.integrity then
		add("Not a scratch", core * C.PerfectBonus)
	end
	if ctx.raid == "escaped" then
		add("Raiders escaped", core * EventConfig.Raid.EscapeBonus)
	end
	if onTime then
		add("Speed tip", job.payment * C.SpeedTip * math.clamp(ctx.timeLeft / job.timeLimit, 0, 1))
		add(`Streak x{ctx.streak}`, core * C.StreakBonus * math.min(ctx.streak, C.StreakCap))
	else
		add("Late", -total * (1 - C.LatePay))
	end
	if job.rush and onTime then
		add("Next minute", total * (EventConfig.NextMinute.Pay - 1))
	end
	if ctx.mapPay and ctx.mapPay ~= 1 then
		add(`{ctx.mapName or "City"} {ctx.mapPay}x`, total * (ctx.mapPay - 1))
	end
	-- Bonuses add up instead of multiplying each other: 2x cash in rush hour (+50%) pays 2.5x, not 3x
	local worth = total
	for _, m in ctx.multipliers or {} do
		add(m.label, worth * (m.factor - 1))
	end
	return { lines = lines, total = math.max(0, total), onTime = onTime }
end

return JobGenerator
