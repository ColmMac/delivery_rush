--[[ lune run tests/world : data, jobs, pay, traffic, handling and pacing checks
	Driving every car takes minutes, so it can be shared out: "world 1/6" ... "world 6/6" in parallel.
	The job checks are shared the same way; the map and pacing checks belong to the first, third and last parts. ]]
local Engine = require("./engine")
local process = require("@lune/process")
local part, parts = (process.args[1] or "1/1"):match("^(%d+)/(%d+)$")
part, parts = tonumber(part), tonumber(parts)
local passed, failed = 0, 0
local function check(name, ok, info)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print(`  {if ok then "ok  " else "FAIL"} {name}  {if ok then "" else tostring(info or "")}`)
end
Engine.loadPlace("build/DeliveryRush.rbxl", part == 1) -- only the map checks look at the scenery, and it is slow to load
local env = Engine.environment({})
local service, raw = Engine.service, Engine.raw
local Shared, Server = service("ReplicatedStorage").Shared, service("ServerScriptService").Server
local R = function(n)
	return env.require(Shared[n])
end
local City, Net, Config, Vehicles, Stats, Dyn, Geo, Paths =
	R("CityData"), R("RoadNetwork"), R("DeliveryConfig"), R("VehicleConfig"), R("VehicleStats"), R("VehicleDynamics"), R("VehicleGeometry"), R("TrafficPaths")
local Jobs = env.require(Server.JobGenerator)
local Maps = R("MapConfig")

