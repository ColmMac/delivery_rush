--[[ rojo build -o build/DeliveryRush.rbxl && lune run tools/traffic/search
	Finds traffic schedules in which no two cars ever overlap, then prints the Plans table for
	src/shared/TrafficPaths.luau. Run it again after moving roads or traffic lights.
]]
local Engine = require("../../tests/engine")
Engine.loadPlace("build/DeliveryRush.rbxl", true)
local env = Engine.environment({})
local Shared = Engine.service("ReplicatedStorage").Shared
local Paths, Signals = env.require(Shared.TrafficPaths), env.require(Shared.TrafficSignals)
local rng = Engine.Random(tonumber(require("@lune/process").args[1]) or 1)

local BOUNDS = { { 1, 7, 1, 7 }, { 2, 6, 2, 6 }, { 3, 5, 2, 5 }, { 2, 4, 3, 6 }, { 4, 6, 3, 7 }, { 1, 3, 1, 4 }, { 1, 4, 4, 7 }, { 5, 7, 3, 6 }, { 3, 6, 3, 5 }, { 2, 5, 3, 5 }, { 2, 3, 2, 5 }, { 5, 6, 2, 5 } }
local HYPER, DT = 12, 0.4 -- cycles until everything repeats, seconds between samples
local COUNT = math.floor(HYPER * Signals.Period / DT + 0.5)

-- every car as two discs per sample
local function track(loop)
	local out = {}
	for index = 1, loop.plan.cars do
		local points = table.create(COUNT * 4)
		for k = 0, COUNT - 1 do
			local x, z, heading = Paths.at(loop, (Paths.progress(loop, index, k * DT)))
			local fx, fz = -math.sin(heading) * 4.4, -math.cos(heading) * 4.4
			points[k * 4 + 1], points[k * 4 + 2], points[k * 4 + 3], points[k * 4 + 4] = x + fx, z + fz, x - fx, z - fz
		end
		table.insert(out, points)
	end
	return out
end
local LIMIT = 8.2 ^ 2
local function clash(a, b)
	local n = 0
	for k = 0, COUNT - 1 do
		local i = k * 4
		local ax, az, bx, bz = a[i + 1], a[i + 2], b[i + 1], b[i + 2]
		if math.abs(ax - bx) < 30 and math.abs(az - bz) < 30 then
			local cx, cz, dx, dz = a[i + 3], a[i + 4], b[i + 3], b[i + 4]
			if (ax - bx) ^ 2 + (az - bz) ^ 2 < LIMIT or (ax - dx) ^ 2 + (az - dz) ^ 2 < LIMIT
				or (cx - bx) ^ 2 + (cz - bz) ^ 2 < LIMIT or (cx - dx) ^ 2 + (cz - dz) ^ 2 < LIMIT then
				n += 1
			end
		end
	end
	return n
end

local options = {}
for i, bounds in BOUNDS do
	options[i] = {}
	for _, cycles in { 3, 4, 6 } do
		for speed = 26, 42, 2 do
			for _, back in { 0, 18, 36 } do
				local plan = { bounds = bounds, cycles = cycles, cars = 1, speed = speed, offset = 0, back = back }
				local loop = Paths.make(plan)
				if loop then
					local natural = loop.length / (cycles * Signals.Period)
					if loop.samples or (loop.free and back == 0 and speed == 26 and natural > 27 and natural < 42) then
						if not loop.samples or loop.waited < 13 then
							table.insert(options[i], plan)
						end
					end
				end
			end
		end
	end
	print(table.concat(bounds, "-"), #options[i], "workable timings")
end

local best, bestCars
for attempt = 1, 40 do
	local chosen, tracks, total = {}, {}, 0
	local order = {}
	for i = 1, #BOUNDS do
		table.insert(order, rng:NextInteger(1, #order + 1), i)
	end
	for _, i in order do
		for _, cars in { 6, 4, 3, 2, 1 } do
			local placed = false
			for _ = 1, 16 do
				local base = options[i][if #options[i] > 0 then rng:NextInteger(1, #options[i]) else 1]
				if not base or base.cycles % cars ~= 0 or cars > (if base.bounds[2] - base.bounds[1] == 6 then 6 else 4) then
					continue
				end
				local plan = table.clone(base)
				plan.cars, plan.offset = cars, rng:NextInteger(0, base.cycles // cars - 1)
				local mine = track(Paths.make(plan))
				local ok = true
				for m, points in mine do
					for n = m + 1, #mine do
						ok = ok and clash(points, mine[n]) == 0
					end
					for _, other in tracks do
						if not ok or clash(points, other) > 0 then
							ok = false
							break
						end
					end
					if not ok then
						break
					end
				end
				if ok then
					table.move(mine, 1, #mine, #tracks + 1, tracks)
					table.insert(chosen, plan)
					total += cars
					placed = true
					break
				end
			end
			if placed then
				break
			end
		end
	end
	if not best or total > bestCars then
		best, bestCars = chosen, total
		print(`attempt {attempt}: {total} cars on {#chosen} loops`)
	end
end
for _, p in best do
	print(string.format("\t{ bounds = { %s }, cycles = %d, cars = %d, speed = %d, offset = %d, back = %d },", table.concat(p.bounds, ", "), p.cycles, p.cars, p.speed, p.offset, p.back))
end
