--[[ lune run tests/world [map|handling|jobs] : data, jobs, pay, traffic, handling and pacing checks.
	The three parts do not depend on each other, so tools/check.sh runs them side by side. ]]
local Engine = require("./engine")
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
local only = process.args[1]
local function part(name)
	return only == nil or only == name
end
Engine.loadPlace("build/DeliveryRush.rbxl", part("map"))
local env = Engine.environment({})
local service, raw = Engine.service, Engine.raw
local Shared, Server = service("ReplicatedStorage").Shared, service("ServerScriptService").Server
local R = function(n)
	return env.require(Shared[n])
end
local City, Net, Config, Vehicles, Stats, Dyn, Geo, Paths = R("CityData"), R("RoadNetwork"), R("DeliveryConfig"), R("VehicleConfig"), R("VehicleStats"), R("VehicleDynamics"), R("VehicleGeometry"), R("TrafficPaths")
local Jobs = env.require(Server.JobGenerator)

if part("map") then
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
	-- the in-game map is drawn from these rectangles, so they must agree with the roads
	local covered, stray = 0, 0
	local function inside(b, x, z, margin)
		return math.abs(x - b.x) <= b.w / 2 + margin and math.abs(z - b.z) <= b.d / 2 + margin
	end
	for _, e in City.Edges do
		local a, b = City.Nodes[e[1]], City.Nodes[e[2]]
		for t = 0, 1, 0.1 do
			for _, block in City.Blocks do
				if inside(block, a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t, 15) then
					covered += 1
				end
			end
		end
	end
	for _, building in City.Buildings do
		local home = false
		for _, block in City.Blocks do
			home = home or inside(block, building.x, building.z, -math.max(building.w, building.d) / 2)
		end
		if not home then
			stray += 1
		end
	end
	check(`map: no block covers a road, all {#City.Buildings} buildings sit inside a block`, covered == 0 and stray == 0 and #City.Streets == #City.Lines, `{covered} covered, {stray} stray`)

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
end

if part("handling") then
	print("handling")
	local Vector3, CFrame = Engine.roblox.Vector3, Engine.roblox.CFrame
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
end

if part("jobs") then
	print("jobs")
	local rng = Engine.Random(5)
	local tally, problems = {}, {}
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

	print("pacing (average player: 62% of top speed, 25 s between jobs, 85% on time, two rounds of upgrades per car)")
	local Progression = R("Progression")
	local cash, xp, minutes, deliveries, streak, owned = 500, 0, 0, 0, 0, 1
	local x, z = City.Points.hq.x, City.Points.hq.z
	local ladder, bought = {}, 0
	for i = 1, 5 do
		ladder[i] = Vehicles.List[i]
	end
	local reached = {}
	while owned < 5 and deliveries < 2000 do
		local level = Progression.fromXP(xp)
		local offers = Jobs.offers(rng, x, z, level, owned)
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
		if bought == 8 and cash >= nextCar.price then
			bought = 0
			cash -= nextCar.price
			owned += 1
			reached[owned] = minutes
			print(string.format("  %-11s after %3d deliveries, %3.0f min, level %d", nextCar.name, deliveries, minutes, level))
		end
	end
	check("first new car within 30 min, last one after 2-5 h of driving", reached[2] and reached[2] < 30 and reached[5] and reached[5] > 120 and reached[5] < 300, reached[5])
end

print(`\n{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
