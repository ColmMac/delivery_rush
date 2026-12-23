--[[ lune run tests/world : data, jobs, pay, traffic, handling and pacing checks ]]
local Engine = require("./engine")
local fs = require("@lune/fs")
local process = require("@lune/process")
local passed, failed = 0, 0
local function check(name, ok, info)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print(`  {if ok then "ok  " else "FAIL"} {name}  {if ok then "" else tostring(info or "")}`)
end
Engine.loadPlace("build/DeliveryRush.rbxl", true)
local env = Engine.environment({})
local service, raw = Engine.service, Engine.raw
local Shared, Server = service("ReplicatedStorage").Shared, service("ServerScriptService").Server
local R = function(n)
	return env.require(Shared[n])
end
local City, Net, Config, Vehicles, Stats, Dyn, Geo, Paths = R("CityData"), R("RoadNetwork"), R("DeliveryConfig"), R("VehicleConfig"), R("VehicleStats"), R("VehicleDynamics"), R("VehicleGeometry"), R("TrafficPaths")
local Jobs = env.require(Server.JobGenerator)

-- `town` and `cars` run one half each, so tools/check.sh can run them side by side
local half = process.args[1]
if half ~= "cars" then
print("map")
local bad = 0
for _, a in City.Locations do
	for _, b in City.Locations do
		local _, d = Net.route(a.x, a.z, b.x, b.z)
		if d ~= d or d == math.huge or d < math.abs(a.x - b.x) + math.abs(a.z - b.z) - Net.snap(a.x, a.z).off - Net.snap(b.x, b.z).off - 1 then
			bad += 1
		end
	end
