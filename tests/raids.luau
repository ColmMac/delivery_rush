--[[ lune run tests/raids : how raider chases go for different drivers, and whether next minute deliveries fit the car
	The player is a point that follows the roads, so dozens of chases take seconds. The chase repeats the sums of
	RaidService.step; change both together. RAIDCFG="Damage=0.06 Reload=5" tries other numbers. ]]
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
local ROLES = { "chase", "side", "block" }

-- `pace`: share of the top speed on straights, `corner`: studs/s through a turn, `boosts`: uses nitro when they get close
local function chase(pace, corner, boosts, top, gentle)
	local start = places[rng:NextInteger(1, #places)]
	local x, z, v, vx, vz = start.x, start.z, 0, 0, 0
	local route, i
	local function go()
		local to = places[rng:NextInteger(1, #places)]
		route, i = Net.route(x, z, to.x, to.z), 2
	end
	go()
	local raiders, joined, health, hitAt, t, boost, dt = {}, 0, 1, 0, 0, 0, 0.1
	local function add()
		joined += 1
		local s = Net.snap(x + C.SpawnDistance, z)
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
		if boosts and t - hitAt < 1 and boost <= -10 then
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
		local p = route[i]
		local len = math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2)
		vx, vz = (p.x - x) / len * v, (p.z - z) / len * v
		local moved = math.min(len, v * dt)
		x, z = x + (p.x - x) / len * moved, z + (p.z - z) / len * moved

		for _, r in raiders do
			local gap = Brain.step(r, x, z, vx, vz, top, dt)
			if Brain.shoot(r, x, z, gap, v < C.SlowSpeed, dt, rng) and r.hit then
				health -= C.Damage * (if gentle then C.FirstDamage else 1)
				hitAt = t
			end
		end
		if t - hitAt > C.MendAfter then
			health = math.min(1, health + C.Mend * dt)
		end
		if health < 0.001 then
			return 0
		end
	end
	return health
end

print("raider chases")
-- pace, corner speed, nitro, then the health to expect on average (at least, at most) and the most chases lost of 24
local DRIVERS = {
	{ "a slow driver", 0.45, 26, false, 0.12, 0.5, 6 },
	{ "an average driver", 0.7, 34, false, 0.5, 0.85, 1 },
	{ "one who uses nitro", 0.7, 34, true, 0.5, 0.88, 1 },
	{ "a good driver", 0.95, 45, true, 0.75, 0.98, 0 },
	{ "a slow driver's first chase", 0.45, 26, false, 0.85, 1, 0, true },
}
for _, driver in DRIVERS do
	for _, top in { 92, 130 } do
		local left, lost, worst, trials = 0, 0, 1, 24
		for _ = 1, trials do
			local health = chase(driver[2], driver[3], driver[4], top, driver[8])
			left += health / trials
			lost += if health == 0 then 1 else 0
			worst = math.min(worst, health)
		end
		check(
			string.format("%s (top %d): ends on %d%% health, %d%% at worst, loses %d of %d", driver[1], top, left * 100, worst * 100, lost, trials),
			left >= driver[5] and left <= driver[6] and lost <= driver[7]
		)
	end
end
do -- parked: how long until the parcel is gone
	local slowest, quickest = 0, math.huge
	for _ = 1, 12 do
		local raiders, health, t = {}, 1, 0
		while health > 0.001 and t < C.Duration do
			t += 0.1
			if #raiders < math.min(C.Most, 2 + t // C.BackupAfter) then
				local i = #raiders + 1
				local s = Net.snap(C.SpawnDistance, 0)
				table.insert(raiders, Brain.new(s.x, s.z, 0, if i % 2 == 0 then 1 else -1, ROLES[i], i))
			end
			for _, r in raiders do
				if Brain.shoot(r, 0, -11, Brain.step(r, 0, -11, 0, 0, 92, 0.1), true, 0.1, rng) and r.hit then
					health -= C.Damage
				end
			end
		end
		slowest, quickest = math.max(slowest, t), math.min(quickest, t)
	end
	check(string.format("sitting still loses it after %.0f to %.0f s", quickest, slowest), quickest > 15 and slowest < 35)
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
print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
