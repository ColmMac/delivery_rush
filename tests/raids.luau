--[[ lune run tests/raids : how raider chases go for different drivers, and whether next minute deliveries fit the car
	The player is a point that follows the roads, so dozens of chases take seconds. The chase repeats the sums of
	RaidService.step; change both together. RAIDCFG="HitNear=0.4 Reload=5" tries other numbers. ]]
local process = require("@lune/process")
local Engine = require("./engine")
Engine.loadPlace("build/DeliveryRush.rbxl", false)
local env = Engine.environment({})
local Shared, Server = Engine.service("ReplicatedStorage").Shared, Engine.service("ServerScriptService").Server
local R = function(n)
	return env.require(Shared[n])
end
local Brain = env.require(Server.RaiderBrain)
local City, Net, Maps, Config, Plan, Stats, Vehicles =
	R("CityData"), R("RoadNetwork"), R("MapConfig"), R("EventConfig"), R("RoutePlan"), R("VehicleStats"), R("VehicleConfig")
local C = Config.Raid
for key, value in (process.env.RAIDCFG or ""):gmatch("(%a+)=([%d%.]+)") do
	C[key] = tonumber(value)
end
local passed, failed = 0, 0
local function check(name, ok, info)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print(`  {if ok then "ok  " else "FAIL"} {name}  {if ok then "" else tostring(info or "")}`)
end
local rng = Engine.Random(5)
local places = {}
for _, l in City.Locations do
	if Maps.at(l.x) == Maps.Home then
		table.insert(places, l)
	end
end
local ROLES = { "chase", "block", "side" }
local FROM = (C.SpawnDistance[1] + C.SpawnDistance[2]) / 2 -- studs away that they start here
local SIZE = { X = 7, Z = 15 }

