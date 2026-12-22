--!strict
-- Closed loops for ambient traffic. A car's place is a pure function of server time, so every
-- client shows the same traffic without any networking.
local CityData = require(script.Parent.CityData)
local TrafficSignals = require(script.Parent.TrafficSignals)

export type Loop = {
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	length: number,
	plan: any,
	first: number,
	origin: number,
	waited: number,
	free: boolean,
	stops: { { s: number, axis: string } },
	samples: { number }?,
}

local TrafficPaths = {}
local R = 14 -- corner radius
local L, H = CityData.Lines, CityData.HalfWidths

local exists: { [string]: boolean } = {}
for _, e in CityData.Edges do
	exists[`{e[1]}-{e[2]}`] = true
end
local function clear(c0: number, c1: number, r0: number, r1: number): boolean
	local function node(c: number, r: number): number
		return (r - 1) * 7 + c
	end
	for c = c0, c1 - 1 do
		if not exists[`{node(c, r0)}-{node(c + 1, r0)}`] or not exists[`{node(c, r1)}-{node(c + 1, r1)}`] then
			return false
		end
	end
	for r = r0, r1 - 1 do
		if not exists[`{node(c0, r)}-{node(c0, r + 1)}`] or not exists[`{node(c1, r)}-{node(c1, r + 1)}`] then
			return false
		end
	end
	return true
end

-- Clockwise seen from above: that keeps everyone in the left-hand (outer) lane.
local function lane(i: number): number
	return if H[i] > 22 then 12 else 9
end
-- Hand-picked by tools/traffic/search.luau so that no two cars ever overlap. All timings are whole
-- light cycles: a loop takes `cycles`, and its `cars` leave the first light `cycles / cars` apart.
type Plan = { bounds: { number }, cycles: number, cars: number, speed: number, offset: number, back: number }
TrafficPaths.Plans = {
	{ bounds = { 5, 7, 3, 6 }, cycles = 4, cars = 4, speed = 36, offset = 0, back = 18 },
	{ bounds = { 1, 4, 4, 7 }, cycles = 4, cars = 4, speed = 38, offset = 0, back = 18 },
	{ bounds = { 2, 5, 3, 5 }, cycles = 4, cars = 4, speed = 38, offset = 0, back = 0 },
	{ bounds = { 1, 7, 1, 7 }, cycles = 6, cars = 6, speed = 26, offset = 0, back = 0 },
	{ bounds = { 3, 5, 2, 5 }, cycles = 4, cars = 4, speed = 38, offset = 0, back = 18 },
	{ bounds = { 2, 3, 2, 5 }, cycles = 3, cars = 3, speed = 36, offset = 0, back = 36 },
	{ bounds = { 1, 3, 1, 4 }, cycles = 3, cars = 3, speed = 40, offset = 0, back = 18 },
	{ bounds = { 2, 4, 3, 6 }, cycles = 4, cars = 4, speed = 36, offset = 0, back = 18 },
} :: { Plan }

TrafficPaths.Loops = {} :: { Loop }
local HALF_CAR, LINE = 9, 11 -- stop line distance from the junction edge
local ACCEL, BRAKE, CORNER = 16, 20, 21
local STEP, RATE = 1 / 30, 10 -- integration step, stored samples per second

-- Where this loop meets a light: distance along the loop and direction of travel
local function findStops(loop: Loop, b: { number }): { { s: number, axis: string } }
	local w, h, arc = loop.x1 - loop.x0 - 2 * R, loop.z1 - loop.z0 - 2 * R, math.pi * R / 2
	local stops = {}
	local function add(line: number, travelled: number, axis: string, start: number)
		local s = travelled - H[line] - LINE - HALF_CAR
		if s > 4 then -- a light behind the corner we just took is not ours
			table.insert(stops, { s = start + s, axis = axis })
		end
	end
	for _, signal in CityData.Signals do
		local c, r = signal[1], signal[2]
		if c >= b[1] and c <= b[2] then
			if r == b[3] then
				add(c, L[c] - loop.x0 - R, "EW", 0)
			elseif r == b[4] then
				add(c, loop.x1 - R - L[c], "EW", w + h + 2 * arc)
			end
		end
		if r >= b[3] and r <= b[4] then
			if c == b[2] then
				add(r, L[r] - loop.z0 - R, "NS", w + arc)
			elseif c == b[1] then
				add(r, loop.z1 - R - L[r], "NS", 2 * w + h + 3 * arc)
			end
		end
	end
	table.sort(stops, function(p, q)
		return p.s < q.s
	end)
	return stops
end