if part == 1 then
	print("map")
	local bad = 0
	for i, a in City.Locations do
		for k = i, #City.Locations do -- the way back is the same length: checked below for a few
			local b = City.Locations[k]
			if Maps.at(a.x) ~= Maps.at(b.x) then
				continue
			end
			local _, d = Net.route(a.x, a.z, b.x, b.z)
			if d ~= d or d == math.huge or d < math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) - Net.snap(a.x, a.z).off - Net.snap(b.x, b.z).off - 1 then
				bad += 1
			end
		end
	end
	for i = 2, #City.Locations, 7 do
		if Maps.at(City.Locations[i].x) ~= Maps.Home then
			continue
		end
		local a, b = City.Locations[1], City.Locations[i]
		if math.abs(Net.distance(a.x, a.z, b.x, b.z) - Net.distance(b.x, b.z, a.x, a.z)) > 0.01 then
			bad += 1
		end
	end
	check(`all {#City.Locations} locations reachable from each other on their map`, bad == 0, bad)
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
		if snap.off + 2 < snap.half and s[1].Y < 10 then
			table.insert(onRoad, s[3]:GetFullName() .. ` {s[1]}`)
		end
	end
	check("no solid prop on any road", #onRoad == 0, onRoad[1])
	-- the race track is a loop of its own, with room to slide wide
	local track, onTrack, gaps = City.Track.points, {}, 0
	for i, p in track do
		local q = track[i % #track + 1]
		local dx, dz = q.x - p.x, q.z - p.z
		local len2 = dx * dx + dz * dz
		for _, s in solids do
			local t = math.clamp(((s[1].X - p.x) * dx + (s[1].Z - p.z) * dz) / len2, 0, 1)
			if math.sqrt((s[1].X - p.x - dx * t) ^ 2 + (s[1].Z - p.z - dz * t) ^ 2) < City.Track.half + 1 and s[1].Y < 10 then
				table.insert(onTrack, s[3]:GetFullName() .. ` {s[1]}`)
			end
		end
		for k = 0, 1, 0.1 do
			if Engine.groundY(p.x + dx * k, p.z + dz * k) < -0.1 then
				gaps += 1
			end
		end
	end
	check("race track is paved all round and clear", #onTrack == 0 and gaps == 0, `{gaps} gaps {onTrack[1]}`)
	-- the speedway is for racing: deliveries stay off the track, off its run-off and out of the middle
	local Lap = R("RaceTrack")
	local function onSpeedway(x, z, room)
		local inside, nearest = false, math.huge
		for i, p in track do
			local q = track[i % #track + 1]
			nearest = math.min(nearest, math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2))
			if (p.z > z) ~= (q.z > z) and x < (q.x - p.x) * (z - p.z) / (q.z - p.z) + p.x then
				inside = not inside
			end
		end
		return inside or nearest < room
	end
	local stray = {}
	for _, l in City.Locations do
		if onSpeedway(l.x, l.z, 60) then
			table.insert(stray, l.name)
		end
	end
	check("no delivery starts or ends at the speedway", #stray == 0, stray[1])
	for _, e in City.Edges do
		local a, b = City.Nodes[e[1]], City.Nodes[e[2]]
		for k = 0, 1, 0.05 do
			local x, z = a.x + (b.x - a.x) * k, a.z + (b.z - a.z) * k
			if onSpeedway(x, z, 40) then
				table.insert(stray, `{x}, {z}`)
			end
		end
	end
	check("and no way to one leads over it", #stray == 0, stray[1])
	-- walled in on both sides, but for the way in at the start line
	local cells = {}
	for _, s in solids do
		if s[1].Z < -1450 and s[1].Y - s[2] < 2 then
			for i = (s[1].X - s[2]) // 16, (s[1].X + s[2]) // 16 do
				for k = (s[1].Z - s[2]) // 16, (s[1].Z + s[2]) // 16 do
					local key = i * 10000 + k
					cells[key] = cells[key] or {}
					table.insert(cells[key], s[3])
				end
			end
		end
	end
	local function solid(x, z)
		for _, p in cells[x // 16 * 10000 + z // 16] or {} do
			local at, half = p.CFrame:PointToObjectSpace(Engine.roblox.Vector3.new(x, 2, z)), p.Size / 2
			if math.abs(at.X) <= half.X and math.abs(at.Y) <= half.Y and math.abs(at.Z) <= half.Z then
				return true
			end
		end
		return false
	end
	local open, widest = {}, 0
	for s = 0, Lap.Length, 6 do
		for _, side in { -1, 1 } do
			local off = Lap.Half
			local x, z = Lap.at(s, side * off)
			while off < 75 and not solid(x, z) do
				off += 0.8
				x, z = Lap.at(s, side * off)
			end
			if off >= 75 then
				x, z = Lap.at(s, 0)
				table.insert(open, { x = x, z = z, side = side })
				widest = math.max(widest, math.abs(x))
			end
		end
	end
	local elsewhere = 0
	for _, hole in open do
		elsewhere += if hole.side == 1 and math.abs(hole.x) < 36 and hole.z > -1561 then 0 else 1
	end
	check("the way in is open at the start line, and there is no other", #open >= 7 and elsewhere == 0, `{#open} open, {elsewhere} elsewhere, up to {widest}`)
	local lamps = service("Workspace").City
	check(
		"the starting lamps light from the drivers' left",
		lamps:FindFirstChild("StartLight1", true).Position.Z < lamps:FindFirstChild("StartLight5", true).Position.Z
	)
	local holes = {}
	for _, e in City.Edges do
		local a, b = City.Nodes[e[1]], City.Nodes[e[2]]
		for k = 0, 1, 0.05 do
			local x, z = a.x + (b.x - a.x) * k, a.z + (b.z - a.z) * k
			if Engine.groundY(x, z) < -0.1 or Engine.groundY(x, z) > 0.1 then
				table.insert(holes, `{x}, {z}: {Engine.groundY(x, z)}`)
			end
		end
	end
	check("every road is paved from end to end", #holes == 0, `{#holes} {holes[1]}`)
	for _, l in City.Locations do
		assert(Engine.groundY(l.x, l.z) > -0.1 and Engine.groundY(l.x, l.z) < 0.1, l.name)
	end
	check("every stop is on tarmac", true)

	print("traffic")
	local jumps, off, where = 0, 0, nil
	for _, loop in Paths.Loops do
		local px, pz = Paths.at(loop, -1)
		for s = 0, loop.length, 1 do
			local x, z, h = Paths.at(loop, s)
			if math.abs(math.sqrt((x - px) ^ 2 + (z - pz) ^ 2) - 1) > 0.06 or (s > 0 and (x - px) * -math.sin(h) + (z - pz) * -math.cos(h) < 0.9) then
				jumps += 1
			end
			local y = Engine.groundY(x, z)
			if y < -0.1 or y > 0.1 then
				where = `{x // 1}, {z // 1} at height {y}`
				off += 1
			end
			px, pz = x, z
		end
	end
	check(
		`{#Paths.Loops} loops smooth, facing forwards and on the road`,
		#Paths.Loops >= 5 and jumps == 0 and off == 0,
		`{jumps} jumps, {off} off, last at {where}`
	)
end
do
	print("jobs")
	local rng = Engine.Random(4 + part)
	local tally, problems = {}, {}
	for i = part, 700, parts do
		local level = i % 30 + 1
		local map = Maps.List[(i // parts) % 2 + 1]
		local offers = Jobs.offers(rng, map.crates.x + rng:NextInteger(-740, 740), rng:NextInteger(-740, 740), level, i % 5 + 1, if i % 4 == 0 then 4 else nil)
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
				if Maps.at(Net.LocationById[id].x) ~= map or job.mapPay ~= map.pay then
					table.insert(problems, `job on the wrong map: {id}`)
				end
			end
		end
	end
	local short = true
	for i = part, 200, parts do
		for _, job in Jobs.offers(rng, City.Points.player.x, City.Points.player.z, 1, 1, nil, true) do
			short = short and job.pickupDistance <= 520 and job.distance <= 800
		end
	end
	check("first jobs are short hops", short)
	check("random jobs valid (2000+ over all parts)", #problems == 0, problems[1])
	local all = true
	for _, id in Config.Order do
		all = all and tally[id] ~= nil
	end
	check("every delivery type appears", all)
end
print("handling")
local Vector3, CFrame = Engine.roblox.Vector3, Engine.roblox.CFrame
for index, v in Vehicles.List do
	if index % parts ~= part - 1 then
		continue
	end
	local g = Geo[v.id]
	for _, fps in { 60, 30, 20 } do
		local stats = Stats.effective(v.id, { Engine = 3, Gearbox = 3, Tyres = 3, Brakes = 3, Suspension = 3, Nitro = 3 })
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
				f, t, tele = Dyn.step(
					stats,
					g.axles[2] - g.axles[1],
					mounts,
					rest,
					{ cframe = cf, velocity = vel, angularVelocity = ang, mass = mass, inertia = I },
					input,
					contacts,
					state,
					dt
				)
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
		-- a tap or a slight turn grips; holding the wheel over, or the handbrake, starts a slide straight away
		sim(0.1, { throttle = 1, steer = 1, handbrake = false })
		sim(0.2, { throttle = 1, steer = 0, handbrake = false })
		local gripped = math.abs(tele.slideAngle) < math.rad(4)
		sim(0.6, { throttle = 1, steer = 0, handbrake = false })
		sim(1, { throttle = 1, steer = 0.5, handbrake = false })
		gripped = gripped and tele.drift == 0 and math.abs(tele.slideAngle) < math.rad(9)
		sim(1, { throttle = 1, steer = 0, handbrake = false })
		sim(0.5, { throttle = 1, steer = 1, handbrake = false })
		local slid = tele.drifting and math.abs(tele.slideAngle) > math.rad(12)
		sim(1, { throttle = 1, steer = 1, handbrake = false })
		slid = slid and tele.drifting
		sim(1.5, { throttle = 1, steer = 0, handbrake = false })
		sim(0.3, { throttle = 1, steer = 1, handbrake = true })
		local yanked = tele.drifting
		sim(1.5, { throttle = 1, steer = 0, handbrake = false })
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
		check(
			string.format("%-10s %dfps  0-60 %.1fs  top %.0f  max tilt %.0f deg  height %+.2f", v.id, fps, t60, top, math.deg(math.acos(1 - tilt)), height),
			math.abs(height) < 0.2
				and top > stats.topSpeed * 0.85
				and top <= stats.topSpeed * 1.02
				and tilt < 0.12
				and drift < 0.5
				and gripped
				and slid
				and yanked,
			`gripped {gripped} slid {slid} handbrake {yanked} drift {vel} spin {ang} up {cf.UpVector} speed {tele.forwardSpeed}`
		)
	end
end

if part == math.min(3, parts) then
	print("pacing (average player: 62% of top speed, 25 s between jobs, 85% on time, stage 1 of everything on each car)")
	local Progression = R("Progression")
	local rng = Engine.Random(5)
	-- Works through a list of cars and returns the minutes at which each was bought
	local function career(ladder)
		local cash, xp, minutes, deliveries, streak, owned, bought = 300, 0, 0, 0, 0, 1, 0
		local x, z = City.Points.hq.x, City.Points.hq.z
		local reached = {}
		while owned < #ladder and deliveries < 9000 do
			local car = ladder[owned]
			local level = Progression.fromXP(xp)
			local offers = Jobs.offers(rng, x, z, level, car.tier)
			table.sort(offers, function(a, b)
				return a.payment / (a.distance + a.pickupDistance) > b.payment / (b.distance + b.pickupDistance)
			end)
			local job = offers[rng:NextInteger(1, 2)]
			local onTime = rng:NextNumber() < 0.85
			local pay = Jobs.payout(job, {
				vehicle = car,
				timeLeft = if onTime then job.timeLimit * 0.25 else -5,
				streak = streak,
				integrity = if job.type == "Fragile" then 0.8 else nil,
			})
			cash += pay.total
			xp += if onTime then job.xp else job.xp // 2
			streak = if onTime then streak + 1 else 0
			deliveries += 1
			minutes += (25 + (job.distance + job.pickupDistance) / (car.topSpeed * 0.62)) / 60
			local last = Net.LocationById[job.dropoffs[#job.dropoffs]]
			x, z = last.x, last.z
			-- fit stage 1 of every part before saving for the next car
			while bought < #Stats.UpgradeOrder do
				local cost = Stats.upgradeCost(car.id, 1)
				if cash < cost then
					break
				end
				cash -= cost
				bought += 1
			end
			local nextCar = ladder[owned + 1]
			if bought == #Stats.UpgradeOrder and cash >= nextCar.price then
				bought = 0
				cash -= nextCar.price
				owned += 1
				reached[owned] = minutes
				print(string.format("  %-16s after %4d deliveries, %4.0f min, level %d", nextCar.name, deliveries, minutes, level))
			end
		end
		return reached
	end
	local classic, all = {}, {}
	for _, id in { "Hatchback", "DeliveryVan", "SportsSedan", "Performance", "Supercar" } do
		table.insert(classic, Vehicles.ById[id])
	end
	local rising = true
	for i, v in Vehicles.List do
		if not v.pass then
			rising = rising and (i == 1 or v.price > all[#all].price)
			table.insert(all, v)
		end
	end
	check(`{#Vehicles.List} cars, dearer as you go`, rising and #Vehicles.List >= 30)
	local reached = career(classic)
	check(
		"big steps on delivery pay alone: van within 30 min, Zenith after 4-12 h",
		reached[2] and reached[2] < 30 and reached[5] and reached[5] > 240 and reached[5] < 720,
		reached[5]
	)
end
if part == parts then
	-- playing out every purchase would take thousands of jobs, so sample each car's earnings instead
	print("full showroom, each car in turn, on Pinebrook delivery pay alone (tests/economy adds everything else)")
	local rng = Engine.Random(8)
	local total, first, wait, slowest = 0, nil, 0, ""
	local cash, level = 300, 1
	local car = nil
	for _, nextCar in Vehicles.List do
		if nextCar.pass then
			continue
		end
		if car then
			local earned, minutes = 0, 0
			for _ = 1, 60 do -- few enough jobs and one lucky run decides it
				local spot = City.Locations[rng:NextInteger(1, 155)] -- all in Pinebrook
				local job = Jobs.offers(rng, spot.x, spot.z, level, car.tier, 2)[2]
				earned += 0.9 * Jobs.payout(job, { vehicle = car, timeLeft = job.timeLimit * 0.25, streak = 5 }).total
				minutes += (25 + (job.distance + job.pickupDistance) / (car.topSpeed * 0.62)) / 60
			end
			local bill = nextCar.price - cash
			for _ in Stats.UpgradeOrder do
				bill += Stats.upgradeCost(car.id, 1) + Stats.upgradeCost(car.id, 2)
			end
			cash = 0
			local took = bill / (earned / minutes)
			total += took
			level = math.min(30, level + 1)
			first = first or took
			if took > wait then
				wait, slowest = took, nextCar.name
			end
			print(string.format("  %-16s %3.0f min  (£%.0f / min)", nextCar.name, took, earned / minutes))
		end
		car = nextCar
	end
	check(
		string.format("first in %.0f min, longest wait %.0f min (%s), all in %.1f h", first, wait, slowest, total / 60),
		first < 20 and wait < 22 * 60 and total > 60 * 60 and total < 170 * 60 -- the slowest way there is: nobody has to play like this
	)
end
print(`\n{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
