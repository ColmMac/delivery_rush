--[[ lune run tests/integration   (needs build/DeliveryRush.rbxl: rojo build -o build/DeliveryRush.rbxl)
	Boots the real server and client from the built place and drives real deliveries end to end.
	Driving takes most of the time, so it can be shared out: "integration drive" makes the four deliveries and stops,
	"integration raids" makes one and is robbed, "integration events" plays what can
	happen on the way, "integration chances" checks how often and to whom, "integration throws" loads and unloads every kind of parcel, "integration rest" makes one and runs everything else.
]]
local roblox = require("@lune/roblox")
local Engine = require("./engine")
local Surface = require("../tools/cars/surface")
local process = require("@lune/process")

local passed, failed = 0, 0
local function check(name, ok, info)
	if ok then
		passed += 1
		print("  ok   " .. name)
	else
		failed += 1
		print(`  FAIL {name}  {tostring(info or "")}`)
	end
end

Engine.loadPlace("build/DeliveryRush.rbxl")
local serverCache, clientCache = {}, {}
local serverEnv, clientEnv = Engine.environment(serverCache), Engine.environment(clientCache)
local service = Engine.service
local Server = service("ServerScriptService").Server
local Client = service("StarterPlayer").StarterPlayerScripts.Client
local Shared = service("ReplicatedStorage").Shared

-- enable the shop with fake ids before anything reads the config
local shopConfig = Shared.MonetizationConfig
local source = Engine.raw[shopConfig].props.Source
local nextId = 100
Engine.raw[shopConfig].props.Source = source:gsub("id = 0", function()
	nextId += 1
	return `id = {nextId}`
end)

local S = function(name)
	return serverEnv.require(Server[name])
end
local CL = function(...)
	local at = Client
	for _, n in { ... } do
		at = at[n]
	end
	return clientEnv.require(at)
end

print("boot")
if process.args[1] == "faults" then -- no waiting for the town events
	local events = serverEnv.require(Shared.EventConfig)
	events.FirstEventAfter, events.Every = 20, 5
