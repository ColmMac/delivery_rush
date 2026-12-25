--[[ lune run tests/racecheck [CarId ...] : how fast cars get round the speedway, for tuning the race by hand.

	For each car: a lap by somebody on a keyboard, through the game's own physics on flat ground, next to a lap by one of
	our racers at pace 1. Then a whole race of our racers alone, to see whether they keep off each other. ]]
local Engine = require("./engine")
local process = require("@lune/process")
Engine.loadPlace("build/DeliveryRush.rbxl", false)
local env = Engine.environment({})
local Shared = Engine.service("ReplicatedStorage").Shared
local function R(n)
	return env.require(Shared[n])
end
local Stats, Dyn, Geo, Track = R("VehicleStats"), R("VehicleDynamics"), R("VehicleGeometry"), R("RaceTrack")
local Driver = env.require(Engine.service("ServerScriptService").Server.RaceDriver)
local Vector3, CFrame = Engine.roblox.Vector3, Engine.roblox.CFrame
local NITRO_SPEED, NITRO_ACCEL, NITRO_DRAIN, NITRO_REGEN = 1.2, 1.7, 0.34, 0.035 -- as in DriveController

-- sharp: how early and exactly they react, 0 to 1. boosts: uses nitro
local function human(id, upgrades, sharp, boosts)
	local g, stats = Geo[id], Stats.effective(id, upgrades)
	local live = table.clone(stats)
	live.steerTop = stats.topSpeed
	local dt = 1 / 60
	local size = Vector3.new(g.width - 0.2, math.min(g.bodyTop, g.clearance + 3) - g.clearance, g.length - 0.4)
	local cy, cz = g.clearance + size.Y / 2, (g.front + g.back) / 2
	local mass = size.X * size.Y * size.Z * 1.6
	local I = Vector3.new(size.Y ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Y ^ 2) * (mass / 12)
	local s, side = Track.slot(8, g.length)
	local x, z, heading = Track.at(s, side)
	local cf, vel, ang = CFrame.new(x, cy, z) * CFrame.Angles(0, heading, 0), Vector3.zero, Vector3.zero
	local rest, mounts = g.wheel + 0.6, {}
	for _, az in g.axles do
		for _, k in { -1, 1 } do
			table.insert(mounts, Vector3.new(k * g.track / 2, rest - cy, az - cz))
		end
	end
	-- the bends ahead, as somebody would judge them
	local plan = Driver.new({ topSpeed = stats.topSpeed * 1.25, accel = 1, brake = stats.brake, grip = stats.grip }, 1, 0, 0, Engine.Random(1))
	local state, tank, time, key, held, widest = Dyn.newState(), 1, 0, 0, 0, 0
	local laps, lap = {}, 1
	while lap <= 3 and time < 400 do
		local speed = vel.Magnitude
		s, side = Track.near(cf.X, cf.Z, s)
		widest = math.max(widest, math.abs(side))
		if s >= lap * Track.Length then
			laps[lap], lap = time, lap + 1
		end
		-- steers for a point ahead on the fast line, with keys that are either down or not
		held -= dt
		if held <= 0 then
			local ahead = s + 14 + speed * 0.42
			local px, pz = Track.at(ahead, Track.line(ahead) * 0.8)
			local to = cf:PointToObjectSpace(Vector3.new(px, cy, pz))
			local bearing = math.atan2(to.X, -to.Z) + ang.Y * 0.2
			local was = key
			key = if math.abs(bearing) < 0.05 + 0.05 * (1 - sharp) then 0 else math.sign(bearing)
			held = if key ~= was then 0.03 + 0.09 * (1 - sharp) else 0
		end
		local at = (s + speed * 0.12) % Track.Length / Track.Step
		local limit = plan.limits[math.floor(at) % #plan.limits + 1] * (0.86 + 0.12 * sharp)
		local gas = if speed > limit + 6 then -1 elseif speed > limit then 0 else 1
		local nitro = boosts and gas > 0 and tank > 0.02 and limit > stats.topSpeed * 1.05 and math.abs(side) < 20
		tank = math.clamp(tank + dt * (if nitro then -NITRO_DRAIN else NITRO_REGEN) / stats.nitroSize, 0, 1)
		live.topSpeed = stats.topSpeed * (if nitro then NITRO_SPEED else 1)
		live.accel = stats.accel * (if nitro then NITRO_ACCEL else 1)
		local contacts = {}
		for i, m in mounts do
			local o = cf * m
			contacts[i] = { distance = math.max(o.Y / cf.UpVector.Y, 0), normal = Vector3.yAxis }
		end
		local f, t = Dyn.step(
			live,
			g.axles[2] - g.axles[1],
			mounts,
			rest,
			{ cframe = cf, velocity = vel, angularVelocity = ang, mass = mass, inertia = I },
			{ throttle = gas, steer = key, handbrake = false },
			contacts,
			state,
			dt
		)
		for _ = 1, 2 do
			local h = dt / 2
			vel += (f / mass + Vector3.new(0, -196.2, 0)) * h
			local tl, wl = cf:VectorToObjectSpace(t), cf:VectorToObjectSpace(ang)
			ang = cf:VectorToWorldSpace(wl + Vector3.new(tl.X / I.X, tl.Y / I.Y, tl.Z / I.Z) * h)
			local a = ang.Magnitude * h
			cf = (if a > 1e-9 then CFrame.fromAxisAngle(ang.Unit, a) * cf.Rotation else cf.Rotation) + (cf.Position + vel * h)
		end
		time += dt
	end
	return laps, widest
end

local function ours(id, upgrades, pace)
	local r = Driver.new(Stats.effective(id, upgrades), pace, Track.slot(8, Geo[id].length), 9, Engine.Random(3))
	r.taste, r.wait = 0, 0
	local laps, lap, time = {}, 1, 0
	while lap <= 3 and time < 400 do
		Driver.step(r, {}, nil, false, 0.1)
		time += 0.1
		if r.s >= lap * Track.Length then
			laps[lap], lap = time, lap + 1
		end
	end
	return laps
end

local cars = if #process.args > 0 then process.args else { "Hatchback", "DeliveryVan", "SportsSedan", "Performance", "Supercar", "EclipseLM" }
local full = { Engine = 3, Gearbox = 3, Tyres = 3, Brakes = 3, Suspension = 3, Nitro = 3 }
print(string.format("a lap is %.0f studs; seconds for the race and for the last lap, (widest from the middle)", Track.Length))
for _, id in cars do
	local line = string.format("%-12s top %3.0f", id, Stats.effective(id, {}).topSpeed)
	for _, case in { { "tidy", {}, 1, false }, { "with nitro", {}, 1, true }, { "sloppy", {}, 0.2, false }, { "tidy, all parts", full, 1, false } } do
		local laps, wide = human(id, case[2], case[3], case[4])
		line ..= string.format(" | %s %.0f %.1f (%.0f)", case[1], laps[3] or -1, (laps[3] or 0) - (laps[2] or 0), wide)
	end
	local laps = ours(id, {}, 1)
	print(line .. string.format(" | ours %.0f %.1f", laps[3] or -1, (laps[3] or 0) - (laps[2] or 0)))
end

-- A full grid: how often two of them are inside each other, and how the race unfolds
print("our racers alone: finishing times, how much of the time two are touching, places changed after the first bend")
for _, case in { { "Hatchback", 8, nil }, { "Supercar", 8, nil }, { "Hatchback", 12, 6 }, { "EclipseLM", 12, 3 }, { "SportsSedan", 10, 1 } } do
	local id, count, asleep = table.unpack(case, 1, 3)
	local long, wide = Geo[id].length, Geo[id].width
	local rng, racers = Engine.Random(7), {}
	for i = 1, count do
		local s, side = Track.slot(i, long)
		racers[i] = if i == asleep
			then { s = s, side = side, speed = 0 } -- somebody who never sets off
			else Driver.new(Stats.effective(id, {}), 0.95 - 0.15 * (i - 1) / (count - 1), s, side, rng)
	end
	local time, touching, samples, finished, changes, order, worst = 0, 0, 0, {}, 0, nil, math.huge
	while time < 400 do
		time += 0.1
		local left = 0
		for i, r in racers do
			if i ~= asleep then
				Driver.step(r, racers, nil, finished[i] ~= nil, 0.1)
				if r.s >= 3 * Track.Length and not finished[i] then
					finished[i] = time
				end
				left += if finished[i] then 0 else 1
			end
		end
		if left == 0 then
			break
		end
		for i, a in racers do
			for k = i + 1, #racers do
				local b = racers[k]
				local along, beside = math.abs(Track.gap(a.s, b.s)) - long, math.abs(a.side - b.side) - wide
				samples += 1
				touching += if along < 0 and beside < 0 then 1 else 0
				worst = if along < 0 and beside < 0 then math.min(worst, math.max(along, beside)) else worst
			end
		end
		local now = {}
		for i in racers do
			now[i] = i
		end
		table.sort(now, function(a, b)
			return racers[a].s > racers[b].s
		end)
		if order and time > 20 then
			for i in now do
				changes += if now[i] ~= order[i] then 1 else 0
			end
		end
		order = now
	end
	local times = {}
	for i = 1, count do
		table.insert(times, if finished[i] then string.format("%.0f", finished[i]) else "-")
	end
	print(
		string.format(
			"%-10s x%-2d %s | touching %.2f%% of pairs, deepest %.1f studs | %d changes",
			id,
			count,
			table.concat(times, " "),
			touching / samples * 100,
			if worst == math.huge then 0 else -worst,
			changes // 2
		)
	)
end
