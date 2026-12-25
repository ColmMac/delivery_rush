--!strict
-- How long a trip takes a particular car, and which doors make a trip of a wanted length. No Instances.
local CityData = require(script.Parent.CityData)
local MapConfig = require(script.Parent.MapConfig)
local RoadNetwork = require(script.Parent.RoadNetwork)

export type Plan = { stops: { string }, seconds: number, distance: number }

local RoutePlan = {}

local STEP = 12 -- studs
local PACE = 0.72 -- of top speed: nobody holds it all the way through traffic
local GRIP, BRAKE = 0.25, 0.33 -- share of what the car can do that a decent driver uses
local SWEEP = 26 -- studs of road there is to round a corner with
local ARRIVE = 14 -- speed at the door
local KINDS = { House = true, Office = true, Shop = true, Restaurant = true }
local MOST_STOPS = 5
local USUAL = 0.53 -- average speed of a trip as a share of top speed, near enough to sort places by
local TRIED = 12 -- places looked at closely for each leg
local CLOSE = 0.12 -- a trip this near the wanted length is as good as any other
local STOP = 4 -- seconds that pulling over at a door on the way costs

-- Seconds a car with these stats (VehicleStats.effective) needs along a route
function RoutePlan.seconds(route: { RoadNetwork.Point }, stats: any, start: number?): number
	local top = stats.topSpeed * PACE
	-- the fastest it can be going at each step, from the corners alone
	local limits: { number } = {}
	for i = 1, #route - 1 do
		local a, b, c = route[i], route[i + 1], route[i + 2]
		local dx, dz = b.x - a.x, b.z - a.z
		local length = math.sqrt(dx * dx + dz * dz)
		for _ = 1, math.max(1, math.floor(length / STEP + 0.5)) do
			table.insert(limits, top)
		end
		if c and length > 0 then
			local ex, ez = c.x - b.x, c.z - b.z
			local bend = math.abs(math.atan2(dx * ez - dz * ex, dx * ex + dz * ez))
			local radius = SWEEP / math.max(math.tan(math.min(bend, 3) / 2), 0.01)
			limits[#limits] = math.min(top, math.sqrt(stats.grip * GRIP * radius))
		end
	end
	if #limits == 0 then
		return 0
	end
	limits[#limits] = math.min(limits[#limits], ARRIVE)
	for i = #limits - 1, 1, -1 do
		limits[i] = math.min(limits[i], math.sqrt(limits[i + 1] ^ 2 + 2 * stats.brake * BRAKE * STEP))
	end
	local speed, time = math.max(start or 25, 8), 0
	for _, limit in limits do
		local push = stats.accel * math.max(0, 1 - (speed / stats.topSpeed) ^ 2.2)
		local after = math.min(math.sqrt(speed * speed + 2 * push * STEP), limit)
		time += STEP / math.max((speed + after) / 2, 8)
		speed = math.max(after, 8)
	end
	return time
end

local function between(a: any, b: any, stats: any): (number, number)
	local route, distance = RoadNetwork.route(a.x, a.z, b.x, b.z)
	return RoutePlan.seconds(route, stats), distance
end

-- One leg of about `goal` seconds from `from`; the closest there is if nothing fits
local function leg(rng: Random, from: any, stats: any, goal: number, used: { [string]: boolean }): (any, number, number)
	local map, wanted = MapConfig.at(from.x), goal * stats.topSpeed * USUAL
	local likely = {}
	for _, place in CityData.Locations do
		if KINDS[place.kind] and not used[place.id] and MapConfig.at(place.x) == map then
			table.insert(likely, { place = place, miss = math.abs(RoadNetwork.distance(from.x, from.z, place.x, place.z) - wanted) })
		end
	end
	table.sort(likely, function(a, b)
		return a.miss < b.miss
	end)
	local good, best, bestMiss = {}, nil :: any, math.huge
	for i = 1, math.min(TRIED, #likely) do
		local seconds, distance = between(from, likely[i].place, stats)
		local entry = { place = likely[i].place, seconds = seconds, distance = distance }
		local miss = math.abs(seconds - goal)
		if miss < goal * CLOSE then
			table.insert(good, entry)
		end
		if miss < bestMiss then
			best, bestMiss = entry, miss
		end
	end
	local choice = if #good > 0 then good[rng:NextInteger(1, #good)] else best
	if not choice then
		return nil, 0, 0
	end
	return choice.place, choice.seconds, choice.distance
end

--[[
	Doors that make a trip of about `goal` seconds from a location. One door where the map is big enough for the car,
	otherwise a few in a row, so that even the fastest cars get a trip of the full length. `most` is how many doors at most.
]]
function RoutePlan.find(rng: Random, fromId: string, stats: any, goal: number, most: number?): Plan?
	local best: Plan? = nil
	for count = 1, most or MOST_STOPS do
		local at, used = RoadNetwork.LocationById[fromId], { [fromId] = true }
		local plan: Plan = { stops = {}, seconds = 0, distance = 0 }
		plan.seconds = STOP * (count - 1)
		for i = 1, count do
			local place, seconds, distance = leg(rng, at, stats, (goal - plan.seconds) / (count - i + 1), used)
			if not place then
				break
			end
			used[place.id] = true
			table.insert(plan.stops, place.id)
			plan.seconds += seconds
			plan.distance += distance
			at = place
		end
		if #plan.stops > 0 and (not best or math.abs(plan.seconds - goal) < math.abs(best.seconds - goal)) then
			best = plan
		end
		if best and math.abs(best.seconds - goal) <= goal * CLOSE then
			break
		end
	end
	return best
end

-- Seconds for a trip that has already been laid out
function RoutePlan.trip(fromId: string, stops: { string }, stats: any): number
	local at, total = RoadNetwork.LocationById[fromId], STOP * (#stops - 1)
	for _, id in stops do
		local place = RoadNetwork.LocationById[id]
		total += (between(at, place, stats))
		at = place
	end
	return total
end

return RoutePlan