end
check(`all {#City.Locations} locations reachable from each other`, bad == 0, bad)
local broken = 0
for i, a in City.Locations do
	local b = City.Locations[(i * 37) % #City.Locations + 1]
	local points, length = Net.route(a.x, a.z, b.x, b.z)
	local walked = 0
	for k = 2, #points do
		local dx, dz = math.abs(points[k].x - points[k - 1].x), math.abs(points[k].z - points[k - 1].z)
		walked += dx + dz
		if math.min(dx, dz) > 0.5 then
			broken += 1 -- a leg that is not along a road
		end
	end
	if math.abs(walked - length) > 2 or math.abs(length - Net.distance(a.x, a.z, b.x, b.z)) > 0.01 then
		broken += 1
	end
end
check("routes follow roads and match their stated length", broken == 0, broken)
-- nothing solid may stand where cars must stop or drive
local solids = {}
for _, group in service("Workspace").City:GetChildren() do
	if raw[group].class == "Model" and group.Name ~= "Ground" then
		for _, p in group:GetDescendants() do
			if p:IsA("BasePart") and p.CanCollide then
				table.insert(solids, { p.CFrame.Position, p.Size.Magnitude / 2, p })
			end
		end
	end
end
local blocked = {}
for _, l in City.Locations do
	for _, s in solids do
		local d = math.sqrt((s[1].X - l.x) ^ 2 + (s[1].Z - l.z) ^ 2)
		if d < math.min(s[2], 3) + 6 and s[1].Y < 8 then
			table.insert(blocked, `{l.name} by {s[3]:GetFullName()}`)
		end
	end
end
check("no solid prop in any stopping zone", #blocked == 0, blocked[1])
local onRoad = {}
for _, s in solids do
	local snap = Net.snap(s[1].X, s[1].Z)
	if snap.off + 1 < 19 and s[1].Y < 10 then
		table.insert(onRoad, s[3]:GetFullName() .. ` {s[1]}`)
	end
end
check("no solid prop on any road", #onRoad == 0, onRoad[1])
for _, l in City.Locations do
	assert(Engine.groundY(l.x, l.z) > -0.01 and Engine.groundY(l.x, l.z) < 0.1, l.name)
end
check("every stop is on tarmac", true)

print("traffic")
local jumps, off = 0, 0
for _, loop in Paths.Loops do
	local px, pz = Paths.at(loop, -1)
	for s = 0, loop.length, 1 do
		local x, z, h = Paths.at(loop, s)
		if math.abs(math.sqrt((x - px) ^ 2 + (z - pz) ^ 2) - 1) > 0.05 or (s > 0 and (x - px) * -math.sin(h) + (z - pz) * -math.cos(h) < 0.9) then
			jumps += 1
		end
		if Net.snap(x, z).off > 17 then
			off += 1
		end
		px, pz = x, z
	end
end
check(`{#Paths.Loops} loops smooth, facing forwards and on the road`, #Paths.Loops >= 5 and jumps == 0 and off == 0, `{jumps} jumps, {off} off`)

local Signals = R("TrafficSignals")
local HYPER = 12 * Signals.Period -- every loop repeats within this
local tracks = {}
local jumped, steps, fastest = 0, 0, 0
for _, loop in Paths.Loops do
	for index = 1, loop.plan.cars do
		local track, last = {}, Paths.progress(loop, index, 0)
		for k = 0, HYPER * 4 - 1 do
			local t = k / 4
			local s, v = Paths.progress(loop, index, t)
			local x, z, h = Paths.at(loop, s)
			track[k] = { x - math.sin(h) * 4.4, z - math.cos(h) * 4.4, x + math.sin(h) * 4.4, z + math.cos(h) * 4.4 }
			fastest = math.max(fastest, v)
			local moved = (s - last) % loop.length
			steps = math.max(steps, moved)
			for _, stop in loop.stops do
				-- crossed the line between two samples while the light was red
				local gap = (stop.s + 6 - last) % loop.length
				if gap > 0 and gap <= moved and Signals.state(stop.axis, t - 0.25) == "Red" and Signals.state(stop.axis, t) == "Red" then
					jumped += 1
				end
			end
			last = s
		end
		table.insert(tracks, track)
	end
end
local clashes = 0
for i, a in tracks do
	for j = i + 1, #tracks do
		local b = tracks[j]
		for k = 0, HYPER * 4 - 1 do
			local p, q = a[k], b[k]
			if (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 < 64 or (p[1] - q[3]) ^ 2 + (p[2] - q[4]) ^ 2 < 64 or (p[3] - q[1]) ^ 2 + (p[4] - q[2]) ^ 2 < 64 or (p[3] - q[3]) ^ 2 + (p[4] - q[4]) ^ 2 < 64 then
				clashes += 1
			end
		end
	end
end
check(`{#tracks} cars never overlap in a full {HYPER} s cycle`, clashes == 0 and #tracks >= 24, clashes)
check(string.format("nobody jumps a red light or teleports (top %.0f studs/s)", fastest), jumped == 0 and steps < 12, `{jumped} jumped, step {steps}`)
check("lights never show green both ways", (function()
	for t = 0, Signals.Period, 0.1 do
		if Signals.state("NS", t) ~= "Red" and Signals.state("EW", t) ~= "Red" then
			return false
		end
	end
	return true
end)())

local Walk, Day = R("WalkPaths"), R("DayCycle")
local strays, leaps = 0, 0
for _, loop in Walk.Loops do
	local px, pz = Walk.at(loop, -1)
	for s = 0, loop.length do
		local x, z, h, ix, iz = Walk.at(loop, s)
		if Net.snap(x, z).off < 24 or Engine.groundY(x, z) < 0.5 or Engine.groundY(x, z) > 0.8 then
			strays += 1
		end
		if (x - px) ^ 2 + (z - pz) ^ 2 > 2.1 or math.abs(ix) + math.abs(iz) ~= 1 then
			leaps += 1
		end
		px, pz = x, z
	end
end
check(`{#Walk.Loops} pavement walks stay on the pavement`, #Walk.Loops >= 25 and strays == 0 and leaps == 0, `{strays} strays, {leaps} leaps`)
local smooth, brightest, darkest = true, 1, 0
for t = 0, Day.Length do
	local change = (Day.hour(t + 1) - Day.hour(t)) % 24
	smooth = smooth and change > 0 and change < 0.08
	local dark = Day.darkness(Day.hour(t))
	brightest, darkest = math.min(brightest, dark), math.max(darkest, dark)
end
check("days run smoothly from light to dark and back", smooth and brightest == 0 and darkest == 1)

print("sights and customers")
local hidden = {}
for _, sight in R("SightConfig").List do
	-- some stretch of road must pass inside the radius
	local reachable = false
	for a = 0, 2 * math.pi, 0.1 do
		for r = 0, sight.radius - 8, 6 do
			if Net.snap(sight.x + math.cos(a) * r, sight.z + math.sin(a) * r).off < 8 then
				reachable = true
			end
		end
	end
	if not reachable then
		table.insert(hidden, sight.id)
	end
end
check(`all {#R("SightConfig").List} landmarks can be found from the road`, #hidden == 0, table.concat(hidden, ", "))
local People = R("Customers")
local named = {}
for _, l in City.Locations do
	named[People.name(l)] = true
	assert(People.name(l) == People.name(l))
end
local moods = 0
for _, m in { "Golden", "Fast", "OnTime", "Late", "Damaged" } do
	moods += if #People.line(m, 0) > 0 and #People.line(m, 0.9999) > 0 and #People.line(m, 1) > 0 then 1 else 0
end
check("every address has a customer with something to say", next(named) ~= nil and moods == 5 and People.mood({ onTime = false, timeLeft = -3, timeLimit = 40 }) == 2)

print("city sprint")
local Sprint = R("SprintConfig")
local shortest, longest, routes, clean = math.huge, 0, {}, true
for week = 2900, 3100 do
	local course = Sprint.course(week)
	shortest, longest = math.min(shortest, course.length), math.max(longest, course.length)
	local name = ""
	for i, p in course.points do
		name ..= `{p.x},{p.z};`
		clean = clean and Net.snap(p.x, p.z).off < 1
		local before = course.points[i - 1]
		if before then
			local gap = Net.distance(before.x, before.z, p.x, p.z)
			clean = clean and gap >= Sprint.LegMin and gap <= Sprint.LegMax
		end
	end
	clean = clean and #course.points == Sprint.Checkpoints
	routes[name] = true
end
local distinct = 0
for _ in routes do
	distinct += 1
end
check("200 weeks of routes stay on the roads", clean, string.format("%d to %d studs", shortest, longest))
check("and hardly ever repeat", distinct > 195, distinct)
check("medal times get stricter", Sprint.goal(2900, 3, 100) < Sprint.goal(2900, 2, 100) and Sprint.medalFor(2900, Sprint.goal(2900, 3, 100), 100) == 3 and Sprint.medalFor(2900, 1e5, 100) == 0)

print("sounds")
local missing = {}
for name, def in R("SoundConfig") do
	if def.id == 0 and def.fallback ~= "" and not def.fallback:find("^rbxasset://sounds/") then
		table.insert(missing, name)
	end
end
check("sounds without an uploaded id only fall back to bundled files", #missing == 0, table.concat(missing, ", "))
local used = {}
for _, folder in { "src/client", "src/client/UI", "src/client/World", "src/client/Drive" } do
	for _, file in fs.readDir(folder) do
		if file:find("%.luau$") then
			for name in fs.readFile(`{folder}/{file}`):gmatch('Audio%.%a+%("(%a+)"') do
				if not R("SoundConfig")[name] then
					table.insert(used, name)
				end
			end
		end
	end
end
check("every sound the client plays is defined", #used == 0, table.concat(used, ", "))

print("jobs")
local rng = Engine.Random(5)
local tally, problems, twists = {}, {}, {}
for i = 1, 700 do
	local level = i % 30 + 1
	local offers = Jobs.offers(rng, rng:NextInteger(-740, 740), rng:NextInteger(-740, 740), level, i % 5 + 1, if i % 4 == 0 then 4 else nil)
	local seen = {}
	if offers[1].type ~= "Standard" then
		table.insert(problems, "first offer not standard")
	end
	for _, job in offers do
		local t = Config.Types[job.type]
		tally[job.type] = (tally[job.type] or 0) + 1
		local twist = job.modifier and Config.Modifiers[job.modifier]
		if twist then
			twists[job.modifier] = (twists[job.modifier] or 0) + 1
		end
		if (twist and (level < twist.minLevel or job.bonus <= 0)) or (not twist and job.bonus ~= 0) then
			table.insert(problems, "bad modifier")
		end
		if level < t.minLevel then
			table.insert(problems, job.type .. " below its level")
		end
		if job.payment < 80 or job.payment > 3000 or job.timeLimit < 15 or job.timeLimit > 220 then
			table.insert(problems, `{job.type} pay {job.payment} time {job.timeLimit}`)
		end
		for _, id in { job.pickup, table.unpack(job.dropoffs) } do
			if seen[id] then
				table.insert(problems, "location reused within a set of offers")
			end
			seen[id] = true
		end
	end
end
check("2000+ random jobs valid", #problems == 0, problems[1])
local all = true
for _, id in Config.Order do
	all = all and tally[id] ~= nil
end
check("every delivery type appears", all)
for _, id in Config.ModifierOrder do
	all = all and twists[id] ~= nil
end
check("every offer twist appears, golden the rarest", all and twists.Golden < twists.Hurry, twists.Golden)
local worst, slowest = 0, 0
for _ = 1, 200 do
	local first = Jobs.offers(rng, City.Points.player.x, City.Points.player.z, 1, 1, nil, true)[1]
	worst = math.max(worst, first.distance + first.pickupDistance)
	slowest = math.max(slowest, (first.distance / (Vehicles.ById.Hatchback.topSpeed * 0.45)) / first.timeLimit)
end
check("a beginner's first job is short and generous", worst < 1100 and slowest < 0.75, `{worst} studs, {slowest}`)
local sample = Jobs.create(Engine.Random(1), 0, 0, 10, 3, "Express", {}, {})
sample.modifier, sample.bonus = "Golden", 300
local paid, rising = -1, true
for left = 0, 1, 0.05 do
	local total = Jobs.payout(sample, { vehicle = Vehicles.ById.Hatchback, timeLeft = left * sample.timeLimit, streak = 0 }).total
	rising = rising and total >= paid and (left > 0.75 or total > paid)
	paid = total
end
check("the faster the delivery, the better the pay", rising)
local neat = Jobs.payout(sample, { vehicle = Vehicles.ById.Hatchback, timeLeft = 5, streak = 0, parking = 1 }).total - Jobs.payout(sample, { vehicle = Vehicles.ById.Hatchback, timeLeft = 5, streak = 0 }).total
check("perfect parking pays", neat == math.floor(sample.payment * Config.PerfectBonus + 0.5), neat)
local golden = Jobs.payout(sample, { vehicle = Vehicles.ById.Hatchback, timeLeft = -1, streak = 0 })
check("a twist gets its own receipt line", golden.lines[2].label == "Golden order" and golden.lines[2].amount == 300)

end
if half ~= "town" then
local rng = Engine.Random(5)
print("handling")
local Vector3, CFrame = Engine.roblox.Vector3, Engine.roblox.CFrame
do
	-- a driver's weight tilts a parked car by a fraction of a degree; that must not push it along the road
	local v, g = Vehicles.ById.Hatchback, Geo.Hatchback
	local rest, mounts, contacts = g.wheel + 0.6, {}, {}
	for _, z in g.axles do
		for _, side in { -1, 1 } do
			table.insert(mounts, Vector3.new(side * g.track / 2, rest - 2.5, z))
			table.insert(contacts, { distance = rest, normal = Vector3.new(0, 1, 0) })
		end
	end
	local tilted = CFrame.new(0, 2.5, 0) * CFrame.Angles(math.rad(0.3), 0, math.rad(0.5))
	local still = Vector3.new(0, 0, 0)
	local force = Dyn.step(v, g.axles[2] - g.axles[1], mounts, rest, { cframe = tilted, velocity = still, angularVelocity = still, mass = 450, inertia = Vector3.new(7000, 8000, 2000) }, { throttle = 0, steer = 0, handbrake = false }, contacts, Dyn.newState(), 1 / 120)
	local sideways = math.sqrt(force.X ^ 2 + force.Z ^ 2) / 450
	check("a parked car does not creep", sideways < 0.05, string.format("%.3f studs/s2", sideways))
end
for _, v in Vehicles.List do
	local g = Geo[v.id]
	for _, fps in { 60, 30, 20 } do
		local stats = Stats.effective(v.id, { Engine = 5, Tyres = 5, Brakes = 5, Nitro = 5 })
		local dt = 1 / fps
		local size = Vector3.new(g.width - 0.2, math.min(g.bodyTop, g.clearance + 3) - g.clearance, g.length - 0.4)
		local cy, cz = g.clearance + size.Y / 2, (g.front + g.back) / 2
		local mass = size.X * size.Y * size.Z * 1.6
		local I = Vector3.new(size.Y ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Y ^ 2) * (mass / 12)
		local cf, vel, ang = CFrame.new(0, cy + 1, 0), Vector3.zero, Vector3.zero
		local rest = g.wheel + 0.6
		local mounts = {}
		for _, z in g.axles do
			for _, s in { -1, 1 } do
				table.insert(mounts, Vector3.new(s * g.track / 2, rest - cy, z - cz))
			end
		end
		local state = Dyn.newState()
		local tilt, tele = 0, nil
		local function sim(seconds, input, ground)
			for _ = 1, seconds * fps do
				local contacts = {}
				local up = cf.UpVector
				for i, m in mounts do
					local o = cf * m
					local h = if ground then ground(o) else 0
					local d = (o.Y - h) / math.max(up.Y, 0.05)
					if d < rest + Dyn.RayTravel and up.Y > 0 then
						contacts[i] = { distance = math.max(d, 0), normal = Vector3.yAxis }
					end
				end
				local f, t
				f, t, tele = Dyn.step(stats, g.axles[2] - g.axles[1], mounts, rest, { cframe = cf, velocity = vel, angularVelocity = ang, mass = mass, inertia = I }, input, contacts, state, dt)
				for _ = 1, 240 / fps do
					local h = 1 / 240
					vel += (f / mass + Vector3.new(0, -196.2, 0)) * h
					local tl, wl = cf:VectorToObjectSpace(t), cf:VectorToObjectSpace(ang)
					ang = cf:VectorToWorldSpace(wl + Vector3.new(tl.X / I.X, tl.Y / I.Y, tl.Z / I.Z) * h)
					local a = ang.Magnitude * h
					cf = (if a > 1e-9 then CFrame.fromAxisAngle(ang.Unit, a) * cf.Rotation else cf.Rotation) + (cf.Position + vel * h)
				end
				tilt = math.max(tilt, 1 - cf.UpVector.Y)
			end
		end
		local idle = { throttle = 0, steer = 0, handbrake = false }
		sim(2, idle)
		local height = cf.Y - cy
		local t60 = 0
		while tele.forwardSpeed < 60 and t60 < 8 do
			sim(0.1, { throttle = 1, steer = 0, handbrake = false })
			t60 += 0.1
		end
		sim(9, { throttle = 1, steer = 0, handbrake = false })
		local top = tele.forwardSpeed
		-- flat-out slalom, handbrake turn, kerbs and an emergency stop
		for k = 1, 6 do
			sim(0.5, { throttle = 1, steer = if k % 2 == 0 then 1 else -1, handbrake = false })
		end
		sim(1, { throttle = 0, steer = 1, handbrake = true })
		sim(3, { throttle = 1, steer = 0.3, handbrake = false }, function(o)
			return if math.floor(o.X / 40) % 2 == 0 then 0.6 else 0
		end)
		local stop = 0
		while tele.forwardSpeed > 3 and stop < 6 do
			sim(1 / fps, { throttle = -1, steer = 0, handbrake = false })
			stop += dt
		end
		sim(2, idle)
		local drift = vel.Magnitude
		check(string.format("%-10s %dfps  0-60 %.1fs  top %.0f  max tilt %.0f deg  height %+.2f", v.id, fps, t60, top, math.deg(math.acos(1 - tilt)), height),
			math.abs(height) < 0.2 and top > stats.topSpeed * 0.85 and top <= stats.topSpeed * 1.02 and tilt < 0.12 and drift < 0.5, `drift {vel} spin {ang} up {cf.UpVector} speed {tele.forwardSpeed}`)
	end
end

print("pacing (average player: 62% of top speed, 25 s between jobs, 85% on time, two rounds of upgrades per car)")
local Progression = R("Progression")
local cash, xp, minutes, deliveries, streak, owned = 500, 0, 0, 0, 0, 1
local x, z = City.Points.hq.x, City.Points.hq.z
local ladder, bought = {}, 0
for i, id in { "Hatchback", "DeliveryVan", "SportsSedan", "Performance", "Supercar", "Aurora" } do
	ladder[i] = Vehicles.ById[id]
end
local reached = {}
while owned < 6 and deliveries < 3000 do
	local level = Progression.fromXP(xp)
	local offers = Jobs.offers(rng, x, z, level, ladder[owned].tier)
	table.sort(offers, function(a, b)
		return a.payment / (a.distance + a.pickupDistance) > b.payment / (b.distance + b.pickupDistance)
	end)
	local job = offers[rng:NextInteger(1, 2)]
	local car = ladder[owned]
	local onTime = rng:NextNumber() < 0.85
	local pay = Jobs.payout(job, { vehicle = car, timeLeft = if onTime then job.timeLimit * 0.25 else -5, streak = streak, integrity = if job.type == "Fragile" then 0.8 else nil })
	cash += pay.total
	xp += if onTime then job.xp else job.xp // 2
	streak = if onTime then streak + 1 else 0
	deliveries += 1
	minutes += (25 + (job.distance + job.pickupDistance) / (car.topSpeed * 0.62)) / 60
	local last = Net.LocationById[job.dropoffs[#job.dropoffs]]
	x, z = last.x, last.z
	-- tune the current car to level 2 before saving for the next one
	while bought < 8 do
		local cost = Stats.upgradeCost(car.id, bought // 4)
		if cash < cost then
			break
		end
		cash -= cost
		bought += 1
	end
	local nextCar = ladder[owned + 1]
	if bought == 8 and cash >= nextCar.price and level >= (nextCar.level or 1) then
		bought = 0
		cash -= nextCar.price
		owned += 1
		reached[owned] = minutes
		print(string.format("  %-11s after %3d deliveries, %3.0f min, level %d", nextCar.name, deliveries, minutes, level))
	end
end
check("first new car within 30 min, last one after 2-5 h of driving", reached[2] and reached[2] < 30 and reached[5] and reached[5] > 120 and reached[5] < 300, reached[5])
check("the dearest car is a long-term goal, not an endless one", reached[6] and reached[6] < 720, reached[6])
end
print(`\n{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