--[[
	Drives one car round the loop once, obeying the lights, and records its distance over time.
	It starts at its first light as that turns green and must be back there, waiting, a whole number
	of cycles later; that makes the motion repeat for ever. Returns nil when the lap does not fit.
]]
function TrafficPaths.simulate(loop: Loop, plan: Plan): ({ number }?, number)
	local period = plan.cycles * TrafficSignals.Period
	local stops = findStops(loop, plan.bounds)
	loop.stops = stops
	if #stops == 0 then
		loop.first, loop.free = 0, true
		return nil, 0 -- no lights: constant speed
	end
	local first = stops[1]
	local start = if first.axis == "EW" then TrafficSignals.Period / 2 else 0
	loop.first = start
	local w, h, arc = loop.x1 - loop.x0 - 2 * R, loop.z1 - loop.z0 - 2 * R, math.pi * R / 2
	local corners = { w, w + arc + h, 2 * w + 2 * arc + h, 2 * w + 2 * h + 3 * arc }
	local s, v, nextStop = first.s - plan.back, 0, 2
	local origin, finish = s, first.s - plan.back + loop.length
	local samples = { 0 }
	local steps = math.floor(period / STEP + 0.5)
	local waited = 0
	for i = 1, steps do
		local t = start + i * STEP
		local limit = plan.speed
		local target = stops[nextStop]
		local at = if target then target.s - plan.back else finish
		local room = at - s
		local mustStop = if target then TrafficSignals.state(target.axis, t) ~= "Green" else true
		if mustStop and room >= -0.5 then
			if room > v * v / (2 * BRAKE) - 3 then
				limit = math.min(limit, math.sqrt(2 * BRAKE * 0.9 * math.max(0, room)))
			elseif target then
				nextStop += 1 -- too late to stop: carry on through the amber
			end
		end
		for _, corner in corners do
			for lap = 0, loop.length, loop.length do
				local gap = corner + lap - s
				if gap > 0 then
					limit = math.min(limit, math.sqrt(CORNER ^ 2 + 2 * BRAKE * 0.8 * gap))
				elseif gap > -arc then
					limit = math.min(limit, CORNER)
				end
			end
		end
		v = if v > limit then math.max(limit, v - BRAKE * 1.3 * STEP) else math.min(limit, v + ACCEL * STEP)
		s = math.min(s + v * STEP, finish)
		if target and s > at + 1 then
			nextStop += 1
		end
		if finish - s < 0.3 then
			waited += STEP
		end
		if i % math.floor(1 / (STEP * RATE) + 0.5) == 0 then
			table.insert(samples, s - origin)
		end
	end
	loop.origin = origin
	return if finish - s < 0.3 then samples else nil, waited
end

function TrafficPaths.make(plan: Plan): Loop?
	local b = plan.bounds
	if clear(b[1], b[2], b[3], b[4]) then
		local x0, x1 = L[b[1]] - lane(b[1]), L[b[2]] + lane(b[2])
		local z0, z1 = L[b[3]] - lane(b[3]), L[b[4]] + lane(b[4])
		local loop: Loop = {
			x0 = x0,
			x1 = x1,
			z0 = z0,
			z1 = z1,
			length = 2 * (x1 - x0 + z1 - z0) - 8 * R + 2 * math.pi * R,
			plan = plan,
			first = 0,
			origin = 0,
			waited = 0,
			free = false,
			stops = {},
			samples = nil,
		}
		loop.samples, loop.waited = TrafficPaths.simulate(loop, plan)
		return loop
	end
	return nil
end

for _, plan in TrafficPaths.Plans do
	local loop = TrafficPaths.make(plan)
	if loop then
		table.insert(TrafficPaths.Loops, loop)
	end
end

-- Distance along the loop of car number `index` at server time `t`, and its speed
function TrafficPaths.progress(loop: Loop, index: number, t: number): (number, number)
	local plan = loop.plan
	local period = plan.cycles * TrafficSignals.Period
	local local_ = (t - loop.first - (plan.offset + (index - 1) * plan.cycles / plan.cars) * TrafficSignals.Period) % period
	local samples = loop.samples
	if not samples then
		return local_ / period * loop.length, loop.length / period
	end
	local at = local_ * RATE
	local i = math.floor(at)
	local a, b = samples[i + 1] or loop.length, samples[i + 2] or loop.length
	return loop.origin + a + (b - a) * (at - i), (b - a) * RATE
end

-- Position and heading (Roblox yaw) after `s` studs along the loop
function TrafficPaths.at(loop: Loop, s: number): (number, number, number)
	s %= loop.length
	local w, h, arc = loop.x1 - loop.x0 - 2 * R, loop.z1 - loop.z0 - 2 * R, math.pi * R / 2
	-- four sides: direction, start of the straight, centre of the corner that follows
	local sides = {
		{ 1, 0, loop.x0 + R, loop.z0, w, loop.x1 - R, loop.z0 + R },
		{ 0, 1, loop.x1, loop.z0 + R, h, loop.x1 - R, loop.z1 - R },
		{ -1, 0, loop.x1 - R, loop.z1, w, loop.x0 + R, loop.z1 - R },
		{ 0, -1, loop.x0, loop.z1 - R, h, loop.x0 + R, loop.z0 + R },
	}
	for _, d in sides do
		local dx, dz = d[1], d[2]
		if s <= d[5] then
			return d[3] + dx * s, d[4] + dz * s, math.atan2(-dx, -dz)
		end
		s -= d[5]
		if s <= arc then
			local a = s / R
			-- start at the outside of the corner (left of travel) and sweep right
			local ox, oz = dz * R, -dx * R
			local c, n = math.cos(a), math.sin(a)
			local hx, hz = dx * c - dz * n, dz * c + dx * n
			return d[6] + ox * c - oz * n, d[7] + oz * c + ox * n, math.atan2(-hx, -hz)
		end
		s -= arc
	end
	return loop.x0 + R, loop.z0, math.atan2(-1, 0)
end

return TrafficPaths
