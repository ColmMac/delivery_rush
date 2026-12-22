--!strict
-- Pure job creation and pay rules (no Instances, unit-tested).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CityData = require(Shared.CityData)
local DeliveryConfig = require(Shared.DeliveryConfig)
local RoadNetwork = require(Shared.RoadNetwork)

export type Job = {
	id: string,
	type: string,
	item: string,
	pickup: string, -- location ids
	dropoff: string,
	pickupDistance: number,
	distance: number,
	timeLimit: number,
	payment: number, -- before vehicle, tip and streak bonuses
	difficulty: number,
	xp: number,
}

local JobGenerator = {}
local serial = 0

local byKind: { [string]: { any } } = {}
for _, location in CityData.Locations do
	byKind[location.kind] = byKind[location.kind] or {}
	table.insert(byKind[location.kind], location)
end

local function candidates(kinds: { string }): { any }
	local out = {}
	for _, kind in kinds do
		table.move(byKind[kind], 1, #byKind[kind], #out + 1, out)
	end
	return out
end

local function chooseType(rng: Random, level: number, tier: number, taken: { [string]: number })
	local total, pool = 0, {}
	for _, id in DeliveryConfig.Order do
		local t = DeliveryConfig.Types[id]
		if level >= t.minLevel and tier >= t.minTier then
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
local function pickInBand(rng: Random, list: { any }, distanceTo: (any) -> number, lo: number, hi: number, used: { [string]: boolean }): (any, number)
	local good, best, bestMiss, bestDist = {}, nil, math.huge, 0
	for _, location in list do
		if not used[location.id] then
			local d = distanceTo(location)
			if d >= lo and d <= hi then
				table.insert(good, { location, d })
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

function JobGenerator.create(rng: Random, x: number, z: number, level: number, tier: number, forced: string?, taken: { [string]: number }, used: { [string]: boolean }): Job
	local C = DeliveryConfig
	local t = if forced then C.Types[forced] else chooseType(rng, level, tier, taken)

	local pickup, pickupDistance = pickInBand(rng, candidates(t.pickups), function(l)
		return RoadNetwork.distance(x, z, l.x, l.z)
	end, C.PickupDistance[1], C.PickupDistance[2], used)
	used[pickup.id] = true
	local dropoff, distance = pickInBand(rng, candidates(t.dropoffs), function(l)
		return RoadNetwork.distance(pickup.x, pickup.z, l.x, l.z)
	end, t.distance[1], t.distance[2], used)
	used[dropoff.id] = true

	local timeFactor = math.max(C.MinTimeFactor, 1 - C.LevelTimeCut * (level - 1))
	local timeLimit = math.ceil((distance / t.refSpeed + t.grace) * timeFactor)
	local levelBonus = 1 + C.LevelPayBonus * (level - 1)
	local payment = (t.basePay + distance * t.payPerStud + pickupDistance * C.PickupLegPay) * levelBonus
	local difficulty = t.difficulty + (if distance > 1600 then 1 else 0) + (if timeFactor < 0.88 then 1 else 0)

	serial += 1
	return {
		id = `J{serial}`,
		type = t.id,
		item = pick(rng, C.Items[pickup.kind]),
		pickup = pickup.id,
		dropoff = dropoff.id,
		pickupDistance = math.floor(pickupDistance),
		distance = math.floor(distance),
		timeLimit = timeLimit,
		payment = math.floor(payment / 5 + 0.5) * 5,
		difficulty = math.clamp(difficulty, 1, 5),
		xp = t.xp + math.floor(distance / 100),
	}
end

-- Three distinct offers; the first is always a Standard job so there is an easy option.
function JobGenerator.offers(rng: Random, x: number, z: number, level: number, tier: number): { Job }
	local jobs, taken, used = {}, {}, {}
	for i = 1, DeliveryConfig.OfferCount do
		local job = JobGenerator.create(rng, x, z, level, tier, if i == 1 then "Standard" else nil, taken, used)
		taken[job.type] = (taken[job.type] or 0) + 1
		table.insert(jobs, job)
	end
	return jobs
end

export type Payout = { base: number, vehicle: number, tip: number, streak: number, late: number, total: number, onTime: boolean }

-- Final payout. `timeLeft` may be negative; `streak` is the streak before this delivery.
function JobGenerator.payout(job: Job, vehicle: any, timeLeft: number, streak: number): Payout
	local C = DeliveryConfig
	local onTime = timeLeft >= 0
	local base = job.payment
	local bonus = vehicle.payBonus - 1 + (if vehicle.bonusFor == job.type then vehicle.bonusAmount else 0)
	local vehiclePay = math.floor(base * bonus)
	if not onTime then
		local full = base + vehiclePay
		local total = math.floor(full * C.LatePay)
		return { base = base, vehicle = vehiclePay, tip = 0, streak = 0, late = total - full, total = total, onTime = false }
	end
	local tip = math.floor(base * C.SpeedTip * math.clamp(timeLeft / job.timeLimit, 0, 1))
	local streakPay = math.floor((base + vehiclePay) * C.StreakBonus * math.min(streak, C.StreakCap))
	return { base = base, vehicle = vehiclePay, tip = tip, streak = streakPay, late = 0, total = base + vehiclePay + tip + streakPay, onTime = true }
end

return JobGenerator