-- `pace`: share of the top speed on straights, `corner`: studs/s through a turn, `boosts`: uses nitro when they get close
local shot, grabbed = 0, 0 -- how the parcels were lost
local function chase(pace, corner, boosts, top, gentle)
	local start = places[rng:NextInteger(1, #places)]
	local x, z, v, vx, vz = start.x, start.z, 0, 0, 0
	local route, i
	local function go()
		local to = places[rng:NextInteger(1, #places)]
		route, i = Net.route(x, z, to.x, to.z), 2
	end
	go()
	local raiders, joined, health, meter, hitAt, t, boost, dt = {}, 0, 1, 0, -9, 0, 0, 0.1
	local stuck = 0
	local function add()
		joined += 1
		local s = Net.snap(x + FROM, z)
		table.insert(raiders, Brain.new(s.x, s.z, 0, if joined % 2 == 0 then 1 else -1, ROLES[(joined - 1) % 3 + 1], joined))
	end
	add()
	if not gentle then
		add()
	end
	while t < (if gentle then C.FirstDuration else C.Duration) do
		t += dt
		if not gentle and joined == 2 and t > C.ReinforceAfter then
			add()
		end
		while i > #route or (route[i].x - x) ^ 2 + (route[i].z - z) ^ 2 < 4 do
			i += 1
			if i > #route then
				go()
			end
		end
		if boosts and (t - hitAt < 1 or meter > 0.4) and boost <= -10 then
			boost = 4
		end
		boost -= dt
		local want = top * pace * (if boost > 0 then 1.3 else 1)
		local px, pz, walked = x, z, 0
		for k = i, math.min(i + 5, #route - 1) do -- slow down in time for the next real corner
			local p, q = route[k], route[k + 1]
			walked += math.sqrt((p.x - px) ^ 2 + (p.z - pz) ^ 2)
			local ax, az, bx, bz = p.x - px, p.z - pz, q.x - p.x, q.z - p.z
			local straight = (ax * bx + az * bz) / math.max(1e-3, math.sqrt((ax * ax + az * az) * (bx * bx + bz * bz)))
			if straight < 0.8 then
				want = math.min(want, math.sqrt(corner ^ 2 + 90 * math.max(0, walked - 8)))
			end
			px, pz = p.x, p.z
		end
		v += math.clamp(want - v, -45 * dt, (if boost > 0 then 45 else 30) * dt)
		local body = Brain.body(SIZE, math.atan2(-vx, -vz))
		local fx, fz = -math.sin(body.heading), -math.cos(body.heading)
		local blocked = false
		for _, r in raiders do -- one that is in the way has to be steered round, which costs speed and a moment
			local ahead, right = (r.x - x) * fx + (r.z - z) * fz, (r.z - z) * fx - (r.x - x) * fz
			if ahead > 0 and ahead < body.long + 1 and math.abs(right) < body.wide - 1 then
				blocked = true
				if stuck < 1.2 then
					v = math.min(v, math.max(r.speed, 0) + 10)
				end
			end
		end
		stuck = if blocked then stuck + dt else math.max(0, stuck - dt * 0.5)
		local p = route[i]
		local len = math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2)
		vx, vz = (p.x - x) / len * v, (p.z - z) / len * v
		local moved = math.min(len, v * dt)
		x, z = x + (p.x - x) / len * moved, z + (p.z - z) / len * moved

		local beside = false
		for _, r in raiders do
			local gap = Brain.step(r, x, z, vx, vz, top, body, dt)
			beside = beside or Brain.beside(r, x, z, body, C.GrabReach)
			if Brain.shoot(r, x, z, gap, v < C.SlowSpeed, t - hitAt < C.HitPause, dt, rng) and r.hit then
				health -= (if gentle then C.FirstDamage else C.Damage)
				hitAt = t
			end
		end
		Brain.spread(raiders)
		Brain.regroup(raiders, rng)
		meter = Brain.grab(meter, beside, gentle, dt)
		if health < 0.001 or meter >= 1 then
			shot += if meter < 1 then 1 else 0
			grabbed += if meter >= 1 then 1 else 0
			return 0
		end
	end
	return health
end

print("raider chases")
-- pace, corner speed, nitro, then how many chases of 60 are lost (at least, at most): there has to be something at stake
local DRIVERS = {
	{ "a slow driver", 0.45, 26, false, 16, 46 },
	{ "an average driver", 0.7, 34, false, 3, 24 },
	{ "one who uses nitro", 0.7, 34, true, 1, 20 },
	{ "a good driver", 0.95, 45, true, 0, 7 },
	{ "a slow driver's first chase", 0.45, 26, false, 0, 0, true },
}
for _, driver in DRIVERS do
	for _, top in { 92, 130 } do
		local left, lost, worst, trials = 0, 0, 1, 60
		shot, grabbed = 0, 0
		for _ = 1, trials do
			local health = chase(driver[2], driver[3], driver[4], top, driver[7])
			left += health / trials
			lost += if health == 0 then 1 else 0
			worst = math.min(worst, health)
		end
		check(
			string.format(
				"%s (top %d): ends on %d%% health, %d%% at worst, loses %d of %d (%d shot, %d grabbed)",
				driver[1],
				top,
				left * 100,
				worst * 100,
				lost,
				trials,
				shot,
				grabbed
			),
			lost >= driver[5] and lost <= driver[6]
		)
	end
end
do -- parked: how long until the parcel is gone
	local slowest, quickest = 0, math.huge
	for _ = 1, 12 do
		local raiders, health, t, hitAt, meter = {}, 1, 0, -9, 0
		local body = Brain.body(SIZE, 0)
		while health > 0.001 and meter < 1 and t < C.Duration do
			t += 0.1
			if #raiders < math.min(C.Most, 2 + t // C.BackupAfter) then
				local i = #raiders + 1
				local s = Net.snap(FROM, 0)
				table.insert(raiders, Brain.new(s.x, s.z, 0, if i % 2 == 0 then 1 else -1, ROLES[i], i))
			end
			local beside = false
			for _, r in raiders do
				local gap = Brain.step(r, 0, -11, 0, 0, 92, body, 0.1)
				beside = beside or Brain.beside(r, 0, -11, body, C.GrabReach)
				if Brain.shoot(r, 0, -11, gap, true, t - hitAt < C.HitPause, 0.1, rng) and r.hit then
					hitAt = t
					health -= C.Damage
				end
			end
			Brain.spread(raiders)
			meter = Brain.grab(meter, beside, false, 0.1)
		end
		slowest, quickest = math.max(slowest, t), math.min(quickest, t)
	end
	check(string.format("sitting still loses it after %.0f to %.0f s", quickest, slowest), quickest > 6 and slowest < 25)
end

print("next minute deliveries")
do
	local goal, short, long, slowest, tried = Config.NextMinute.Drive, math.huge, 0, 0, 0
	for _, def in Vehicles.List do
		local stats = Stats.effective(def.id, nil)
		for _ = 1, 6 do
			local from = places[rng:NextInteger(1, #places)]
			local began = os.clock()
			local plan = Plan.find(rng, from.id, stats, goal)
			slowest = math.max(slowest, os.clock() - began)
			tried += 1
			short, long = math.min(short, if plan then plan.seconds else 0), math.max(long, if plan then plan.seconds else 999)
		end
	end
	check(string.format("about %d s away for every car: %.0f to %.0f s over %d trips", goal, short, long, tried), short > goal - 9 and long < goal + 6)
	check(string.format("found without a hitch (%.0f ms at worst)", slowest * 1000), slowest < 0.12)
end
print("the first chase")
do
	local stats, short, long, doors = Stats.effective("Hatchback", nil), math.huge, 0, 0
	for _, from in places do
		if from.kind == "Shop" or from.kind == "Restaurant" then
			local plan = Plan.find(rng, from.id, stats, C.FirstDrive, 1)
			short, long, doors = math.min(short, plan.seconds), math.max(long, plan.seconds), math.max(doors, #plan.stops)
		end
	end
	check(string.format("one door, %.0f to %.0f s away in the first car", short, long), doors == 1 and short > 40 and long < C.FirstDrive * 1.3)
end
print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