end
Engine.task.spawn(Engine.load(Server, serverEnv))
local player = Engine.addPlayer("Tester", 1001, true)
Engine.fire(service("Players"), "PlayerAdded", player)
local Points = serverEnv.require(Shared.CityData).Points
Engine.spawnCharacter(player, Points.player.x, Points.player.z)
Engine.task.spawn(Engine.load(Client, clientEnv))
Engine.run(2.5)
check("no script errors at boot", #Engine.errors == 0)

local Store = CL("Store")
local profile = Store.get("Profile")
check("profile replicated with £300", profile and profile.cash == 300)
check("three offers", Store.get("Offers") and #Store.get("Offers").jobs == 3)
check("rewards replicated", Store.get("Rewards") and #Store.get("Rewards").quests == 4)
local Vehicles, Delivery, Economy, Data = S("VehicleService"), S("DeliveryService"), S("EconomyService"), S("DataService")
local Quests, Raids, Money, Events = S("QuestService"), S("RaidService"), S("MonetizationService"), S("EventService")
local vehicle = Vehicles.get(player)
check("starter car waiting and anchored", vehicle and vehicle.chassis.Anchored)

local function remote(name, ...)
	local result
	local args = table.pack(...)
	Engine.task.spawn(function()
		result = table.pack(service("ReplicatedStorage").Remotes[name]:InvokeServer(table.unpack(args, 1, args.n)))
	end)
	for _ = 1, 400 do
		if result then
			break
		end
		Engine.step(1 / 60)
	end
	assert(result, name .. " never answered")
	return table.unpack(result, 1, result.n)
end

print("opening cutscene")
check("plays on a first visit", Store.get("Cutscene") == true and service("Workspace"):FindFirstChild("Intro") ~= nil)
do
	local out = 0
	for _ = 1, 18 do
		Engine.run(1)
		local stage = service("Workspace"):FindFirstChild("Intro")
		local seen = 0
		for _, piece in if stage then stage.Gunman:GetChildren() else {} do
			seen += if piece.Transparency == 0 then 1 else 0
		end
		out = math.max(out, seen)
	end
	check("the masked man leans out", out > 20, out)
end
check("ends and hands the game back", Store.get("Cutscene") == false and service("Workspace"):FindFirstChild("Intro") == nil)
check("no script errors in the cutscene", #Engine.errors == 0)
check("funnel: joined, loaded, intro and in the car counted", Data.get(player).funnel == 4, Data.get(player).funnel)

print("learning by playing")
local Coach, Tutorial = CL("UI", "Coach"), serverEnv.require(Shared.TutorialConfig)
local lessons = {} -- every prompt shown, in order
local function lesson()
	local id = Coach.step and Coach.step.id or "none"
	if lessons[#lessons] ~= id then
		table.insert(lessons, id)
	end
	return id
end
check("a new player starts in the car", CL("Drive", "DriveController").ride ~= nil)
check("first prompt is to drive", lesson() == "drive", lesson())
local menu = player.PlayerGui.Menu.Menu
check("no menu buttons yet", not menu.Garage.Visible and not menu.Shop.Visible)
Engine.keys.W = true
Engine.run(1.8)
check("driving off is noticed", Data.get(player).learned.drive == true)
Engine.run(0.8)
check("then turning", lesson() == "steer", lesson())
Engine.keys.D = true
Engine.run(0.9)
Engine.keys.W, Engine.keys.D = false, false
Engine.keys.S = true
Engine.run(1.2)
Engine.keys.S = false
check("turning is noticed", Data.get(player).learned.steer == true)
Engine.run(1)
check("then a job", lesson() == "job", lesson())
check("junk milestones refused", not remote("Milestone", "Third delivery") and Data.get(player).learned["Third delivery"] == nil)
do
	-- every prompt a child could see is short, has a picture, and names a real control
	local base = {
		driving = true,
		thrownOut = false,
		goalDone = false,
		upgraded = false,
		deliveries = 0,
		loading = false,
		distance = 500,
		speed = 60,
		straight = 400,
		stuck = false,
		chased = false,
		hasOffer = true,
		canUpgrade = false,
		canClaim = false,
		canBuyCar = false,
		learned = { drive = true, steer = true },
	}
	local known = {}
	for _, name in clientEnv.require(Client.UI.Icons).names() do
		known[name] = true
	end
	local function at(changes)
		local s = table.clone(base)
		for k, v in changes do
			s[k] = v
		end
		return Tutorial.pick(s)
	end
	local all = { drive = true, steer = true, nitro = true, drift = true, goals = true, prize = true }
	local cases = {
		{ "back", { driving = false, thrownOut = true } },
		{ "back", { driving = false, thrownOut = true, deliveries = 50 } },
		{ "drive", { learned = {} } },
		{ "steer", { learned = { drive = true } } },
		{ "job", {} },
		{ "follow", { stage = "ToPickup" } },
		{ "stop", { stage = "ToPickup", distance = 50 } },
		{ "ring", { stage = "ToPickup", distance = 50, speed = 2 } },
		{ "wait", { stage = "ToPickup", distance = 5, loading = true } },
		{ "deliver", { stage = "ToDropoff" } },
		{ "stuck", { stage = "ToDropoff", stuck = true } },
		{ "garage", { deliveries = 1, canUpgrade = true } },
		{ "visit", { deliveries = 1, canUpgrade = true, page = "Results" } },
		{ "parts", { deliveries = 1, canUpgrade = true, page = "Garage" } },
		{ "upgrade", { deliveries = 1, canUpgrade = true, page = "Parts" } },
		{ "leave", { deliveries = 1, upgraded = true, page = "Parts" } },
		{ "leave", { deliveries = 1, upgraded = true, page = "Garage" } },
		{ "pick", { deliveries = 9, canBuyCar = true, page = "Showroom" } },
		{ "nitro", { deliveries = 1, stage = "ToDropoff" } },
		{ "gift", { deliveries = 2, canClaim = true } },
		{ "claim", { deliveries = 2, canClaim = true, page = "Rewards" } },
		{ "drift", { deliveries = 2, stage = "ToDropoff", straight = 60, learned = { drive = true, steer = true, nitro = true } } },
		{ "raid", { deliveries = 3, stage = "ToDropoff", chased = true } },
		{ "newcar", { deliveries = 9, canBuyCar = true, learned = all } },
		{ "dailygoals", { deliveries = 3 } },
		{ "goals", { deliveries = 3, page = "Goals" } },
		{ "goaldone", { deliveries = 4, goalDone = true, learned = { drive = true, steer = true, goals = true } } },
		{ "prize", { deliveries = 4, goalDone = true, page = "Goals", learned = { drive = true, steer = true, goals = true } } },
		{ "pick", { deliveries = 9, canBuyCar = true, page = "Garage" } },
	}
	local wrong = {}
	for _, case in cases do
		local step = at(case[2])
		local words = step and select(2, step.text:gsub("%S+", "")) or 99
		if not step or step.id ~= case[1] or words > 5 or not known[`@{step.icon}`] or (step.action and not Tutorial.Keys[step.action]) then
			table.insert(wrong, `{case[1]} -> {step and step.id}`)
		end
	end
	check("right prompt for each moment, five words at most", #wrong == 0, table.concat(wrong, ", "))
	check(
		"quiet once everything is learned",
		at({ deliveries = 8, learned = all }) == nil
			and at({ deliveries = 8, learned = all, stage = "ToDropoff" }) == nil
			and at({ deliveries = 8, learned = all, driving = false }) == nil
	)
	check("quiet in other menu pages", at({ deliveries = 1, canUpgrade = true, page = "Depot" }) == nil)
	local choose = at({ deliveries = 1, hasOffer = true, page = "Jobs" })
	check("points at a job while the list is open", choose ~= nil and choose.id == "choose")
end

print("driving")
Engine.run(0.5)
local Drive = CL("Drive", "DriveController")
local Navigator = CL("World", "Navigator")
check("seated and simulating", Drive.ride ~= nil and not vehicle.chassis.Anchored)
Engine.run(1.5)
local ground = Engine.groundY(vehicle.chassis.Position.X, vehicle.chassis.Position.Z)
check("settles at ride height", math.abs(vehicle.model:GetPivot().Y - ground) < 0.15, vehicle.model:GetPivot().Y - ground)
check("does not creep when idle", vehicle.chassis.AssemblyLinearVelocity.Magnitude < 0.3, vehicle.chassis.AssemblyLinearVelocity.Magnitude)

-- a simple human-ish driver: follow the GPS line on the left, brake for corners and stops
local keys = Engine.keys
local stats = { maxRoll = 0, off = 0, samples = 0, top = 0 }
local brisk = false -- rounds corners like somebody in a hurry
local function drive(timeout, untilFn)
	local start = Engine.now()
	while Engine.now() - start < timeout do
		if untilFn() then
			keys.W, keys.S, keys.A, keys.D = false, false, false, false
			return true, Engine.now() - start
		end
		local v = Vehicles.get(player)
		local target = Navigator.target
		local p, look = v.chassis.Position, v.chassis.CFrame.LookVector
		local speed = v.chassis.AssemblyLinearVelocity:Dot(look)
		if target then
			local route = Navigator.route
			-- lookahead point along the route, offset to the left lane
			local ahead = math.clamp(speed * 0.55, 16, 45)
			local px, pz, dx, dz = target.x, target.z, 0, 0
			local corner = math.huge
			local walked, found = 0, false
			for i = 1, #route - 1 do
				local a, b = route[i], route[i + 1]
				local len = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
				if not found and walked + len >= ahead then
					local t = (ahead - walked) / len
					px, pz = a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t
					dx, dz = (b.x - a.x) / len, (b.z - a.z) / len
					found = true
				end
				walked += len
				local c = route[i + 2]
				if c and corner == math.huge and math.abs((b.x - a.x) * (c.z - b.z) - (b.z - a.z) * (c.x - b.x)) > 1 then
					corner = walked -- a real turn, not just a junction we drive straight through
				end
			end
			if found then
				px, pz = px + dz * 10, pz - dx * 10
			else
				px, pz = target.x, target.z
			end
			local toX, toZ = px - p.X, pz - p.Z
			local side = toX * -look.Z + toZ * look.X -- right-hand component
			local front = toX * look.X + toZ * look.Z
			local bearing = math.atan2(side, front)
			local steer = bearing + v.chassis.AssemblyAngularVelocity.Y * 0.28 -- anticipate, like a person easing off the key
			keys.D, keys.A = steer > 0.05, steer < -0.05
			local left = math.sqrt((target.x - p.X) ^ 2 + (target.z - p.Z) ^ 2)
			local wanted = 200
			wanted = math.min(wanted, math.sqrt((if brisk then 40 else 30) ^ 2 + 2 * 45 * math.max(0, corner - 22)))
			if math.min(left, walked) < 150 then
				wanted = math.min(wanted, math.sqrt(2 * 45 * math.max(0, left - 6)))
			end
			if math.abs(bearing) > (if brisk then 1 else 0.7) then
				wanted = math.min(wanted, if brisk then 26 else 16)
			end
			if left < 11 then
				wanted = 0
			end
			keys.W = speed < wanted - 2
			keys.S = speed > wanted + 5 and speed > 1.5
			keys.LeftShift = Raids.isActive(player) and corner > 150
		end
		if process.env.TRACE and stats.samples % 60 == 0 then
			local r = Raids.debug and Raids.debug(player)
			print(
				string.format(
					"   t%.0f p(%.0f,%.0f) v%.0f head(%.1f,%.1f) tgt(%.0f,%.0f) route%d keys%s%s%s%s %s",
					Engine.now(),
					p.X,
					p.Z,
					speed,
					look.X,
					look.Z,
					target and target.x or 0,
					target and target.z or 0,
					#Navigator.route,
					keys.W and "W" or "",
					keys.S and "S" or "",
					keys.A and "A" or "",
					keys.D and "D" or "",
					r or ""
				)
			)
		end
		stats.top = math.max(stats.top, speed)
		lesson()
		stats.samples += 1
		stats.maxRoll = math.max(stats.maxRoll, 1 - v.chassis.CFrame.UpVector.Y)
		if serverEnv.require(Shared.RoadNetwork).snap(p.X, p.Z).off > 30 then
			stats.off += 1
		end
		Engine.step(1 / 60)
	end
	keys.W, keys.S, keys.A, keys.D = false, false, false, false
	return false, timeout
end

local function deliver(job)
	local ok, message = remote("AcceptJob", job.id)
	assert(ok, message)
	local before = Data.get(player).deliveries
	local done, seconds = drive(300, function()
		return Data.get(player).deliveries > before or not Store.get("Delivery")
	end)
	Engine.run(0.3)
	return done and Data.get(player).deliveries == before + 1, seconds
end

print("deliveries")
local half = process.args[1]
local count = if half == "throws"
	then 0
	elseif half == "rest" or half == "raids" or half == "events" or half == "chances" or half == "invasion" or half == "faults" then 1
	else tonumber(half) or 4
local cash0 = Data.get(player).cash
local total, onTime = 0, 0
for i = 1, count do
	local job = Store.get("Offers").jobs[1]
	local cashBefore = Data.get(player).cash
	local ok, seconds = deliver(job)
	local result = Store.get("Completed")
	if i == 1 then
		local thrown = service("Workspace").ThrownParcels
		local boxes = {}
		for _, box in thrown:GetChildren() do
			if box.Name == "ThrownParcel" then
				table.insert(boxes, box)
			end
		end
		check("the parcel is thrown to the door", #boxes == #job.dropoffs, #boxes)
		check("and the results wait for it", not player.PlayerGui.Results.Enabled)
		Engine.run(1.6)
		local stops = job.dropoffs
		local step = clientEnv.require(Client.World.ParcelToss).doorstep(stops[#stops], 0)
		local nearest = math.huge
		for _, box in boxes do
			nearest = math.min(nearest, (box:GetPivot().Position - step).Magnitude)
		end
		check("it lands on the doorstep", nearest < 4, nearest)
		check("then the pay is counted", player.PlayerGui.Results.Enabled)
	end
	total += seconds
	if ok and result.payout.onTime then
		onTime += 1
	end
	check(
		string.format(
			"%s: %d+%d studs, limit %ds, %.0fs total, left %.0fs, £%d",
			job.type,
			job.pickupDistance,
			job.distance,
			job.timeLimit,
			seconds,
			result and result.timeLeft or 0,
			Data.get(player).cash - cashBefore
		),
		ok
	)
	if not ok then
		break
	end
	local sum = 0
	for _, line in result.payout.lines do
		sum += line.amount
	end
	if sum ~= result.payout.total then
		check("receipt adds up", false, sum)
	end
	Engine.run(1)
end
if count > 1 then -- judged over several deliveries
	check(
		"prompts led through the first deliveries",
		table.find(lessons, "follow") and table.find(lessons, "stop") and table.find(lessons, "deliver") and table.find(lessons, "nitro"),
		table.concat(lessons, " ")
	)
	check("menu buttons appeared along the way", menu.Goals.Visible and menu.Garage.Visible and menu.Rewards.Visible and menu.Shop.Visible)
	check("money earned", Data.get(player).cash > cash0)
	check("most deliveries on time", onTime >= count * 0.7, onTime)
	check(
		string.format("stays upright (max tilt %.3f) and on roads (%.1f%% off), top %.0f studs/s", stats.maxRoll, stats.off / stats.samples * 100, stats.top),
		stats.maxRoll < 0.1 and stats.off / stats.samples < 0.05
	)
end
print(string.format("  average delivery %.0fs", total / count))
check("client HUD cash matches server", Store.get("Profile").cash == Data.get(player).cash)

local function raids()
	print("raids")
	local data = Data.get(player)
	-- for tuning: RAIDCFG="Damage=0.03 Reload=6" tries other numbers
	for key, value in (process.env.RAIDCFG or ""):gmatch("(%a+)=([%d%.]+)") do
		serverEnv.require(Shared.EventConfig).Raid[key] = tonumber(value)
	end
	data.deliveries, data.xp = 10, 5000
	Economy.pushProfile(player)
	local outcome = nil
	Raids.begin(player, 2, function(o)
		outcome = o
	end)
	Engine.run(5.5)
	check("raiders drawn on the client", #CL("World", "Raiders").mine() == 2)
	local bar = player.PlayerGui.Hud.Status:FindFirstChild("Health", true)
	check("the health bar is up", player.PlayerGui.Hud.Status.Visible and bar.Visible and bar.Text == "Car health 100%", bar.Text)
	local grabBar = player.PlayerGui.Hud.Status:FindFirstChild("Grab", true)
	check("and the grab bar under it", grabBar ~= nil and grabBar.Visible)
	local robbedAfter, seen = 0, 0
	while not outcome and robbedAfter < 60 do
		Engine.run(1)
		robbedAfter += 1
		seen = math.max(seen, Store.get("Raid").grab or 0)
	end
	check(`sitting still loses the parcel after {robbedAfter} s`, outcome == "stolen" and robbedAfter > 6 and robbedAfter < 25, outcome)
	check("the grab bar filled up on the way", seen > 0.7, seen)
	outcome = nil
	Raids.begin(player, 1, function(o)
		outcome = o
	end)
	local most = 0
	for _ = 1, 60 do
		Engine.run(0.5)
		most = math.max(most, #CL("World", "Raiders").mine())
		if outcome then
			break
		end
	end
	check("more cars join in when you stop, three at most", most >= 2 and most <= 3, most)
	outcome = nil
	-- run away along the ring road. How each kind of driver fares is measured in tests/raids.
	Engine.run(1)
	for _ = 1, tonumber(process.env.RAIDS) or 1 do
		outcome = nil
		Engine.run(1)
		Navigator.setOverride({ x = 700, z = -700, name = "x", color = Engine.roblox.Color3.new(1, 1, 1), radius = 20 })
		local began = Engine.now()
		local raidConfig = serverEnv.require(Shared.EventConfig).Raid
		local damage, grabTime = raidConfig.Damage, raidConfig.GrabTime
		raidConfig.Damage, raidConfig.GrabTime = 0.01, 60 -- luck has no say in this one
		Raids.begin(player, 2, function(o)
			outcome = o
		end)
		local laps = { { 700, 700 }, { -700, 700 }, { -700, -700 }, { 700, -700 } }
		local lap, least = 1, 1
		drive(115, function()
			least = math.min(least, (Store.get("Raid") or {}).health or 1)
			if not Navigator.target then
				local c = laps[lap % 4 + 1]
				lap += 1
				Navigator.setOverride({ x = c[1], z = c[2], name = "x", color = Engine.roblox.Color3.new(1, 1, 1), radius = 20 })
			end
			return outcome ~= nil
		end)
		Navigator.setOverride(nil)
		local lasted = Engine.now() - began
		raidConfig.Damage, raidConfig.GrabTime = damage, grabTime
		check(string.format("a clumsy driver gets away with %d%% health after %.0f s", least * 100, lasted), outcome == "escaped" and lasted > 95)
	end
end

-- The things that can happen on the way: next minute deliveries, fragile parcels, breakdowns and thefts ("events"), and
-- how often they do and to whom ("chances")
local function moments(chances)
	print("moments")
	local data = Data.get(player)
	local V3, CF = Engine.roblox.Vector3, Engine.roblox.CFrame
	local config = serverEnv.require(Shared.EventConfig)
	data.deliveries, data.xp, data.raidsEscaped = 10, 5000, 1
	Economy.pushProfile(player)
	local function now()
		return service("Workspace"):GetServerTimeNow()
	end
	local function goTo(x, z)
		local v = Vehicles.get(player)
		v.model:PivotTo(CF.new(x, 0.2, z))
		v.chassis.AssemblyLinearVelocity = V3.zero
	end
	-- takes a job of this kind and loads the parcel, with `next` waiting to happen
	local function load(kind, next)
		Engine.run(1)
		Delivery.offer(player, kind)
		Engine.run(0.2)
		local job = Store.get("Offers").jobs[1]
		assert(job.type == kind)
		local planned = job.distance
		assert(remote("AcceptJob", job.id))
		Delivery.forceNext = next
		drive(200, function()
			local d = Store.get("Delivery")
			return d and d.stage == "ToDropoff"
		end)
		return Store.get("Delivery"), planned
	end
	local d

	if chances then
		-- the same without the drive to the pickup: put there once there was time to get there
		local function collect(kind)
			Engine.run(0.5)
			Delivery.offer(player, kind)
			Engine.run(0.2)
			local job = Store.get("Offers").jobs[1]
			assert(job.type == kind and remote("AcceptJob", job.id))
			local at = serverEnv.require(Shared.RoadNetwork).LocationById[job.pickup]
			Engine.skip(60)
			goTo(at.x, at.z)
			for _ = 1, 20 do
				Engine.run(0.2)
				local now_ = Store.get("Delivery")
				if now_ and now_.stage == "ToDropoff" then
					return now_
				end
			end
			error("never collected")
		end
		-- a new player's first chase is about one parcel
		data.raidsEscaped, data.deliveries, data.eventIn = 0, 1, 3
		local chased, single, longest = 0, 0, 0
		for _ = 1, 8 do
			Engine.skip(160) -- past the cooldown
			d = collect("Standard")
			chased += if Raids.isActive(player) then 1 else 0
			single += if #d.job.dropoffs == 1 then 1 else 0
			longest = math.max(longest, #d.job.dropoffs)
			remote("CancelJob")
			Engine.run(1.1)
		end
		check("the first chase is for one parcel", chased == 8 and single == 8, `{chased} chased, up to {longest} doors`)
		Engine.skip(160)
		d = collect("MultiDrop")
		check("and never lands on a multi-drop", #d.job.dropoffs > 1 and not Raids.isActive(player))
		remote("CancelJob")
		data.raidsEscaped, data.deliveries = 1, 10
		Engine.run(1.1)
		Delivery.forceNext = "raid"
		d = collect("MultiDrop")
		check("later ones can", #d.job.dropoffs >= 1 and Raids.isActive(player))
		remote("CancelJob")
		Engine.run(1.1)
		local offersOf, multis = S("JobGenerator").offers, { [true] = 0, [false] = 0 }
		for newcomer in multis do
			for seed = 1, 200 do
				for _, job in offersOf(serverEnv.Random.new(seed), 0, 0, 2, 1, 3, newcomer) do
					multis[newcomer] += if #job.dropoffs > 1 then 1 else 0
				end
			end
		end
		check("multi-drops are offered from the third delivery", multis[true] == 0 and multis[false] > 0, multis[true])

		-- something happens every 4 to 6 deliveries, whatever they are, and on every long haul somebody has broken down as well
		local Moments = S("Moments")
		local since, gaps, hauls, stranded = 0, {}, 0, 0
		data.eventIn = 5
		for i = 1, 26 do
			local kind = ({ "Standard", "Express", "MultiDrop", "LongDistance" })[i % 4 + 1]
			collect(kind)
			since += 1
			if kind == "LongDistance" then
				hauls += 1
				stranded += if Moments.current(player) == "Breakdown" then 1 else 0
			elseif Moments.current(player) then
				table.insert(gaps, since)
				since = 0
			end
			Engine.run(1)
			remote("CancelJob")
		end
		local good = #gaps >= 3
		for _, gap in gaps do
			good = good and gap >= 4 and gap <= 7 -- one more if a long haul was next, which has its own
		end
		check(`something happens after {table.concat(gaps, ", ")} deliveries`, good)
		check("somebody has broken down on every long haul", hauls > 0 and stranded == hauls, `{stranded} of {hauls}`)
		local drawn = { raid = 0, rush = 0, breakdown = 0 }
		for _ = 1, 2000 do
			local order = Delivery.drawEvents()
			assert(#order == 3)
			drawn[order[1]] += 1
		end
		check(
			`raiders half of the time: {drawn.raid} of 2000, {drawn.rush} next minute, {drawn.breakdown} breakdowns`,
			drawn.raid > 880 and drawn.raid < 1120 and drawn.rush > 200 and drawn.breakdown > 580
		)
		check("no script errors on the way", #Engine.errors == 0, #Engine.errors)
		return
	end

	d = load("Standard", "rush")
	check("next minute: a minute on the clock", d.job.rush and math.abs(d.deadline - now() - 60) < 1.5, d.deadline - now())
	brisk = true
	local done, seconds = drive(120, function()
		return not Store.get("Delivery")
	end)
	brisk = false
	local payout = Store.get("Completed").payout
	local double = false
	for _, line in payout.lines do
		double = double or line.label == "Next minute"
	end
	check(string.format("a bot in a hurry needs %.0f s (%d studs)", seconds, d.job.distance), done and seconds < 66 and seconds > 38)
	check("and is paid double only within the minute", double == payout.onTime)

	d = load("Fragile", "none")
	check("fragile parcels start whole", d.integrity == 1)
	local function crash(speed)
		local v = Vehicles.get(player)
		v.chassis.AssemblyLinearVelocity = v.chassis.CFrame.LookVector * speed
		Engine.run(0.25)
		v.chassis.AssemblyLinearVelocity = V3.zero
		Engine.run(1.2)
		return Store.get("Delivery").integrity
	end
	data.streak = 6
	check("the first crash breaks half of it", crash(60) == 0.5, Store.get("Delivery").integrity)
	check("a bump does not count", crash(20) == 0.5)
	local cashThen = data.cash
	local v2 = Vehicles.get(player)
	v2.chassis.AssemblyLinearVelocity = v2.chassis.CFrame.LookVector * 60
	Engine.run(0.25)
	v2.chassis.AssemblyLinearVelocity = V3.zero
	Engine.run(1)
	check("the second loses the delivery", Store.get("Delivery") == false)
	check("and the streak, but no cash", data.streak == 0 and data.cash == cashThen, data.streak)

	-- cars give way, so the client says when it ran into one
	check("a car cannot crack a parcel that is not there", not remote("CargoHit", 80))
	local devTools = Delivery.test
	check("the fragile command loads one at once", devTools(player, "Fragile", false))
	Engine.run(0.5)
	d = Store.get("Delivery")
	check("and it is on its way", d and d.stage == "ToDropoff" and d.job.type == "Fragile" and d.integrity == 1)
	check("brushing a car is let off", not remote("CargoHit", 15) and Store.get("Delivery").integrity == 1)
	check("nonsense is refused", not remote("CargoHit", 0 / 0) and not remote("CargoHit", "80") and Store.get("Delivery").integrity == 1)
	Engine.run(0.5)
	check("hitting a car breaks half of it", remote("CargoHit", 60) and Store.get("Delivery").integrity == 0.5)
	Engine.run(0.5)
	check("one crash counts once", not remote("CargoHit", 60) and Store.get("Delivery").integrity == 0.5)
	Engine.run(2)
	check("a second car loses it", remote("CargoHit", 60) and Store.get("Delivery") == false)

	check("the breakdown command", devTools(player, "LongDistance", true))
	Engine.run(0.5)
	local ahead = Store.get("Breakdown")
	local here = Vehicles.get(player).chassis.Position
	check("puts one close by", ahead and V3.new(ahead.x - here.X, 0, ahead.z - here.Z).Magnitude < 460)
	goTo(ahead.x, ahead.z)
	Engine.run(1)
	local seen, orders, straight, sorted = 0, {}, false, true
	for _ = 1, 30 do -- the wires come first one time in three
		remote("HelpBreakdown")
		Engine.run(0.4)
		local page = player.PlayerGui.Repair.Panel:FindFirstChild("Body")
		if page and page:FindFirstChild("Wire1") then
			seen += 1
			local order = ""
			for i = 1, 4 do
				local wire, socket = page[`Wire{i}`].Position.Y.Offset, page[`Socket{i}`].Position.Y.Offset
				straight = straight or wire == socket
				sorted = sorted and wire == (i - 1) * 66 + 8
				order ..= `{socket} `
			end
			orders[order] = true
		end
		remote("BreakdownDone", false)
		Engine.run(0.4)
	end
	local different = 0
	for _ in orders do
		different += 1
	end
	check(`the wires never run straight across: {seen} games, {different} orders`, seen > 0 and not straight and sorted)
	check("and are not always the same", seen < 4 or different > 1)
	remote("CancelJob")
	Engine.run(1.1)

	local b
	for _ = 1, 4 do -- a short trip has no room for one
		d = load("LongDistance", "breakdown")
		b = Store.get("Breakdown")
		if b then
			break
		end
		remote("CancelJob")
	end
	check("somebody has broken down", b ~= nil and b ~= false)
	if b then
		local snap = serverEnv.require(Shared.RoadNetwork).snap(b.x, b.z)
		check("beside the road, not on it", snap.off > snap.half and snap.off < snap.half + 12, snap.off - snap.half)
		check("no help from afar", not remote("HelpBreakdown"))
		check("no pay without helping", not remote("BreakdownDone", true))
		goTo(b.x, b.z)
		Engine.run(1)
		check("the offer comes up", player.PlayerGui.Repair.Help.Visible)
		local deadline, before = Store.get("Delivery").deadline, data.cash
		check("helping opens the repair", remote("HelpBreakdown") and Store.get("Repairing") and player.PlayerGui.Repair.Panel.Visible)
		check("and stops the clock", Store.get("Delivery").pausedAt ~= nil)
		Engine.run(0.5)
		check("no instant repair", not remote("BreakdownDone", true) and data.cash == before)
		Engine.run(8)
		goTo(b.x + 300, b.z + 300)
		check("nor from somewhere else", not remote("BreakdownDone", true) and data.cash == before)
		goTo(b.x, b.z)
		Engine.run(0.5)
		check("fixing it pays", remote("BreakdownDone", true) and data.cash > before, data.cash - before)
		before = data.cash
		Engine.run(0.5)
		check("only once", not remote("BreakdownDone", true) and not remote("HelpBreakdown") and data.cash == before)
		local waited = Store.get("Delivery").deadline - deadline
		check("the clock got its time back", waited > 8 and waited < 12, waited)
		check("and the window is closed", not Store.get("Repairing") and not player.PlayerGui.Repair.Panel.Visible)
	end
	remote("CancelJob")

	-- robbed of the parcel for real
	d = load("Standard", "raid")
	check("a chased parcel goes across town", d.stage == "ToDropoff" and Raids.isActive(player))
	data.streak = 4
	local cash, deliveries = data.cash, data.deliveries
	for _ = 1, 70 do
		Engine.run(1)
		if not Store.get("Delivery") then
			break
		end
	end
	check("caught, the delivery is over", Store.get("Delivery") == false and not Raids.isActive(player))
	check("the streak is lost, but no cash", data.cash == cash and data.streak == 0 and data.deliveries == deliveries)
	check("and there are new jobs", #Store.get("Offers").jobs == 3, #Store.get("Offers").jobs)
	local news = player.PlayerGui.Stolen
	check("the screen says it was stolen", news.Enabled and Store.get("Stolen").streak == 4)
	Engine.run(1.4)
	local count = news:FindFirstChild("Streak", true)
	check("with its words and the streak", news:FindFirstChild("Title", true).Visible and count.Visible)
	Engine.run(4)
	check("and it goes away by itself", not news.Enabled and #news:GetChildren() == 0)

	check("no script errors on the way", #Engine.errors == 0, #Engine.errors)
end

-- The saucers over the roads
local function invasion()
	print("invasion")
	local data = Data.get(player)
	local V3, CF = Engine.roblox.Vector3, Engine.roblox.CFrame
	local function now()
		return service("Workspace"):GetServerTimeNow()
	end
	local function goTo(x, z)
		local v = Vehicles.get(player)
		v.model:PivotTo(CF.new(x, 0.2, z))
		v.chassis.AssemblyLinearVelocity = V3.zero
	end
	data.deliveries, data.xp, data.raidsEscaped = 10, 5000, 1
	Engine.run(1)
	local Path = serverEnv.require(Shared.SaucerPath)
	goTo(0, -711)
	Events.begin("Invasion")
	local fleet = Events.current().saucers
	local offRoad, nearest, closestPair = 0, math.huge, math.huge
	for i, s in fleet do
		for k = 0, 20 do
			local x, z = Path.at(s, k * 3)
			local snap = serverEnv.require(Shared.RoadNetwork).snap(x, z)
			offRoad += if snap.off > snap.half then 1 else 0
			nearest = math.min(nearest, math.sqrt(x ^ 2 + (z + 711) ^ 2))
		end
		for j = i + 1, #fleet do
			closestPair = math.min(closestPair, math.sqrt((s.ax - fleet[j].ax) ^ 2 + (s.az - fleet[j].az) ^ 2))
		end
	end
	check(`{#fleet} saucers, all over the roads`, #fleet >= 12 and offRoad == 0, offRoad)
	check(string.format("none of them over the player: %.0f studs at least", nearest), nearest >= 200)
	check(string.format("and not in a heap: %.0f studs apart", closestPair), closestPair > 60)
	local caught, dodged, highest, tilt = 0, 0, 0, 0
	Store.on("Beam", function(m)
		caught += if m.caught then 1 else 0
		dodged = m.dodged or dodged
	end)
	Engine.run(8)
	-- past a saucer: `side` studs beside the middle of its beam
	local function pass(s, side, speed)
		local x, z = Path.at(s, now())
		local dx, dz = s.bx - s.ax, s.bz - s.az
		local len = math.sqrt(dx * dx + dz * dz)
		dx, dz = dx / len, dz / len
		local sx, sz = x - dz * side, z + dx * side
		local from = V3.new(sx - dx * 45, 0.2, sz - dz * 45)
		Vehicles.get(player).model:PivotTo(CF.lookAt(from, from + V3.new(dx, 0, dz)))
		local start = Engine.now()
		highest, tilt = 0, 0
		while Engine.now() - start < 4.5 do
			local chassis = Vehicles.get(player).chassis
			highest, tilt = math.max(highest, chassis.Position.Y), math.max(tilt, 1 - chassis.CFrame.UpVector.Y)
			local p = chassis.Position
			if chassis.Position.Y < 4 and (p.X - sx) * dx + (p.Z - sz) * dz < 60 then
				chassis.AssemblyLinearVelocity = V3.new(dx, 0, dz) * speed
			end
			Engine.step(1 / 60)
		end
	end
	local long, lengths = table.clone(fleet), {} -- those with the most room to drive past first
	local function length(s)
		return math.sqrt((s.bx - s.ax) ^ 2 + (s.bz - s.az) ^ 2)
	end
	table.sort(long, function(s, other)
		return length(s) > length(other)
	end)
	for i, s in long do
		lengths[i] = math.floor(length(s))
	end
	check(`they patrol {table.concat(lengths, " ")} studs`, lengths[5] > 15)
	pass(long[1], 0, 40)
	check(`driving into a beam: caught {caught} time, lifted {math.floor(highest)} studs`, caught == 1 and highest > 10 and highest < 25, highest)
	check("level enough up there", tilt < 0.2, tilt)
	Engine.run(1)
	local v = Vehicles.get(player)
	check("and set down again", v.chassis.Position.Y < 5 and v.chassis.CFrame.UpVector.Y > 0.98, v.chassis.Position.Y)
	Engine.run(7)
	local before = data.cash
	pass(long[2], 21, 40)
	check("the other lane is safe", caught == 1 and highest < 5, caught)
	check("and counts as a dodge", dodged == 1, dodged)
	local x, z = Path.at(long[3], now())
	goTo(x, z)
	for _ = 1, 180 do
		Vehicles.get(player).chassis.AssemblyLinearVelocity = V3.zero
		Engine.step(1 / 60)
	end
	check("a car that stands still is left alone", caught == 1, caught)
	Events.finish()
	Engine.run(0.5)
	check("dodging pays", data.cash > before, data.cash - before)
	Engine.run(4)
	check("and the saucers are gone", #service("Workspace"):FindFirstChild("Invasion"):GetChildren() == 0)
	check("no script errors on the way", #Engine.errors == 0, #Engine.errors)
end

-- Every kind of job has its own parcel and its own throw, at both ends
local function throws()
	print("throws")
	local kinds = {}
	for kind in serverEnv.require(Shared.DeliveryConfig).Types do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	-- every parcel stands on the real roof of every car: not in it, and not above it
	local Parcels, cars, wrong = serverEnv.require(Shared.Parcels), 0, {}
	for id in serverEnv.require(Shared.VehicleGeometry) do
		cars += 1
		local spot, top = Parcels.spot(id), Surface.read(id)
		for _, kind in kinds do
			local body = Parcels.load(kind, 3, spot):GetChildren()[1]:FindFirstChildWhichIsA("BasePart")
			local gap = body.Position.Y - body.Size.Y / 2 - (Surface.under(top, body.Position.Z, body.Size.X, body.Size.Z))
			if gap > 0.05 or gap < -0.1 then
				table.insert(wrong, string.format("%s %s %.2f", id, kind, gap))
			end
		end
	end
	check(`parcels rest on the roof of all {cars} cars`, cars == 32 and #wrong == 0, table.concat(wrong, ", "))
	-- a hat stands on the parcel of every car, and stays where it is when the parcel is somewhere else
	local Style, off, moved = serverEnv.require(Shared.StyleConfig), {}, 0
	for id, g in serverEnv.require(Shared.VehicleGeometry) do
		for _, kind in if g.open then {} else kinds do
			for doors = 1, 3 do
				local hat = Style.hatSpot(id)
				local lift = Parcels.hatLift(id, kind, doors, hat)
				local load = Parcels.load(kind, doors, Parcels.spot(id)):GetChildren()
				local body = load[#load]:FindFirstChildWhichIsA("BasePart")
				local apart = math.abs(hat.Z - body.Position.Z) > 1 + body.Size.Z / 2
				local lid = if kind == "VIP" then 0.4 else 0 -- its first part is the box under the lid
				local gap = (hat + lift).Y - (body.Position.Y + body.Size.Y / 2) - lid
				moved += if lift.Magnitude > 0 then 1 else 0
				if if lift.Magnitude == 0 then not apart else math.abs(gap) > 0.07 or math.abs((hat + lift).Z - body.Position.Z) > 0.01 then
					table.insert(off, string.format("%s %s %d %.2f", id, kind, doors, gap))
				end
			end
		end
	end
	check(`hats stand on the parcel ({moved} times)`, moved > 400 and #off == 0, table.concat(off, ", "))
	-- on the car being driven
	local function hatAt()
		for _, weld in vehicle.model.Kit_topper:GetDescendants() do
			if weld:IsA("Weld") then
				return weld.C0.Position.Y - weld:GetAttribute("Rest").Position.Y
			end
		end
		return nil
	end
	serverEnv.Instance.new("Part").Parent = service("ReplicatedStorage").Assets.Parts.TopperCone -- hats have no meshes here
	Style.apply(vehicle.model, vehicle.stats.id, { topper = 1 })
	check("a hat starts on the roof", hatAt() == 0, hatAt())
	local RN = serverEnv.require(Shared.RoadNetwork)
	local Toss, tossed = clientEnv.require(Client.World.ParcelToss), service("Workspace").ThrownParcels
	local at, far = vehicle.chassis.Position, nil
	for _, l in RN.LocationById do
		if l.step and (not far or math.abs(l.x - at.X) + math.abs(l.z - at.Z) < math.abs(far.x - at.X) + math.abs(far.z - at.Z)) then
			far = l
		end
	end
	local pickup, watch = far, nil
	local function onRoof() -- 0 when the parcel on the car can be seen, nil without one
		for _, part in vehicle.model:FindFirstChild("Cargo") and vehicle.model.Cargo:GetDescendants() or {} do
			if part:IsA("BasePart") then
				return part.LocalTransparencyModifier
			end
		end
		return nil
	end
	local function roll(fromX, toX, speed)
		local x = fromX
		while x < toX do
			x += speed / 60
			vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x + x, 0.1, far.z) * Engine.roblox.CFrame.Angles(0, -math.pi / 2, 0))
			vehicle.chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.new(speed, 0, 0)
			Engine.step(1 / 60)
			if watch then
				watch()
			end
		end
	end
	-- the shopkeeper: how many boxes they still have, where those in their hands are, and the highest their right hand is
	local function keeper()
		local model = tossed:FindFirstChild("Shopkeeper")
		local boxes, held, hand, feet = 0, nil, -math.huge, math.huge
		for _, each in model and model:GetChildren() or {} do
			if each:IsA("Model") then
				boxes += 1
				held = held or each:GetPivot().Position
			elseif each.Name == "LowerR" then
				hand = math.max(hand, each.Position.Y)
			elseif each.Name == "FootR" then
				feet = math.min(feet, each.Position.Y)
			end
		end
		return model, boxes, held, hand - feet
	end
	for _, kind in kinds do
		remote("CancelJob")
		Engine.run(1.1)
		far = pickup
		vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x - 60, 0.1, far.z))
		Delivery.forceNext = "none"
		Delivery.offer(player, kind)
		Engine.run(0.2)
		local job
		for _, each in Store.get("Offers").jobs do
			job = if each.type == kind then each else job
		end
		job.pickup = far.id
		remote("AcceptJob", job.id)
		Engine.run(1.5)
		local most, early = 0, false
		local _, holding = keeper()
		local held, left, highest = nil, nil, 0
		watch = function()
			local flying = 0
			local _, boxes, hands, hand = keeper()
			local box = tossed:FindFirstChild("CaughtParcel")
			if box and not left then
				left = held and (box:GetPivot().Position - held).Magnitude
			end
			held = hands or held
			highest = if boxes == 0 then math.max(highest, hand) else highest
			for _, box in tossed:GetChildren() do
				flying += if box.Name == "CaughtParcel" then 1 else 0
			end
			most = math.max(most, flying)
			early = early or (flying > 0 and (onRoof() == 0 or hatAt() ~= 0))
		end
		roll(-40, 75, 35)
		watch = nil
		Engine.run(0.6)
		local want = if kind == "MultiDrop" then #job.dropoffs else 1
		check(`{kind}: the hat is on the parcel`, hatAt() > 1.4 and hatAt() < 3.5, hatAt())
		local cargo = vehicle.model:FindFirstChild("Cargo")
		local loaded = cargo and #cargo:GetChildren()
		check(
			`{kind}: {want} thrown, {want} on the roof`,
			most == want and loaded == want and onRoof() == 0 and not early and not tossed:FindFirstChild("CaughtParcel"),
			`{most} {loaded} {onRoof()} {early}`
		)
		local _, still = keeper()
		check(
			`{kind}: the shopkeeper holds it, throws it and waves`,
			holding == want and still == 0 and left and left < 4 and highest > 5,
			`{holding} {still} {left} {highest}`
		)
		for _, box in tossed:GetChildren() do
			box:Destroy()
		end
		if kind == "MultiDrop" then
			far = RN.LocationById[job.dropoffs[1]]
			vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x - 60, 0.1, far.z))
			Engine.run(20)
			roll(-40, 20, 35)
			cargo = vehicle.model:FindFirstChild("Cargo")
			check("the first door takes one off the stack", cargo and #cargo:GetChildren() == want - 1, cargo and #cargo:GetChildren())
			check("and one is thrown there", tossed:FindFirstChild("ThrownParcel") ~= nil)
		else
			job.dropoffs = { far.id }
			local wait = Toss.throw(job, 1)
			Engine.run(wait + 0.1)
			local box = tossed:FindFirstChild("ThrownParcel")
			local gap = box and (box:GetPivot().Position - Toss.doorstep(far.id, 0)).Magnitude
			check(`{kind}: lands at the door within 2 s`, wait > 0 and wait < 2 and gap and gap < 2, `{wait} {gap}`)
		end
	end

	-- places without a door or a wall: the parcel comes off a pallet, and nowhere else is there one
	for _, id in { "L41", "L42", "L22", "L33", "M98" } do
		remote("CancelJob")
		Engine.run(1.1)
		far = RN.LocationById[id]
		Data.get(player).map = if id:sub(1, 1) == "M" then "Manhaven" else "Pinebrook"
		vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x - 60, 0.1, far.z))
		Delivery.forceNext = "none"
		Delivery.offer(player, "Standard")
		Engine.run(0.2)
		local job = Store.get("Offers").jobs[1]
		job.pickup = id
		remote("AcceptJob", job.id)
		Engine.run(1.5)
		local pallet, from = tossed:FindFirstChild("PickupPallet"), nil
		watch = function()
			local box = tossed:FindFirstChild("CaughtParcel")
			from = from or (box and box:GetPivot().Position)
		end
		roll(-40, 50, 35)
		watch = nil
		local open = far.step == nil -- the test world has no walls, so city blocks are checked in Studio
		local gap = pallet and from and (from - pallet:GetPivot().Position).Magnitude
		check(
			`{id}: {if open then "off a pallet" else "from the building"}`,
			from and (pallet ~= nil) == open and (not open or gap < 9) and keeper() ~= nil,
			`{pallet} {gap}`
		)
	end

	-- the job ends while the parcel is still in the air
	remote("CancelJob")
	Engine.run(1.1)
	far = pickup
	Data.get(player).map = "Pinebrook"
	vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x - 60, 0.1, far.z))
	Delivery.offer(player, "Fragile")
	Engine.run(0.2)
	local last = Store.get("Offers").jobs[1]
	last.pickup = far.id
	remote("AcceptJob", last.id)
	Engine.run(1.5)
	local flew = false
	for x = -20, 20 do
		roll(x, x + 1, 35)
		if tossed:FindFirstChild("CaughtParcel") then
			flew = true
			break
		end
	end
	remote("CancelJob")
	Engine.run(0.3)
	Data.get(player).map = "Pinebrook"
	vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x - 700, 0.1, far.z))
	Engine.run(1.2)
	check("the shopkeeper is gone once out of sight", keeper() == nil)
	check("without a parcel the hat is back on the roof", hatAt() == 0, hatAt())
	check("cancelled in mid-air: the parcel goes", flew and not tossed:FindFirstChild("CaughtParcel"), flew)
	check("no script errors on the way", #Engine.errors == 0, #Engine.errors)
end

-- Roblox takes far things off a player's device and later puts the same objects back, with all that was hung on them
local function streaming()
	print("streaming")
	local CF, Color3, Instance = roblox.CFrame, roblox.Color3, clientEnv.Instance
	local folder = service("Workspace").Vehicles
	local car = Vehicles.get(player).model:Clone()
	for _, item in car.Chassis:GetChildren() do -- what our own car has already been given
		if item:IsA("Attachment") or item:IsA("Trail") or item:IsA("Sound") then
			item:Destroy()
		end
	end
	local plain = #car.Chassis:GetChildren()
	car.Parent = folder
	Engine.run(0.3)
	local dressed = #car.Chassis:GetChildren()
	check("a car that comes near is given its smoke, marks and sound", dressed > plain + 8, dressed)
	for _ = 1, 3 do
		car.Parent = nil
		Engine.run(0.3)
		check("they come off when it streams out", #car.Chassis:GetChildren() == plain, #car.Chassis:GetChildren())
		car.Parent = folder
		Engine.run(0.3)
		check("and there is one set of them when it is back", #car.Chassis:GetChildren() == dressed, #car.Chassis:GetChildren())
	end
	car:Destroy()

	local DARK = { Red = Color3.fromRGB(60, 10, 10), Amber = Color3.fromRGB(60, 40, 10), Green = Color3.fromRGB(10, 60, 20) }
	local group = service("Workspace").City:GetChildren()[2]
	local post = Instance.new("Model")
	post:SetAttribute("Asset", "Signal")
	post:SetAttribute("Base", CF.new(0, 0, 0))
	local lamps = {}
	for name, color in DARK do
		local lamp = Instance.new("Part")
		lamp.Name, lamp.Color = name, color
		lamp.Parent = post
		lamps[name] = lamp
	end
	local function lit(): number
		local count = 0
		for name, lamp in lamps do
			count += if lamp.Color == DARK[name] then 0 else 1
		end
		return count
	end
	post.Parent = group
	local wrong = 0
	for _ = 1, 4 do
		for _ = 1, 9 do -- a whole round of the lights
			Engine.run(2.7)
			wrong += if lit() == 1 then 0 else 1
		end
		post.Parent = nil
		Engine.run(0.6)
		wrong += lit()
		post.Parent = group
		Engine.run(0.6)
	end
	check("a traffic light that comes back still shows one light at a time", wrong == 0, wrong)
	post:Destroy()
end

-- A script error for one player must be felt by nobody else on the server
local function faults()
	print("faults")
	local Events, Deliveries = S("EventService"), S("DeliveryService")
	local others = {}
	for i, name in { "Bad", "Good" } do
		local p = Engine.addPlayer(name, 12 + i, false)
		Engine.fire(service("Players"), "PlayerAdded", p)
		Engine.spawnCharacter(p, Points.player.x + 30 * i, Points.player.z)
		others[i] = p
	end
	local bad, good = others[1], others[2]
	Engine.run(1.5)
	check("both are on a delivery", Deliveries.test(good, "Standard", false) and Deliveries.test(bad, "Standard", false))
	Data.get(good).depot.couriers = 1
	local depot, get, reported, asked = Data.get(bad).depot, Vehicles.get, #Engine.errors, 0
	local clock, bank = Data.get(good).playtime.seconds, Data.get(good).depot.banked
	Data.get(bad).depot = nil
	Vehicles.get = function(p)
		if p == bad then
			error("injected")
		elseif p == good then
			asked += 1
		end
		return get(p)
	end
	Engine.run(6)
	Vehicles.get, Data.get(bad).depot = get, depot
	check("a fault for one player is reported", #Engine.errors > reported + 20, #Engine.errors - reported)
	check("the deliveries of the others go on", asked >= 50, asked)
	check("and so do their clock and their depot", Data.get(good).playtime.seconds >= clock + 5 and Data.get(good).depot.banked > bank)

	local push, begin, begun = Events.push, Events.begin, 0
	Events.begin = function(kind)
		begun += 1
		if begun == 1 then
			Events.push = function() -- the first event cannot be told to anybody
				error("injected")
			end
		end
		begin("RushHour")
	end
	Events.finish()
	Engine.run(30)
	Events.push = push
	local first = begun
	Engine.run(30)
	Events.begin = begin
	check("a fault in one town event is not the end of them all", first >= 1 and begun > first and Events.current() ~= nil, `{first} {begun}`)
	for i = #Engine.errors, reported + 1, -1 do -- made on purpose
		table.remove(Engine.errors, i)
	end
	check("nothing else went wrong", #Engine.errors == 0, Engine.errors[1])
end

local function queueing()
	print("stopping in front of traffic")
	local Traffic, Paths = CL("World", "Traffic"), clientEnv.require(Shared.TrafficPaths)
	local v = Vehicles.get(player)
	-- the straightest stretch, so the line behind the player is a line
	local first
	for _, car in Traffic.cars do
		if car.loop.map == "Pinebrook" then
			for s = 0, car.loop.length, 40 do
				local _, _, h0 = Paths.at(car.loop, s)
				local _, _, h1 = Paths.at(car.loop, s + 110)
				local _, _, h2 = Paths.at(car.loop, s + 220)
				local free = true
				for _, stop in car.loop.stops do
					free = free and (stop.at - s) % car.loop.length > 230
				end
				if free and math.abs(h1 - h0) < 0.02 and math.abs(h2 - h1) < 0.02 then
					first = first or { loop = car.loop, s = s }
				end
			end
		end
	end
	check("there is a straight to stop on", first ~= nil)
	local line = {}
	for _, car in Traffic.cars do
		if first and car.loop == first.loop then
			table.insert(line, car)
			car.s, car.speed, car.waited, car.state = first.s + 130 - #line * 45, 0, 0, "drive"
		end
	end
	local x, z, heading = Paths.at(first.loop, first.s + 170)
	v.model:PivotTo(roblox.CFrame.new(x, v.model:GetPivot().Y, z) * roblox.CFrame.Angles(0, heading, 0))
	v.chassis.AssemblyLinearVelocity = roblox.Vector3.zero
	Engine.run(2)
	local at, moved = v.chassis.Position, 0
	for _ = 1, 25 do
		Engine.run(1)
		moved = math.max(moved, (v.chassis.Position - at).Magnitude)
	end
	check("nobody drives into a player who has stopped", moved < 1 and line[1].state == "drive", moved)
	local gap = (line[1].pose.Position - at).Magnitude - line[1].length / 2
	check("the first car leaves room for the camera", line[1].speed < 1 and gap > 24 and gap < 45, gap)
	local between = (line[2].pose.Position - line[1].pose.Position).Magnitude - (line[1].length + line[2].length) / 2
	check("the next one waits behind it", line[2].speed < 1 and between > 4 and between < 20, between)
	v.model:PivotTo(roblox.CFrame.new(x + 60, v.model:GetPivot().Y, z + 60))
	Engine.run(4)
	check("and they drive on when the player does", line[1].speed > 12, line[1].speed)
end

if half == "raids" then
	raids()
elseif half == "events" then
	moments(false)
elseif half == "chances" then
	moments(true)
elseif half == "invasion" then
	invasion()
elseif half == "throws" then
	queueing()
	throws()
elseif half == "drive" then
	streaming()
elseif half == "faults" then
	faults()
end
if half == "drive" or half == "faults" or half == "raids" or half == "events" or half == "chances" or half == "invasion" or half == "throws" then
	print(`{passed} passed, {failed} failed`)
	process.exit(if failed == 0 then 0 else 1)
end

print("job list")
do
	local phone = player.PlayerGui.Phone
	local uis = service("UserInputService")
	local function key(code)
		Engine.fire(uis, "InputBegan", { KeyCode = code, UserInputType = roblox.Enum.UserInputType.Keyboard }, false)
		Engine.run(0.6)
	end
	key(roblox.Enum.KeyCode.N)
	local card = phone:FindFirstChild("Accept", true)
	check("N opens the job list", Store.get("PhoneOpen") and card ~= nil)
	check("and takes no job by itself", not Store.get("Delivery"))
	key(roblox.Enum.KeyCode.N)
	check("N again closes it", not Store.get("PhoneOpen") and not Store.get("Delivery"))
	key(roblox.Enum.KeyCode.N)
	Engine.fire(phone:FindFirstChild("Accept", true), "Activated")
	Engine.run(0.6)
	check("choosing a card takes that job", Store.get("Delivery") ~= nil and not Store.get("PhoneOpen"))
	local arrows = 0
	for _, item in player.PlayerGui.Coach:GetChildren() do
		if item.Name == "Arrow" and item.Visible then
			arrows += 1
		end
	end
	check("never more than one arrow on a menu button", arrows <= 1, arrows)
	local streak = Data.get(player).streak
	remote("CancelJob")
	Data.get(player).streak = streak -- cancelling is tested further on
	Engine.run(1)
end

print("security")
local ok = remote("AcceptJob", "J999999")
check("unknown job refused", not ok)
Engine.run(1)
check("junk arguments refused", not remote("AcceptJob", { evil = true }))
Engine.run(1)
local offer = Store.get("Offers").jobs[1]
check("accept works", remote("AcceptJob", offer.id))
Engine.run(1)
check("second job refused while active", not remote("AcceptJob", offer.id))
Engine.run(1)
-- teleport straight to the pickup: must not load before the trip is physically possible
local RN = serverEnv.require(Shared.RoadNetwork)
local from = vehicle.chassis.Position
local far, farD
for id, l in RN.LocationById do
	local d = math.abs(math.sqrt((l.x - from.X) ^ 2 + (l.z - from.Z) ^ 2) - 800) -- a fair way off, but not across the whole map
	if not farD or d < farD then
		far, farD = l, d
	end
end
offer.pickup = far.id -- same table as the server's copy in this harness
vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x, 0.1, far.z))
vehicle.chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.zero
Engine.run(3)
check("teleporting does not load the parcel", Store.get("Delivery").stage == "ToPickup", Store.get("Delivery").stage)
local watch = nil -- called after every step of a roll
-- rolls along x past the middle of the ring, from one offset to the other
local function roll(fromX, toX, speed)
	local x = fromX
	while x < toX do
		x += speed / 60
		vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x + x, 0.1, far.z) * Engine.roblox.CFrame.Angles(0, -math.pi / 2, 0))
		vehicle.chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.new(speed, 0, 0)
		Engine.step(1 / 60)
		if watch then
			watch()
		end
	end
end
vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x - 60, 0.1, far.z))
Engine.run(14)
roll(-60, 60, 90)
check("racing through the ring does not load", Store.get("Delivery").stage == "ToPickup", Store.get("Delivery").stage)
local tossed = service("Workspace").ThrownParcels
local function onRoof() -- how much of the parcel on the car is hidden, or nil without one
	for _, part in vehicle.model:FindFirstChild("Cargo") and vehicle.model.Cargo:GetDescendants() or {} do
		if part:IsA("BasePart") then
			return part.LocalTransparencyModifier
		end
	end
	return nil
end
local leftDoor, hiddenOnRoof, lastGap = false, true, math.huge
local pickupDoor = clientEnv.require(Client.World.ParcelToss).doorstep(far.id, 0)
local lowest = 0 -- how fast the car is pushed down when it lands
watch = function()
	local box = tossed:FindFirstChild("CaughtParcel")
	if box then
		local roof = (vehicle.model:GetPivot() * serverEnv.require(Shared.Parcels).spot(vehicle.stats.id)).Position
		leftDoor = leftDoor or (box:GetPivot().Position - pickupDoor).Magnitude < 7
		hiddenOnRoof = hiddenOnRoof and onRoof() ~= 0
		lastGap = (box:GetPivot().Position - roof).Magnitude
	end
	lowest = math.min(lowest, vehicle.chassis.AssemblyLinearVelocity.Y)
end
roll(-40, 40, 35)
check("rolling through the ring loads without stopping", Store.get("Delivery").stage == "ToDropoff", Store.get("Delivery").stage)
roll(40, 75, 35)
watch = nil
check("the parcel comes out of the door", leftDoor)
check("it is not on the roof until it lands there", hiddenOnRoof)
check("it catches up with the moving car", lastGap < 4, lastGap)
check("the car dips under it", lowest < -4, lowest)
check("then the one on the roof takes over", onRoof() == 0 and not tossed:FindFirstChild("CaughtParcel"), onRoof())
Engine.run(1)
local streakBefore = Data.get(player).streak
check("cancel", remote("CancelJob") and Data.get(player).streak == 0 and streakBefore > 0)
check("cancel removes cargo", vehicle.model:FindFirstChild("Cargo") == nil)
check("cannot refresh instantly", not remote("RefreshJobs"))
Engine.run(1)
roll(-60, -59, 30)
offer = Store.get("Offers").jobs[1]
offer.pickup = far.id
check("accept again", remote("AcceptJob", offer.id))
roll(-40, -13, 30) -- a third of a second inside
local started = Store.get("Delivery").loading
roll(-30, -26, 20) -- raiders shove it out for a moment
local waiting = Store.get("Delivery").stage
roll(-23, -10, 30) -- and it only needs the rest of the time
check(
	"a shove out of the ring does not start the loading again",
	started and waiting == "ToPickup" and Store.get("Delivery").stage == "ToDropoff",
	`{started} {waiting} {Store.get("Delivery").stage}`
)
Engine.run(1)
remote("CancelJob")

print("garage")
local data = Data.get(player)
local Garage, Workshop = CL("UI", "Garage"), CL("World", "Workshop")
local garageGui = player.PlayerGui.Garage
local function press(name)
	local button = garageGui:FindFirstChild(name, true)
	assert(button, `no button {name}`)
	Engine.fire(button, "Activated")
	Engine.run(0.6)
end
local function says()
	local button = garageGui:FindFirstChild("Main", true)
	return button and button.Label.Text or ""
end
data.cash = 3999
Economy.pushProfile(player)
keys.W = true
Engine.run(2)
local rolling = vehicle.chassis.AssemblyLinearVelocity.Magnitude
Garage.open()
Engine.run(3)
keys.W = false
check(
	"opens anywhere, and the car brakes by itself",
	rolling > 25 and vehicle.chassis.AssemblyLinearVelocity.Magnitude < 1,
	vehicle.chassis.AssemblyLinearVelocity.Magnitude
)
check("other screens are out of the way", garageGui.Enabled and not player.PlayerGui.Hud.Enabled and not player.PlayerGui.Controls.Enabled)
check("the car is on the turntable", Workshop.showing() == "Hatchback", Workshop.showing())
press("HomeCars")
press("DeliveryVan")
check("a car can be looked at before buying", Workshop.showing() == "DeliveryVan" and not data.owned.DeliveryVan)
check("£1 short: the button says so", says():find("£1 to go") ~= nil, says())
check("cannot buy when £1 short", not remote("BuyVehicle", "DeliveryVan"))
data.cash = 4100
Economy.pushProfile(player)
Engine.run(1)
check("the price is on the button", says():find("£4,000") ~= nil, says())
press("Main")
check("bought from the menu, charged exactly once", data.cash == 100 and data.owned.DeliveryVan)
Engine.run(1.5)
vehicle = Vehicles.get(player)
check(
	"and driven at once, without leaving the garage",
	vehicle.stats.id == "DeliveryVan" and Drive.ride and Drive.ride.id == "DeliveryVan" and Garage.page() == "Cars",
	vehicle.stats.id
)
check("with the driving buttons still out of the way", not player.PlayerGui.Controls.Enabled)
press("mine")
check("my cars shows only those owned", garageGui.Row:FindFirstChild("Hatchback") ~= nil and garageGui.Row:FindFirstChild("Supercar") == nil)
Engine.run(3)
press("Hatchback")
check("another owned car can be switched to", says():find("Switch to") ~= nil, says())
press("Main")
Engine.run(1.5)
vehicle = Vehicles.get(player)
check("and that switches the real car", vehicle.stats.id == "Hatchback" and Drive.ride and Drive.ride.id == "Hatchback" and not garageGui.Enabled)
check("and the driving buttons are back", player.PlayerGui.Controls.Enabled)
Garage.open()
Engine.run(1)
press("HomeCars")
check("there is a scroll bar for the later cars", garageGui.Scroll.Visible and garageGui.Scroll.Track.Thumb.Size.X.Scale < 0.6)
press("Back")
press("HomePerformance")
data.cash = 10
Economy.pushProfile(player)
Engine.run(0.3)
do -- the real meshes are missing here, so stand a block in for one, modelled from the ground up like they are
	local block = Engine.make("Part")
	block.Size, block.CFrame = Engine.roblox.Vector3.new(2, 2, 2), Engine.roblox.CFrame.new(0, 1, 0)
	block.Parent = service("ReplicatedStorage").Assets.Parts.Engine2
end
press("Engine2")
check(
	"parts can be looked at early",
	garageGui:FindFirstChild("Engine2", true) ~= nil and (data.upgrades.Hatchback == nil or data.upgrades.Hatchback.Engine ~= 2)
)
do
	local low = math.huge
	for _, piece in service("Workspace").Workshop.Engine2:GetDescendants() do
		if piece:IsA("BasePart") then
			local cf, size = piece.CFrame, piece.Size
			local half = math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.RightVector.Y) * size.X + math.abs(cf.LookVector.Y) * size.Z
			low = math.min(low, cf.Y - half / 2)
		end
	end
	check("the part stands on its stand, not in it", math.abs(low - 1401.2) < 0.15, low)
end
check("stages come in order", says():find("stage 1 first") ~= nil, says())
press("Back")
press("HomeBody")
press("spoiler")
local wing = garageGui.Row:GetChildren()
for _, card in wing do
	if card.ClassName == "TextButton" and card.Name ~= "Factory" then
		Engine.fire(card, "Activated")
		Engine.run(0.6)
		break
	end
end
local onShow = Workshop.model()
check("a spoiler is tried on without buying it", onShow and onShow:FindFirstChild("Kit_spoiler", true) ~= nil and not (data.styles.Hatchback or {}).spoiler)
check("and not on the real car", vehicle.model:FindFirstChild("Kit_spoiler", true) == nil)
Garage.close()
Engine.run(0.5)
check("closing brings everything back", not garageGui.Enabled and player.PlayerGui.Hud.Enabled and Store.get("GarageOpen") == false)
check("no script errors in the garage", #Engine.errors == 0)
Engine.run(1)
check("cannot buy twice", not remote("BuyVehicle", "DeliveryVan"))
Engine.run(1)
check("gamepass car not buyable with cash", not remote("BuyVehicle", "VoltEV"))
check("spawn unowned refused", not remote("SpawnVehicle", "Supercar"))
Engine.run(4)
check("spawn van and get seated", remote("SpawnVehicle", "DeliveryVan"))
Engine.run(1)
vehicle = Vehicles.get(player)
check("driving the van", vehicle.stats.id == "DeliveryVan" and Drive.ride and Drive.ride.id == "DeliveryVan")
data.cash = 5000
check("upgrade", remote("BuyUpgrade", "DeliveryVan", "Engine") and data.upgrades.DeliveryVan.Engine == 1 and data.cash < 5000)
Engine.run(0.5)
check("upgrade reaches the physics", Drive.ride.stats.topSpeed > 88)
local gripBefore = Drive.ride.live.grip
check(
	"tyre upgrade reaches the physics at once",
	remote("BuyUpgrade", "DeliveryVan", "Tyres") and (Engine.run(0.5) or true) and Drive.ride.live.grip > gripBefore
)
Engine.run(0.5)
check("bad upgrade refused", not remote("BuyUpgrade", "DeliveryVan", "Wings"))
local before = data.cash
check("restyle", remote("Restyle", "DeliveryVan", { paint = "D63430", wheels = 7, glow = "3ce1ff" }) and data.styles.DeliveryVan.paint == "d63430")
check("restyle charged once for the lot", before - data.cash == 250 + serverEnv.require(Shared.StyleConfig).cost("wheels", 7) + 1500, before - data.cash)
local painted = vehicle.model.Body.Paint
Engine.run(0.5)
data.cash = 9000
before = data.cash
check("spoiler bought and fitted", remote("Restyle", "DeliveryVan", { topper = 1, bumper = 1 }) and data.cash < before)
check("body kit is on the real car", vehicle.model:FindFirstChild("Kit_topper", true) ~= nil and vehicle.model:FindFirstChild("Kit_bumper", true) ~= nil)
check("new paint is on the car", painted.Color:ToHex() == "d63430" and vehicle.model:FindFirstChild("Underglow") ~= nil)
Engine.run(0.5)
check("same look refused", not remote("Restyle", "DeliveryVan", { paint = "d63430" }))
do
	local lamps, solid = 0, 0
	for _, object in vehicle.model.Underglow:GetDescendants() do
		lamps += if object:IsA("PointLight") then 1 else 0
		solid += if object:IsA("BasePart") and object.Transparency < 1 then 1 else 0
	end
	check("underglow is lamps, with nothing solid to see", lamps == 4 and solid == 0, `{lamps} {solid}`)
	local Glow = CL("Drive", "Underglow")
	local smooth, last = true, 1
	for x = 0, 8, 0.1 do
		local now = Glow.falloff(x, 0)
		smooth = smooth and now <= last and last - now < 0.08
		last = now
	end
	check("its light on the road dies away smoothly to nothing", smooth and last == 0, last)
end
Engine.run(0.5)
for _, bad in { { paint = "zzzzzz" }, { wheels = 99 }, { wheels = 1.5 }, { cash = 5 }, { tint = 0 / 0 }, { paint = {} }, "red" } do
	if remote("Restyle", "DeliveryVan", bad) then
		check("bad style refused", false)
	end
	Engine.run(0.3)
end
check("someone else's car refused", not remote("Restyle", "Supercar", { paint = "d63430" }))
Engine.run(0.5)
before = data.cash
check("back to factory is free", remote("Restyle", "DeliveryVan", { paint = "", glow = "" }) and data.cash == before and data.styles.DeliveryVan.paint == nil)
check("a bought look is kept", data.looks["paint:d63430"] and data.looks["wheels:7"] and data.looks["glow:3ce1ff"])
Engine.run(0.5)
check("and costs nothing the second time", remote("Restyle", "DeliveryVan", { paint = "d63430", glow = "3ce1ff" }) and data.cash == before)
Engine.run(0.5)
check(
	"on any of the player's cars",
	remote("Restyle", "Hatchback", { wheels = 7, paint = "d63430" }) and data.cash == before and data.styles.Hatchback.wheels == 7
)
do
	local again = Data.reconcile({ looks = { ["wheels:7"] = true, ["wheels:99"] = true, ["cash:5"] = true }, styles = { Hatchback = { wrap = 3 } } })
	check("bought looks are saved, made-up ones are not", again.looks["wheels:7"] and not again.looks["wheels:99"] and not again.looks["cash:5"])
	check("a look already on a car counts as bought", again.looks["wrap:3"])
end
Engine.run(0.5)
remote("Restyle", "DeliveryVan", { paint = "", glow = "" })
data.styles.Hatchback = nil
check("underglow comes off", vehicle.model:FindFirstChild("Underglow") == nil and vehicle.model.Body.Paint.Color:ToHex() ~= "d63430")
data.styles.DeliveryVan.paint = "22aa55"
Engine.run(0.5)
do
	check("there is no way to ask to get out", service("ReplicatedStorage").Remotes:FindFirstChild("ExitVehicle") == nil)
	check(
		"and nothing to press",
		player.PlayerGui.Controls:FindFirstChild("GetOut", true) == nil and vehicle.model:FindFirstChildWhichIsA("ProximityPrompt", true) == nil
	)
	check("reset while driving", remote("ResetVehicle"))
	Engine.run(1)
	check("still driving after it", Drive.ride ~= nil and not vehicle.chassis.Anchored)
	local function driving()
		local car, humanoid = Vehicles.get(player), player.Character:FindFirstChildOfClass("Humanoid")
		return car ~= nil and car.seat.Occupant == humanoid and Drive.ride ~= nil and Drive.ride.model == car.model and not car.chassis.Anchored
	end
	local function pressR()
		Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = roblox.Enum.KeyCode.R, UserInputType = roblox.Enum.UserInputType.Keyboard }, false)
		Engine.run(2)
	end
	Engine.run(4) -- the cooldown
	Engine.unseat(player.Character:FindFirstChildOfClass("Humanoid"))
	Engine.run(5)
	check("thrown out: the car parks and the prompt says how to get back", vehicle.chassis.Anchored and Drive.ride == nil and lesson() == "back", lesson())
	check("the reset button is still there", player.PlayerGui.Controls.Enabled and player.PlayerGui.Controls:FindFirstChild("Reset", true).Visible)
	pressR()
	check("reset puts them back in", driving())
	Engine.run(4)
	Engine.unseat(player.Character:FindFirstChildOfClass("Humanoid"))
	player.Character:PivotTo(roblox.CFrame.new(900, 40, -900))
	Engine.run(0.5)
	pressR()
	check("also from the other side of the map", driving())
	Engine.run(4)
	Vehicles.remove(player)
	Engine.run(0.5)
	pressR()
	check("also when the car itself is gone", driving() and Vehicles.get(player).stats.id == "DeliveryVan")
	Engine.run(4)
	check("also when only their own computer thinks they are out", remote("ResetVehicle", true))
	Engine.run(1.5)
	check("and they drive on", driving())
	vehicle = Vehicles.get(player)
end

print("stages")
do
	local levels = data.upgrades.DeliveryVan
	for part in levels do
		levels[part] = nil
	end
	data.cash = 1e6
	local paid = {}
	for i = 1, 4 do
		local cash = data.cash
		local bought = remote("BuyUpgrade", "DeliveryVan", "Suspension")
		paid[i] = if bought then cash - data.cash else 0
		Engine.run(0.6)
	end
	check("three stages, each dearer, then no more", paid[1] > 0 and paid[2] > paid[1] and paid[3] > paid[2] and paid[4] == 0, table.concat(paid, " "))
	local old = Data.reconcile({ version = 1, cash = 5, owned = { Hatchback = true }, upgrades = { Hatchback = { Engine = 5, Tyres = 1, Brakes = 0 } } })
	check("saves with the old five levels become stages", old.version == 2 and old.upgrades.Hatchback.Engine == 3 and old.upgrades.Hatchback.Tyres == 1)
	local new = Data.reconcile(old)
	levels.Engine, levels.Suspension = 1, nil
	check("and are only converted once", new.upgrades.Hatchback.Engine == 3 and new.upgrades.Hatchback.Tyres == 1)
end

print("daily calendar")
do
	local Calendar = CL("UI", "DailyRewards")
	local before = table.clone(data.daily)
	Calendar.open()
	Engine.run(0.5)
	local gui = player.PlayerGui.DailyRewards
	check("eight days on one screen", gui.Enabled and gui:FindFirstChild("Day8", true) ~= nil and gui:FindFirstChild("Day9", true) == nil)
	local cash, slot = data.cash, Store.get("Rewards").dailySlot
	local prize = Store.get("Rewards").daily[slot]
	Engine.fire(gui:FindFirstChild("ClaimDaily", true), "Activated")
	Engine.run(1)
	check("claiming pays what the card said", data.cash - cash >= prize.cash and not Store.get("Rewards").dailyClaimable, data.cash - cash)
	data.daily.day, data.daily.index = data.daily.day - 3, 7 -- three days away
	data.owned.Ladybird = nil
	Quests.push(player)
	Engine.run(1)
	local big = Store.get("Rewards").daily[8]
	check("a missed day costs nothing", Store.get("Rewards").dailySlot == 8 and big.car ~= nil)
	check("day 8 gives the car", remote("ClaimDaily") and data.owned[big.car] == true)
	Calendar.close()
	Engine.run(0.3)
	check("closes", not gui.Enabled and player.PlayerGui.Hud.Enabled)
	data.owned[big.car] = nil
	data.daily.day, data.daily.index = before.day, before.index -- the checks further down start from day 1
	Quests.push(player)
end

print("map")
do
	local Map = CL("UI", "MapScreen")
	Map.open()
	Engine.run(0.5)
	local names = 0
	for _, d in player.PlayerGui.Map.Window.World:GetChildren() do
		names += if d.ClassName == "TextLabel" then 1 else 0
	end
	check("full map with its districts", player.PlayerGui.Map.Enabled and names == #serverEnv.require(Shared.CityData).Districts, names)
	Map.close()
	Engine.run(0.3)
	check("closes again", not player.PlayerGui.Map.Enabled and player.PlayerGui.Minimap.Enabled)
end

print("maps screen")
do
	local Maps = CL("UI", "Maps")
	Maps.open()
	Engine.run(0.5)
	local gui, cards = player.PlayerGui.Maps, 0
	for _, map in serverEnv.require(Shared.MapConfig).List do
		for _, d in gui:GetDescendants() do
			if d.ClassName == "TextLabel" and d.Text:lower() == map.name:lower() then
				cards += 1
				break
			end
		end
	end
	check("both maps have a card", gui.Enabled and cards == #serverEnv.require(Shared.MapConfig).List, cards)
	Maps.close()
	Engine.run(0.3)
	check("maps close again", not gui.Enabled)
end

print("results")
do
	local Results, VS = CL("UI", "Results"), serverEnv.require(Shared.VehicleStats)
	local car, cash = data.equipped, data.cash
	local old, all, count = data.upgrades[car], data.upgrades, data.deliveries
	-- somebody who has never fitted a part is sent to the garage and led through it
	local screens = player.PlayerGui
	data.upgrades, data.cash, data.deliveries = {}, 5000, 1
	Economy.pushProfile(player)
	Engine.run(0.5)
	Results.show(Store.get("Completed"))
	Engine.run(4)
	check(
		"the first part cannot be bought from the results",
		screens.Results:FindFirstChild("QuickBuy", true) == nil and screens.Results:FindFirstChild("NextJob", true) == nil and Coach.step.id == "visit"
	)
	Engine.fire(screens.Results:FindFirstChild("ToGarage", true), "Activated")
	Engine.run(1.5)
	local Garage = CL("UI", "Garage")
	check("its button opens the garage", not Results.isOpen() and Garage.page() == "Home" and Coach.step.id == "parts", Coach.step and Coach.step.id)
	Engine.fire(screens.Garage:FindFirstChild("HomePerformance", true), "Activated")
	Engine.run(1.5)
	check("which points at the buy button", Garage.page() == "Performance" and Coach.step.id == "upgrade", Coach.step and Coach.step.id)
	Engine.fire(screens.Garage:FindFirstChild("Main", true), "Activated")
	Engine.run(2.5)
	check("then at the way out", data.cash < 5000 and Coach.step.id == "leave", Coach.step and Coach.step.id)
	Engine.run(9)
	Garage.close()
	Engine.run(1.5)
	check("nobody is called stuck after a while in the garage", not Coach.step or Coach.step.id ~= "stuck", Coach.step and Coach.step.id)
	data.upgrades, data.deliveries = all, count
	data.upgrades[car] = { Engine = 1 }
	data.cash = 1e6
	Economy.pushProfile(player)
	Engine.run(0.5)
	Results.show(Store.get("Completed"))
	Engine.run(4)
	local gui = player.PlayerGui.Results
	local Goals = serverEnv.require(Shared.GoalConfig)
	local wantedCar, better = Goals.nextCar({ owned = data.owned, cash = 0 })
	local dearest = nil
	for _, stats in serverEnv.require(Shared.VehicleConfig).List do
		if not stats.pass and not data.owned[stats.id] and stats.price <= data.cash and (not dearest or stats.price > dearest.price) then
			dearest = stats
		end
	end
	local rich = Results.next(Store.get("Profile"))
	check(
		"with money for several cars, the dearest of them comes before any part",
		better and dearest.price > wantedCar.price and rich.kind == "car" and rich.id == dearest.id,
		rich.id
	)
	local maxed = {}
	for _, id in VS.UpgradeOrder do
		maxed[id] = VS.MaxUpgrade
	end
	local function maxedWith(money)
		return Results.next({ owned = data.owned, equipped = car, upgrades = { [car] = maxed }, cash = money })
	end
	check("a maxed out car is offered the next car to save for", maxedWith(0).id == wantedCar.id, maxedWith(0).id)
	check("or the dearest there is money for", maxedWith(data.cash).id == dearest.id, maxedWith(data.cash).id)
	data.cash = wantedCar.price - 1
	Economy.pushProfile(player)
	Engine.run(0.5)
	local start = data.cash
	local first = Results.next(Store.get("Profile"))
	check("results are up with the pay counted", gui.Enabled and gui:FindFirstChild("Amount", true).Text ~= "£0", gui:FindFirstChild("Amount", true).Text)
	check("the cheapest part is offered first", first.kind == "part" and first.price == VS.upgradeCost(car, 1), first.price)
	Engine.fire(gui:FindFirstChild("QuickBuy", true), "Activated")
	Engine.run(1.5)
	check("after that, quick buy fits it and takes the price", (data.upgrades[car] or {})[first.id] == 1 and data.cash == start - first.price)
	local second = Results.next(Store.get("Profile"))
	check("then the next one is on offer", gui.Enabled and (second.id ~= first.id or second.stage == 2) and gui:FindFirstChild("QuickBuy", true).Parent ~= nil)
	data.cash = 1
	Economy.pushProfile(player)
	Engine.run(0.5)
	Engine.fire(gui:FindFirstChild("QuickBuy", true), "Activated")
	Engine.run(1)
	check("too little cash buys nothing", data.cash == 1 and (second.stage == 2 or (data.upgrades[car] or {})[second.id] == nil))
	data.cash = wantedCar.price + 5
	Economy.pushProfile(player)
	Engine.run(0.5)
	Engine.fire(gui:FindFirstChild("QuickBuy", true), "Activated")
	Engine.run(1.5)
	check("the car is bought and driven from there", data.owned[wantedCar.id] and data.equipped == wantedCar.id and data.cash == 5, data.equipped)
	data.owned[wantedCar.id], data.equipped = nil, car
	Vehicles.spawn(player, car, true)
	vehicle = Vehicles.get(player)
	check("and the old one can be driven again", vehicle.stats.id == car, vehicle.stats.id)
	Results.close()
	Engine.run(0.3)
	check("results close", not gui.Enabled)
	data.upgrades[car], data.cash = old, cash
	Economy.pushProfile(player)
	Engine.run(1)
end

print("speedway")
do
	local Track, City = serverEnv.require(Shared.SpeedwayConfig), serverEnv.require(Shared.CityData)
	local gates = Track.Gates
	check("a whole lap of gates", #gates == Track.Checkpoints + 2 and Track.Length > 2500, `{#gates} gates, {Track.Length} studs`)
	local strays = 0
	for _, gate in gates do
		local gap = math.huge
		for i, p in City.Track.points do
			local q = City.Track.points[i % #City.Track.points + 1]
			local dx, dz = q.x - p.x, q.z - p.z
			local t = math.clamp(((gate.x - p.x) * dx + (gate.z - p.z) * dz) / (dx * dx + dz * dz), 0, 1)
			gap = math.min(gap, math.sqrt((p.x + dx * t - gate.x) ^ 2 + (p.z + dz * t - gate.z) ^ 2))
		end
		strays += if gap > 2 then 1 else 0
	end
	check("all of them on the track", strays == 0, strays)
	check("refused away from the line", not remote("TimeTrial"))
	local car = Vehicles.get(player)
	local home = car.model:GetPivot()
	local function put(gate, back)
		local x, z = gate.x + gate.dx * back, gate.z + gate.dz * back
		car.model:PivotTo(Engine.roblox.CFrame.lookAt(Engine.roblox.Vector3.new(x, 0.1, z), Engine.roblox.Vector3.new(x + gate.dx, 0.1, z + gate.dz)))
		car.chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.zero
	end
	put(gates[1], -40)
	Engine.run(1.2)
	check("offered beside the line", player.PlayerGui.Speedway.Offer.Visible)
	check("starts", remote("TimeTrial") and Store.get("Speedway").active)
	Engine.run(1.2)
	check("the clock waits for the line", Store.get("Speedway").startedAt == 0)
	put(gates[1], 4)
	Engine.run(0.2)
	check("and starts there", Store.get("Speedway").startedAt > 0 and Store.get("Speedway").next == 2)
	put(gates[2], 0)
	Engine.run(0.3)
	check("jumping ahead ends the run", not Store.get("Speedway").active)
	put(gates[1], -40)
	Engine.run(1.2)
	assert(remote("TimeTrial"))
	put(gates[1], 4)
	Engine.run(0.2)
	local leg = Track.Length / (#gates - 1) / (car.stats.topSpeed * 0.8)
	local cash = data.cash
	for i = 2, #gates do
		Engine.run(leg)
		put(gates[i], 3)
		Engine.run(0.1)
	end
	Engine.run(0.3)
	local result = Store.get("LapResult")
	check(
		"a quick lap wins gold and pays once",
		result and result.medal == 3 and result.cash > 0 and data.cash - cash >= result.cash,
		result and result.seconds
	)
	check("the medal is kept", data.speedway.medal == 3 and data.speedway.best > 0)
	car.model:PivotTo(home)
	Engine.run(1)
end
check("no script errors in the new screens", #Engine.errors == 0)

print("first new car")
do
	local d = Data.get(player)
	local owned, cash, goals = d.owned, d.cash, d.goalsDone
	d.owned, d.cash, d.goalsDone = { Hatchback = true }, 6000, 3
	Economy.pushProfile(player)
	Engine.run(0.2)
	local shown = player.PlayerGui.Hud.Delivery.Detail.Text
	check("the line at the top offers it over any goal", shown:find("YOU CAN AFFORD", 1, true) ~= nil, shown)
	d.owned, d.cash, d.goalsDone = owned, cash, goals
	Economy.pushProfile(player)
	Engine.run(0.2)
end

print("starter goals")
do
	local d = Data.get(player)
	check("first delivery goal paid", d.goalsDone >= 1, d.goalsDone)
	local goals = serverEnv.require(Shared.GoalConfig).List
	d.goalsDone, d.raidsEscaped = 0, 0
	local before, owed = d.cash, 0
	Economy.pushProfile(player)
	Engine.run(0.2)
	for i = 1, d.goalsDone do
		owed += goals[i].cash
	end
	check("finished goals pay once each, in order", d.goalsDone > 0 and d.cash - before == owed, d.cash - before)
	before = d.cash
	Economy.pushProfile(player)
	check("and never again", d.cash == before)
	check("HUD shows the goal", Store.get("Profile").goalsDone == d.goalsDone)
	Engine.skip(160) -- past the cooldown
	check("first chase is guaranteed, and gentle", Raids.firstDue(player) and Raids.send(player, function() end) and Raids.isActive(player))
	Raids.stop(player)
	d.raidsEscaped = 1
end

print("notices")
do
	local Toasts = CL("UI", "Toasts")
	local texts, most = {}, 0
	Engine.run(8) -- let earlier ones clear
	for i = 1, 5 do
		Toasts.notice(`Queued {i}`, "body", "good")
	end
	for _ = 1, 40 do
		Engine.run(0.25)
		local now = 0
		for _, d in player.PlayerGui.Toasts:GetDescendants() do
			if d.ClassName == "TextLabel" and d.Text:find("^QUEUED") then
				texts[d.Text] = true
				now += 1
			end
		end
		most = math.max(most, now)
	end
	local seen = 0
	for _ in texts do
		seen += 1
	end
	check("a burst of notices is all shown, three at a time", seen == 5 and most == 3, `{seen} seen, {most} at once`)
end

print("arrows")
do
	local V3, CF = Engine.roblox.Vector3, Engine.roblox.CFrame
	local home = vehicle.model:GetPivot()
	-- nearest visible arrow in front of the car, wherever the car is and whichever way it faces
	local function ahead(x, z, facing, anyway)
		vehicle.model:PivotTo(CF.new(x, 1.5, z) * CF.Angles(0, facing, 0))
		Navigator.setOverride({ x = 700, z = 0, name = "x", color = Engine.roblox.Color3.new(1, 1, 1), radius = 5 })
		Engine.run(0.6)
		local cf, best = vehicle.model:GetPivot(), math.huge
		for _, arm in service("Workspace").Navigation:GetChildren() do
			if arm.Name == "Chevron" and arm.Transparency < 1 then
				local at = cf:PointToObjectSpace(arm.Position)
				if at.Z < 0 or anyway then
					best = math.min(best, at.Magnitude)
				end
			end
		end
		return best
	end
	local east, west = ahead(120, -11, -math.pi / 2), ahead(120, -11, math.pi / 2)
	check("arrows start at the car, on the way", east < 32, east)
	check("and in front of it when the way is behind", west < 32, west)
	local field = ahead(120, -75, math.pi / 2, true)
	check("and off the road", field < 32 and (V3.new(Navigator.path[1].x - 120, 0, Navigator.path[1].z + 75)).Magnitude < 25, field)
	Navigator.setOverride(nil)
	vehicle.model:PivotTo(home)
	Engine.run(1)
end

data.deliveries, data.xp = 10, 5000
Economy.pushProfile(player)
if not half then
	raids()
	moments()
	invasion()
end

print("events")
Events.begin("CrateDrop")
Engine.run(0.3)
local crate = Store.get("TownEvent").crates[1]
do
	local closest = math.huge
	for _ = 1, 20 do
		Events.finish()
		Events.begin("CrateDrop")
		local list = Events.current().crates
		for i, a in list do
			for k = i + 1, #list do
				if a.map == list[k].map then
					closest = math.min(closest, math.sqrt((a.x - list[k].x) ^ 2 + (a.z - list[k].z) ^ 2))
				end
			end
		end
	end
	check(string.format("crates are spread out: never closer than %.0f studs", closest), closest > 380)
	Engine.run(0.3)
	crate = Store.get("TownEvent").crates[1]
end
check("crates announced", crate ~= nil)
vehicle = Vehicles.get(player)
vehicle.model:PivotTo(Engine.roblox.CFrame.new(crate.x, 0.1, crate.z))
local c0, n0 = data.cash, #Store.get("TownEvent").crates
Events.step()
Engine.run(0.3)
check("crate pays the first to arrive", data.cash > c0 and #Store.get("TownEvent").crates == n0 - 1)
Events.begin("RushHour")
do
	local said = false
	for _ = 1, 24 do -- notices take turns, three at a time
		Engine.run(0.5)
		for _, item in player.PlayerGui.Toasts:GetDescendants() do
			said = said or (item.ClassName == "TextLabel" and item.Text:upper() == "RUSH HOUR!")
		end
	end
	check("an event is announced as a notification", said)
	local config = serverEnv.require(Shared.EventConfig)
	local longest = 0
	for _, def in config.Town do
		longest = math.max(longest, def.duration)
	end
	check("every event ends before the next is due", config.Every == 210 and longest < config.Every, longest)
end
check("rush hour multiplier", Events.multipliers("Shop")[1].factor == 1.5)
Events.finish()

print("dev tools")
check(
	"inert outside Studio",
	(function()
		local cash = data.cash
		service("Workspace"):SetAttribute("Dev", "cash 500")
		Engine.run(0.2)
		return data.cash == cash
	end)()
)
service("Workspace"):SetAttribute("Dev", nil)
Engine.studio = true
S("DevTools").start()
local devCash = data.cash
service("Workspace"):SetAttribute("Dev", "cash 500")
Engine.run(0.2)
check("cash command", data.cash == devCash + 500, data.cash - devCash)
service("Workspace"):SetAttribute("Dev", "event RushHour")
Engine.run(0.2)
check("event command", Store.get("TownEvent") and Store.get("TownEvent").kind == "RushHour")
Events.finish()
local devRemote = service("ReplicatedStorage").Remotes:FindFirstChild("DevCommand")
check("a command typed on the client side is passed on", devRemote ~= nil)
Engine.studio = false

print("depot")
data.cash, data.xp = 37000, 0
Economy.pushProfile(player)
check("depot locked at level 1", not remote("HireCourier"))
data.xp = 5000
Engine.run(0.5)
check("hire charges the listed price", remote("HireCourier") and data.cash == 22000 and data.depot.couriers == 1, data.cash)
Engine.run(0.5)
check("second courier costs more", remote("HireCourier") and data.cash == 1750, data.cash)
Engine.run(0.5)
check("cannot hire without cash", not remote("HireCourier"))
Engine.skip(120)
Engine.run(5)
c0 = data.cash
check("couriers earn at the stated rate", data.depot.banked > 0 and data.depot.banked <= 2 * 30 * 3, data.depot.banked)
check("collect pays the safe out once", remote("CollectDepot") and data.cash > c0 and data.depot.banked < 1)
Engine.run(0.6)
data.depot.banked, data.depot.seen = 0, os.time() - 100 * 3600
S("DepotService").addPlayer(player)
check("offline pay is capped", math.abs(data.depot.banked - 3600) < 1, data.depot.banked)
data.depot.banked, data.depot.seen = 0, data.depot.seen + 9999
S("DepotService").addPlayer(player)
check("clock going backwards pays nothing", data.depot.banked == 0)
Events.begin("Rain")
Engine.run(0.3)
check("rain pays extra", Events.multipliers("Shop")[1].factor == 1.3)
Events.finish()

print("rewards")
c0 = data.cash
check("daily claim", remote("ClaimDaily") and data.cash > c0)
Engine.run(1)
check("daily claim only once", not remote("ClaimDaily"))
Engine.dayOffset = 1
Engine.run(1)
check("next day advances the calendar", remote("ClaimDaily") and data.daily.index == 2)
Engine.dayOffset = 9
Engine.run(1)
check("a long break keeps your place", remote("ClaimDaily") and data.daily.index == 3)
check("quests roll over", #data.quests.list == 4)
check("playtime locked early", not remote("ClaimPlaytime", 6))
Engine.skip(200)
check("playtime reward after 3 minutes", remote("ClaimPlaytime", 1))
Engine.run(1)
check("playtime reward once", not remote("ClaimPlaytime", 1))
print("staying for more")
do
	local R, B, U = serverEnv.require(Shared.RankConfig), serverEnv.require(Shared.BookConfig), serverEnv.require(Shared.UnlockConfig)
	local Season, SeasonDates = S("SeasonService"), serverEnv.require(Shared.SeasonConfig)
	local dailies = {}
	local function finishDailies()
		dailies = {}
		for _, q in table.clone(data.quests.list) do
			if q.id:sub(1, 2) == "d_" then
				table.insert(dailies, q)
				q.progress = 0
				Quests.progress(
					player,
					({
						d_del = "deliveries",
						d_time = "onTime",
						d_cash = "cash",
						d_dist = "distance",
						d_exp = "Express",
						d_long = "LongDistance",
						d_raid = "raidsEscaped",
						d_frag = "perfectFragile",
						d_crate = "crates",
						d_multi = "MultiDrop",
						d_vip = "VIP",
					})[q.id],
					1e6
				)
			end
		end
	end
	data.shift = { week = 0, stamps = 0, day = 0 }
	Quests.push(player)
	local boost, points = data.boostLeft, data.season.points
	finishDailies()
	check(
		"three finished quests stamp the shift card",
		data.shift.stamps == 1 and data.boostLeft >= boost + serverEnv.require(Shared.RewardConfig).Shift[1].boost * 60,
		data.shift.stamps
	)
	check("quests and shifts earn season points", data.season.points > points)
	finishDailies()
	check("one stamp a day", data.shift.stamps == 1)
	for _, q in data.quests.list do
		q.claimed = false
		q.progress = if q == dailies[1] then 1e9 else 0
	end
	data.playtime.seconds = 0
	local before = data.cash
	Engine.dayOffset += 1
	Engine.run(1.5)
	check("a finished quest left uncollected pays overnight", data.cash > before)
	before = data.cash
	Engine.run(1.5)
	check("and pays only once", data.cash == before)
	Engine.dayOffset += 7
	Engine.run(1.5)
	check("a new week starts an empty card", data.shift.stamps == 0)

	Economy.pushProfile(player)
	data.jobs.Express, data.ranks.Express = 9, 0
	Economy.pushProfile(player)
	check("no rank one delivery early", data.ranks.Express == 0)
	data.jobs.Express = 40
	Economy.pushProfile(player)
	boost = data.boostLeft
	Economy.pushProfile(player)
	check("ranks pay what is due, once", data.ranks.Express == 2 and data.boostLeft == boost)
	local xp = data.xp
	data.xp = serverEnv.require(Shared.Progression).TopXP + R.StarXP - 1
	Economy.pushProfile(player)
	local none = data.stars
	data.xp += 1
	Economy.pushProfile(player)
	check("a courier star right on time", none == 0 and data.stars == 1)
	data.xp, data.stars = xp, 0

	check(
		"season steps all pay after a big haul",
		(function()
			data.season.points, data.season.tier = 0, 0
			Season.add(player, 5000)
			return data.season.tier == 10
		end)()
	)
	local theme = SeasonDates.theme(data.season.id)
	check("season prizes unlocked", data.unlocks[theme.title] and data.unlocks[theme.wrap] and data.unlocks[theme.tint])
	if not player.Character:FindFirstChild("Head") then
		local head = Engine.raw and serverEnv.Instance.new("Part")
		head.Name = "Head"
		head.Parent = player.Character
	end
	check("wear an earned title", remote("SetTitle", theme.title) and data.title == theme.title and player.Character.Head:FindFirstChild("Title") ~= nil)
	Engine.run(0.6)
	check("unearned and junk titles refused", not remote("SetTitle", "t_town") and (Engine.run(0.6) or true) and not remote("SetTitle", { 1 }))
	local other = nil
	for _, unlock in U.List do
		if unlock.slot == "wrap" and not data.unlocks[unlock.id] then
			other = unlock
		end
	end
	data.cash += 5000
	check(
		"an unearned wrap cannot be fitted",
		not Economy.restyle(player, "Hatchback", { wrap = other.choice }) and Economy.restyle(player, "Hatchback", { wrap = U.ById[theme.wrap].choice })
	)
	local id = data.season.id
	Engine.dayOffset += 28
	Quests.push(player)
	Season.push(player)
	check("the next season starts fresh and keeps prizes", data.season.id == id + 1 and data.season.tier == 0 and data.unlocks[theme.title])

	local seen, repeats = {}, 0
	for day = 1, #B.Doors do
		local door = B.regular(day).id
		repeats += if seen[door] then 1 else 0
		seen[door] = true
	end
	check("every door gets a turn as the regular", repeats == 0 and #B.Doors >= 57, #B.Doors)
	local G = S("JobGenerator")
	local offers = G.offers(serverEnv.Random.new(4), 0, 0, 5, 2, 3, false, { regular = B.Doors[9].id, regularDay = 12 })
	check("the regular is offered once", offers[3].regularDay == 12 and offers[3].dropoffs[1] == B.Doors[9].id and offers[1].regularDay == nil)

	local a, b = Engine.addPlayer("Ann", 21), Engine.addPlayer("Bob", 22)
	local Friends = S("FriendService")
	Engine.friends["21:22"] = true
	Engine.fire(service("Players"), "PlayerAdded", a)
	Engine.fire(service("Players"), "PlayerAdded", b)
	Engine.run(2)
	check("friends in town find each other", Friends.any(a) and Friends.any(b) and not Friends.any(player))
	Events.begin("BigOrder")
	Events.delivered(a)
	local annCash, bobCash = Data.get(a).cash, Data.get(b).cash
	Engine.fire(service("Players"), "PlayerRemoving", b)
	b.Parent = nil
	check("the bonus ends when the friend leaves", not Friends.any(a))
	Events.finish()
	Events.finish()
	check("a big order pays its helpers, once", Data.get(a).cash == annCash + Economy.scale(a, 250) and bobCash == 300, Data.get(a).cash)
	Engine.friendsDown = true
	local cat = Engine.addPlayer("Cat", 23)
	Engine.fire(service("Players"), "PlayerAdded", cat)
	Engine.run(2)
	check("a failed friends request does no harm", not Friends.any(cat) and Data.get(cat) ~= nil)
	Engine.friendsDown = false
	for _, p in { a, cat } do
		Engine.fire(service("Players"), "PlayerRemoving", p)
		p.Parent = nil
	end

	local saved = Data.reconcile({
		title = "t_town",
		unlocks = { t_neon = true, junk = true },
		jobs = { Express = 12, Nope = 3 },
		ranks = { Raids = 99 },
		book = { visits = { Nope = 4, [B.Doors[1].id] = 3 }, regular = 5 },
		season = { id = 2, points = 70, tier = 1 },
		shift = "x",
		quests = { list = { { id = "d_cash", progress = 5, goal = 2600 } } },
	})
	check(
		"new saved fields survive and are repaired",
		saved.title == ""
			and saved.unlocks.t_neon
			and not saved.unlocks.junk
			and saved.jobs.Express == 12
			and saved.jobs.Nope == nil
			and saved.ranks.Raids == 5
			and saved.book.visits[B.Doors[1].id] == 3
			and saved.book.visits.Nope == nil
			and saved.season.points == 70
			and saved.shift.stamps == 0
			and saved.quests.list[1].goal == 2600
	)
	check("doors, ranks and seasons count real deliveries", next(data.book.visits) ~= nil and data.jobs.Standard > 0)
end

check("junk quest index refused", not remote("ClaimQuest", 77))
Quests.progress(player, S("QuestService") and "deliveries", 0)
local quest = data.quests.list[1]
quest.progress = 1e6
Engine.run(1)
c0 = data.cash
check("quest claim", remote("ClaimQuest", 1) and data.cash > c0 and quest.claimed)
Engine.run(1)
check("quest claim once", not remote("ClaimQuest", 1))

do
	local before, weekly = {}, data.quests.list[4].id
	for i = 1, 3 do
		before[i] = data.quests.list[i].id
		data.quests.list[i].progress = 0
	end
	data.quests.list[1].progress = 1e6 -- finished ones stay
	local keep = data.quests.list[1].id
	check("goals can be swapped", remote("SwapQuests"))
	local l = data.quests.list
	check("unfinished goals changed, the rest stayed", l[1].id == keep and l[2].id ~= before[2] and l[3].id ~= before[3] and l[4].id == weekly)
	Engine.run(1)
	check("only once a day", not remote("SwapQuests") and not Store.get("Rewards").canSwap)
end

print("purchases")
local MC = serverEnv.require(Shared.MonetizationConfig)
local function receipt(id, purchase)
	local decision
	Engine.task.spawn(function()
		decision = Money.processReceipt({ PlayerId = 1001, ProductId = id, PurchaseId = purchase })
	end)
	Engine.run(8)
	return tostring(decision)
end
c0 = data.cash
local small = MC.ByKey.CashSmall
do
	local Style = serverEnv.require(Shared.StyleConfig)
	local sold = 0
	for _, slot in Style.Slots do
		for i, option in slot.choices or {} do
			if option.pass then
				sold += 1
				local item, cash = MC.ByKey[option.pass], data.cash
				-- two wraps come with something bigger
				local price = if option.pass == "CourierPlus" then 399 elseif slot.key == "wrap" and option.pass ~= "StarterPack" then 199 else 99
				check(`{option.name} {slot.key} is sold for {price} Robux`, item and item.robux == price and MC.PassById[item.id] == item)
				check(`{option.name} {slot.key} can not be had without buying it`, not Economy.restyle(player, "Hatchback", { [slot.key] = i }))
				Economy.setPass(player, item.key)
				check(`{option.name} {slot.key} is free to fit once bought`, Economy.restyle(player, "Hatchback", { [slot.key] = i }) and data.cash == cash)
				Economy.restyle(player, "Hatchback", { [slot.key] = "" })
			end
		end
	end
	check("four wraps and two sets of four effects are sold for Robux", sold == 12)
	for _, key in { "RainbowPack", "ThunderPack" } do
		local pack, buyer = MC.ByKey[key], {} :: any -- anyone without a pass yet
		local other = MC.ByKey[if key == "RainbowPack" then "ThunderPack" else "RainbowPack"]
		Economy.setPass(buyer, key)
		local whole, apart, slots = Economy.hasPass(buyer, key), 0, {}
		for _, inside in pack.gives do
			local slot, choice = Style.lookOf(inside)
			whole = whole and Economy.hasPass(buyer, inside) and choice ~= nil and MC.packWith(inside) == pack
			slots[slot or ""] = true
			apart += MC.ByKey[inside].robux
		end
		check(
			`the {key} is 299 Robux and brings all four effects`,
			pack.robux == 299 and whole and slots.glowStyle and slots.smoke and slots.flame and slots.marks
		)
		check(`the {key} really is cheaper than one by one`, apart > pack.robux)
		check(`the {key} brings nothing of the other`, not Economy.hasPass(buyer, other.gives[1]))
		Economy.removePlayer(buyer)
	end
	for _, name in { "Molten", "Starlight" } do
		local prices = {}
		for _, slot in { "glowStyle", "smoke", "flame", "marks" } do
			for _, option in Style.ByKey[slot].choices do
				if option.name == name and not option.pass then
					table.insert(prices, option.cost)
				end
			end
		end
		check(`{name} is earned by playing, at the old rainbow prices`, table.concat(prices, " ") == "25000 30000 28000 25000", table.concat(prices, " "))
	end
end
check("cash pack granted", receipt(small.id, "p1"):find("PurchaseGranted") and data.cash == c0 + small.cash)
check("same receipt never grants twice", receipt(small.id, "p1"):find("PurchaseGranted") and data.cash == c0 + small.cash)
Engine.storeFailures = 3
check("not confirmed while saving fails", receipt(small.id, "p2"):find("NotProcessedYet") and data.cash == c0 + small.cash * 2)
check("retry confirms without a second grant", receipt(small.id, "p2"):find("PurchaseGranted") and data.cash == c0 + small.cash * 2)
do -- the paid season track
	local Season, Dates = S("SeasonService"), serverEnv.require(Shared.SeasonConfig)
	local pass = MC.ByKey.SeasonPass
	Season.push(player)
	local id = data.season.id
	local paid, prizes = Dates.paid(id), Dates.theme(id).pass
	data.season.points, data.season.tier, data.season.pass, data.season.passTier, data.season.spare = 0, 0, false, 0, 0
	for _, unlock in prizes :: any do
		data.unlocks[unlock] = nil
	end
	Season.add(player, Dates.tiers(id)[4].points)
	check("without the pass only the free track pays", data.season.tier >= 4 and data.season.passTier == 0 and not data.unlocks[prizes.title])
	local reached = data.season.tier
	local cash, owed = data.cash, 0
	for i = 1, reached do
		owed += Economy.scale(player, paid[i].cash)
	end
	check(
		"a pass bought late pays every step already reached",
		receipt(pass.id, "s1"):find("PurchaseGranted")
			and data.season.pass
			and data.season.passTier == reached
			and data.unlocks[prizes.title]
			and data.unlocks[prizes.tint]
			and data.cash == cash + owed,
		`{data.cash - cash} of {owed}`
	)
	check("the same receipt pays nothing more", receipt(pass.id, "s1"):find("PurchaseGranted") and data.cash == cash + owed and data.season.spare == 0)
	check("a second pass is kept for later", receipt(pass.id, "s2"):find("PurchaseGranted") and data.season.spare == 1 and data.cash == cash + owed)
	Season.add(player, 5000)
	check("then both tracks pay together", data.season.tier == 10 and data.season.passTier == 10 and data.unlocks[prizes.topper] and data.unlocks[prizes.wrap])
	Engine.run(0.6)
	local shown = Store.get("Season")
	check("the client sees both tracks", shown.pass and #shown.paid == 10 and shown.passTier == 10)
	do -- a look on the pass opens in the garage, on their own car
		local Phone, Garage, Workshop, Config = CL("UI", "Phone"), CL("UI", "Garage"), CL("World", "Workshop"), serverEnv.require(Shared.UnlockConfig)
		local screens = player.PlayerGui
		local function press(root, name)
			local button = root:FindFirstChild(name, true)
			check(`there is a {name} to press`, button ~= nil)
			if button then
				Engine.fire(button, "Activated")
				Engine.run(0.8)
			end
		end
		for _, key in { "wrap", "tint", "topper", "smoke", "flame", "glow" } do
			local where = if key == "topper" then "Body" elseif key == "wrap" or key == "tint" then "Looks" else "Effects"
			local unlock = Config.ById[prizes[key]]
			data.unlocks[prizes[key]] = nil
			Economy.pushProfile(player)
			Phone.open("Goals")
			Engine.run(0.5)
			press(screens.Phone, "SeasonTab")
			press(screens.Phone, unlock.id)
			local on = Workshop.model()
			check(`{key}: tried on in the garage`, Garage.page() == where and not Phone.isOpen() and on ~= nil)
			local label = screens.Garage:FindFirstChild("Main", true)
			check(`{key}: seen but not given away`, label and label.Label.Text:find("Season Pass") ~= nil, label and label.Label.Text)
			data.unlocks[prizes[key]] = true
			Economy.pushProfile(player)
			Engine.run(0.5)
			label = screens.Garage:FindFirstChild("Main", true)
			check(`{key}: free to fit once won`, label and label.Label.Text == "Fit it", label and label.Label.Text)
			press(screens.Garage, "Back")
			check(`{key}: back to the season`, not Garage.page() and Phone.isOpen() and Phone.page() == "Season")
		end
		press(screens.Phone, "TryPass")
		check("the whole set can be tried on at once", Garage.page() == "Looks")
		local set = Workshop.model()
		check(
			"with its wrap, hat and moving glow on the car",
			set:GetAttribute("glowStyle") and set.Body.Paint:GetAttribute("Wrap") and set:FindFirstChild("Kit_topper") ~= nil
		)
		for _, option in serverEnv.require(Shared.StyleConfig).ByKey.wrap.choices do
			check(`the {option.name} wrap has its picture`, service("ReplicatedStorage").Assets.Wraps:FindFirstChild(option.art) ~= nil)
			if option.glow then
				check(`and the {option.name} wrap its lights`, service("ReplicatedStorage").Assets.Wraps:FindFirstChild(`{option.art}Glow`) ~= nil)
			end
		end
		check("but not on the real one", Vehicles.get(player).model.Body.Paint:GetAttribute("Wrap") ~= set.Body.Paint:GetAttribute("Wrap"))
		Garage.close()
		Garage.open()
		Engine.run(0.5)
		press(screens.Garage, "HomeBody")
		press(screens.Garage, "Back")
		check("opened by itself, the garage goes back to its own menu", Garage.page() == "Home" and not Phone.isOpen())
		do -- the packs in the shop
			Garage.close()
			Phone.open("Shop")
			Engine.run(1)
			local packs = screens.Phone:FindFirstChild("List", true)
			check("both packs are in the shop", packs and packs:FindFirstChild("RainbowPack", true) and packs:FindFirstChild("ThunderPack", true))
			local count = 0
			for _, key in { "RainbowPack", "ThunderPack" } do
				for _, slot in { "glowStyle", "smoke", "flame", "marks" } do
					local plate = packs:FindFirstChild(key, true):FindFirstChild(slot)
					count += if plate and #plate.Look:GetChildren() > 1 then 1 else 0
				end
			end
			check("with a picture of all eight effects", count == 8, count)
			press(screens.Phone, "TryThunderSmoke")
			check(
				"an effect can be tried on from the shop",
				Garage.page() == "Effects" and Workshop.model():GetAttribute("smoke") ~= nil,
				`{Garage.page()} {Workshop.model() and Workshop.model():GetAttribute("smoke")}`
			)
			press(screens.Garage, "Back")
			check("and Back leads to the shop again", Phone.isOpen() and Phone.page() == "Shop")
			Phone.close()
			Garage.open()
			Engine.run(0.5)
		end
		do -- a season prize tried on in one tab, and something else bought in another
			local Style, prize = serverEnv.require(Shared.StyleConfig), Config.ById[prizes.wrap]
			local id = data.equipped
			local worn, before = data.styles[id], data.cash
			data.styles[id], data.unlocks[prize.id], data.cash = {}, nil, 1000
			Economy.pushProfile(player)
			Engine.run(0.5)
			local function main()
				return screens.Garage:FindFirstChild("Main", true).Label.Text
			end
			press(screens.Garage, "HomeLooks")
			press(screens.Garage, "wrap")
			press(screens.Garage, Style.choice("wrap", prize.choice).name)
			check("a locked wrap says where it comes from", main():find("Season Pass") ~= nil, main())
			press(screens.Garage, "tint")
			press(screens.Garage, "Limo")
			check("and does not block buying in another tab", main():find("£300") ~= nil, main())
			press(screens.Garage, "Main")
			check("only the look that is for sale is bought", data.styles[id].tint == 2 and data.styles[id].wrap == nil and data.cash == 700)
			check("which then says it is fitted", main() == "Fitted", main())
			press(screens.Garage, "wrap")
			press(screens.Garage, "Galaxy")
			check("too dear says how much is missing", main():find("to go") ~= nil, main())
			press(screens.Garage, "tint")
			press(screens.Garage, "Ice")
			check("and does not block a cheaper look either", main():find("£500") ~= nil, main())
			press(screens.Garage, "Back")
			data.styles[id], data.unlocks[prize.id], data.cash = worn, true, before
			Economy.pushProfile(player)
			Engine.run(0.5)
		end
		Garage.close()
		Engine.run(0.5)
	end
	data.cash = 0
	local topper = serverEnv.require(Shared.UnlockConfig).ById[prizes.topper].choice
	check("pass looks cost no cash to fit", Economy.restyle(player, "Hatchback", { topper = topper }) and data.cash == 0)
	data.cash = cash
	local again = Data.reconcile({ version = 2, season = data.season, unlocks = data.unlocks })
	check("the pass is saved", again.season.pass and again.season.passTier == 10 and again.season.spare == 1 and again.unlocks[prizes.topper])
	Engine.dayOffset += 28 -- the clock of the test may never go back
	Season.push(player)
	check("the spare pass opens the next season", data.season.id == id + 1 and data.season.pass and data.season.spare == 0 and data.season.passTier == 0)
	Engine.dayOffset += 28
	Season.push(player)
	check("and the one after is free again", not data.season.pass)
	Engine.dayOffset += 28 -- the first theme again
	Season.push(player)
	Engine.run(0.6)
	check("prizes already owned are shown as 2x cash", Store.get("Season").paid[10].unlock == nil and Store.get("Season").paid[10].boost > 0)
	check(
		"free prizes are never on the paid track",
		(function()
			for theme = 1, #Dates.Themes do
				local free = {}
				for _, tier in Dates.tiers(theme) do
					free[tier.unlock or ""] = true
				end
				for _, tier in Dates.paid(theme) do
					local unlock = serverEnv.require(Shared.UnlockConfig).ById[tier.unlock or ""]
					if tier.unlock and (free[tier.unlock] or not unlock or not unlock.pass) then
						return false
					end
				end
			end
			return true
		end)()
	)
	c0 = data.cash
end
do -- bonuses
	local G, V = S("JobGenerator"), serverEnv.require(Shared.VehicleConfig)
	local job = { type = "Standard", payment = 1000, timeLimit = 100, xp = 1 }
	local function pay(mapPay, ...)
		local list = {}
		for _, factor in { ... } do
			table.insert(list, { label = "", factor = factor })
		end
		return G.payout(job, { vehicle = V.ById.Hatchback, timeLeft = 0, streak = 0, mapPay = mapPay, multipliers = list }).total
	end
	check("bonuses add up, the city multiplies", pay(1, 2) == 2000 and pay(1, 2, 1.5) == 2500 and pay(2, 2, 1.5) == 5000, pay(2, 2, 1.5))
end
check("unknown product refused", receipt(5, "p3"):find("NotProcessedYet"))
Engine.fire(service("MarketplaceService"), "PromptGamePassPurchaseFinished", player, MC.ByKey.VoltEV.id, true)
Engine.run(1)
check("a gamepass car needs more than a word that it was paid for", not Economy.owns(player, "VoltEV"))
Engine.owned[`1001:{MC.ByKey.VoltEV.id}`] = true
Engine.run(2)
check("and is there as soon as Roblox agrees", Economy.owns(player, "VoltEV"))
check("gamepass car never written to the save", data.owned.VoltEV == nil)
Engine.run(4)
check("gamepass car drives", remote("SpawnVehicle", "VoltEV"))
Engine.run(1)

print("second map")
do
	local Maps, Net = serverEnv.require(Shared.MapConfig), serverEnv.require(Shared.RoadNetwork)
	local data, Travel, Jobs = Data.get(player), S("TravelService"), S("JobGenerator")
	local kept = { cash = data.cash, xp = data.xp }
	local city = Maps.ById.Manhaven
	if Store.get("Delivery") then
		remote("CancelJob")
	end
	data.xp, data.cash = 0, city.price
	check("locked below its level", not remote("UnlockMap", "Manhaven") and not remote("Travel", "Manhaven"))
	Engine.run(1.2)
	data.xp, data.cash = 1e6, city.price - 1
	check("locked without the cash", not remote("UnlockMap", "Manhaven") and data.cash == city.price - 1)
	Engine.run(1.2)
	data.cash = city.price + 40
	check("unlocks once", remote("UnlockMap", "Manhaven") and data.cash == 40)
	Engine.run(1.2)
	check("and is never paid for twice", not remote("UnlockMap", "Manhaven") and data.cash == 40)
	check("nonsense is refused", not remote("UnlockMap", {}) and not remote("Travel", 5))
	Engine.run(2.2)
	Vehicles.seat(player)
	Engine.run(1)
	check("travels", remote("Travel", "Manhaven") and data.map == "Manhaven")
	Engine.run(1.5)
	local car = Vehicles.get(player)
	check("the car is there, with its driver", car and Maps.at(car.chassis.Position.X) == city and car.seat.Occupant ~= nil)
	check("the screen follows", CL("World", "Here").map.id == "Manhaven" and Store.get("Profile").map == "Manhaven")
	local offers = Store.get("Offers").jobs
	local here = #offers >= 3
	for _, job in offers do
		here = here and job.mapPay == 2 and Maps.at(Net.LocationById[job.pickup].x) == city
	end
	check("new offers in the city at 2x", here)
	Events.begin("CrateDrop")
	Engine.run(0.2)
	local crates = Store.get("TownEvent").crates
	check("crates land here", #crates == 5 and Maps.at(crates[1].x) == city, #crates)
	Events.finish()
	local job = offers[1]
	local plain = Jobs.payout(job, { vehicle = car.stats, timeLeft = 5, streak = 0 }).total
	local double = Jobs.payout(job, { vehicle = car.stats, timeLeft = 5, streak = 0, multipliers = { { label = "2x", factor = job.mapPay } } }).total
	check("which doubles the whole receipt", double == plain * 2, `{plain} {double}`)
	local saved = Data.reconcile({ maps = { Manhaven = true, Nowhere = true }, map = "Manhaven" })
	check("saved, and rubbish is dropped", saved.maps.Manhaven and not saved.maps.Nowhere and saved.map == "Manhaven")
	check("a map that was never bought is not kept", Data.reconcile({ map = "Manhaven" }).map == "Pinebrook")
	-- whoever left the game in the city comes back to it
	Vehicles.remove(player)
	player.Character:PivotTo(Engine.roblox.CFrame.new(Points.player.x, 4, Points.player.z))
	Engine.task.spawn(Travel.spawned, player)
	Engine.run(1)
	check("respawning returns to the city", Maps.at(player.Character.PrimaryPart.Position.X) == city)
	Engine.task.spawn(Vehicles.callEquipped, player, true)
	Engine.run(1.5)
	check("a delivery blocks travel", remote("AcceptJob", Store.get("Offers").jobs[1].id) and not remote("Travel", "Pinebrook"))
	remote("CancelJob")
	Engine.run(2.2)
	check("and back home", remote("Travel", "Pinebrook") and Maps.at(Vehicles.get(player).chassis.Position.X) == Maps.Home)
	Engine.run(1.5)
	data.cash, data.xp = kept.cash, kept.xp
	Economy.pushProfile(player)
end

print("saving")
local expected = data.cash
Engine.fire(service("Players"), "PlayerRemoving", player)
player.Parent = nil
Engine.run(1)
local saved = Engine.stores.DeliveryRush_Player_v1.Player_1001
check("saved on leave", saved and saved.data.cash == expected and saved.data.owned.DeliveryVan)
check("lock released", saved and saved.lock == nil)
do
	local step, inOrder, seen = 0, true, {}
	for _, event in Engine.analytics do
		if event.player ~= player then
			continue -- the friends who dropped in
		elseif event.name == "LogOnboardingFunnelStepEvent" then
			step += 1
			inOrder = inOrder and event.args[1] == step
		else
			seen[event.args[1]] = true
		end
	end
	check("onboarding funnel sent once, in order", inOrder and step >= 7 and step == saved.data.funnel, step)
	check("delivery funnel and leaving event sent", seen.Delivery and seen.LeftGame)
end
check("car removed", #service("Workspace").Vehicles:GetChildren() == 0)
local again = Engine.addPlayer("Tester", 1001, false)
Engine.fire(service("Players"), "PlayerAdded", again)
Engine.run(1)
check(
	"reload restores progress",
	Data.get(again)
		and Data.get(again).cash == expected
		and Data.get(again).upgrades.DeliveryVan.Engine == 1
		and Data.get(again).styles.DeliveryVan.paint == "22aa55"
)
-- a different server holds the lock
Engine.stores.DeliveryRush_Player_v1.Player_7 = { data = { cash = 999 }, lock = { id = "other", time = 1.8e9 + 1e9 } }
local locked = Engine.addPlayer("Locked", 7, false)
Engine.fire(service("Players"), "PlayerAdded", locked)
Engine.skip(40)
check("locked save is never overwritten", Engine.stores.DeliveryRush_Player_v1.Player_7.data.cash == 999 and Data.waitForProfile(locked, 1).persistent == false)
do -- saves of one player never overtake each other, even when some of them fail and are retried
	local stored = Engine.stores.DeliveryRush_Player_v1
	local function join(name, id)
		local p = Engine.addPlayer(name, id, false)
		Engine.fire(service("Players"), "PlayerAdded", p)
		return p
	end
	local function leave(p)
		Engine.fire(service("Players"), "PlayerRemoving", p)
		p.Parent = nil
	end
	local first = join("Quick", 8)
	Engine.run(1)
	Data.get(first).cash = 1234
	Engine.storeFailures = 2
	Engine.task.spawn(Data.save, first)
	leave(first)
	local second = join("Quick", 8)
	Engine.run(9)
	check("quick rejoin after failed saves keeps the newest progress", Data.get(second) and Data.get(second).cash == 1234 and stored.Player_8.data.cash == 1234)
	leave(second)
	Engine.run(1)
	check("a slow autosave never locks a save again", stored.Player_8.lock == nil)

	local third = join("Taken", 9)
	Engine.run(1)
	stored.Player_9.lock = { id = "other", time = os.time() }
	local answer
	Engine.task.spawn(function()
		answer = Data.save(third)
	end)
	Engine.run(1)
	check("a refused save is not called saved", answer == false and Data.waitForProfile(third, 1).persistent == false)
	stored.Player_9.lock = nil

	local stale = join("Stale", 11)
	Engine.run(1)
	Data.get(stale).cash = 5
	stored.Player_11 = { data = { cash = 777 } } -- played elsewhere in the meantime, and left again
	Engine.task.spawn(Data.save, stale)
	Engine.run(1)
	check("an old server never writes over a newer save", stored.Player_11.data.cash == 777 and Data.waitForProfile(stale, 1).persistent == false)

	local unlucky = join("Unlucky", 12)
	Engine.run(1)
	Data.get(unlucky).cash = 2468
	local Raid = S("RaidService")
	local tidy = Raid.removePlayer
	Raid.removePlayer = function()
		error("injected")
	end
	leave(unlucky)
	Engine.run(1)
	Raid.removePlayer = tidy
	check("a fault on the way out never costs the save", stored.Player_12.data.cash == 2468 and stored.Player_12.lock == nil)

	local fourth = join("Last", 10)
	Engine.run(1)
	Data.get(fourth).cash = 4321
	Engine.storeFailures = 1
	leave(fourth)
	local closed = false
	Engine.task.spawn(function()
		Data.releaseAll()
		closed = true
	end)
	Engine.run(0.3)
	local early = closed
	Engine.run(4)
	check("shutdown waits for a save already under way", not early and closed and stored.Player_10.data.cash == 4321)
	again = join("Tester", 1001)
	Engine.run(1)
end
check(
	"corrupt save repaired",
	(function()
		local d = Data.reconcile({
			cash = 0 / 0,
			owned = { Nope = true, Supercar = true },
			equipped = "Nope",
			paints = { Supercar = "x", Hatchback = 2 },
			styles = { Supercar = { paint = "123456", glow = 7, junk = true } },
		})
		return d.styles.Hatchback.paint == "d63430"
			and d.styles.Supercar.paint == "123456"
			and d.styles.Supercar.glow == nil
			and d.styles.Supercar.junk == nil
			and d.cash == 300
			and not d.owned.Nope
			and d.owned.Supercar
			and d.equipped == "Hatchback"
			and Data.reconcile({ equipped = "VoltEV" }).equipped == "VoltEV"
	end)()
)
for _, f in Engine.closeCallbacks do
	Engine.task.spawn(f)
end
Engine.run(1)
check("lock released on shutdown", Engine.stores.DeliveryRush_Player_v1.Player_1001.lock == nil)

check(`no script errors in the whole run`, #Engine.errors == 0, #Engine.errors)
for _, w in Engine.warnings do
	print("  warn: " .. w:sub(1, 160))
end
print(`\n{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
