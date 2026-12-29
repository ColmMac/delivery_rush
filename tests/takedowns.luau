--[[ lune run tests/takedowns   (needs build/DeliveryRush.rbxl: rojo build -o build/DeliveryRush.rbxl)
	What came out of the playtest, with the real server and client. Shared out like the other tests:

	"takedowns road"   nitro takedowns of raiders, traffic and everything that should not count; where raiders appear; and
	                   that every long haul has room for somebody who has broken down
	"takedowns race"   the same in a race, with the tip before the first one, cars that go through each other and racers
	                   that only catch up when nobody is hurt by it
	"takedowns hands"  steering with a thumb, prompts that follow the device, and a job list that opens every time
]]
local Engine = require("./engine")
local process = require("@lune/process")

local passed, failed = 0, 0
local function check(name, ok, info)
	passed += if ok then 1 else 0
	failed += if ok then 0 else 1
	print(if ok then `  ok   {name}` else `  FAIL {name}  {tostring(info or "")}`)
end

Engine.loadPlace("build/DeliveryRush.rbxl")
local serverEnv, clientEnv = Engine.environment({}), Engine.environment({})
local service, roblox = Engine.service, Engine.roblox
local V3, CF = roblox.Vector3, roblox.CFrame
local Server = service("ServerScriptService").Server
local Client = service("StarterPlayer").StarterPlayerScripts.Client
local Shared = service("ReplicatedStorage").Shared
local function S(name)
	return serverEnv.require(Server[name])
end
local function R(name)
	return serverEnv.require(Shared[name])
end
local function CL(...)
	local at = Client
	for _, name in { ... } do
		at = at[name]
	end
	return clientEnv.require(at)
end
local function clock()
	return service("Workspace"):GetServerTimeNow()
end

-- somebody who has played before, so there is no opening scene
local Data = S("DataService")
local load = Data.load
Data.load = function(player)
	local profile = load(player)
	for key, value in { deliveries = 12, funnelSeen = 2 ^ 20 - 1, goalsDone = 3, raidsEscaped = 1, eventIn = 50 } do
		profile.data[key] = value
	end
	return profile
end
local function join(name, id, isLocal)
	local player = Engine.addPlayer(name, id, isLocal)
	Engine.fire(service("Players"), "PlayerAdded", player)
	local at = R("CityData").Points.player
	Engine.spawnCharacter(player, at.x, at.z)
	return player
end

-- every step of a funnel that is logged
local funnels = {}
do
	local Analytics = S("Analytics")
	local race = Analytics.race
	Analytics.race = function(player, step, ...)
		table.insert(funnels, `{player.Name} {step}`)
		return race(player, step, ...)
	end
end

print("boot")
R("EventConfig").FirstEventAfter = 1e6 -- no event but ours
Engine.task.spawn(Engine.load(Server, serverEnv))
local player = join("Tester", 1001, true)
Engine.task.spawn(Engine.load(Client, clientEnv))
Engine.run(6)
local Store = CL("Store")
local Vehicles, Deliveries, Moments, Raids = S("VehicleService"), S("DeliveryService"), S("Moments"), S("RaidService")
local Takedowns, Config = S("TakedownService"), R("TakedownConfig")
local Drive, Takedown = CL("Drive", "DriveController"), CL("Drive", "Takedown")
local Net, Maps = R("RoadNetwork"), R("MapConfig")
local screen = player.PlayerGui

local function until_(seconds, fn)
	for _ = 1, seconds * 10 do
		if fn() then
			return true
		end
		Engine.step(0.1)
	end
	return fn()
end
local function put(who, x, z, heading, speed)
	local v = Vehicles.get(who)
	local cf = CF.new(x, 0.2, z) * CF.Angles(0, heading or 0, 0)
	v.model:PivotTo(cf)
	v.chassis.AssemblyLinearVelocity = cf.LookVector * (speed or 0)
	return cf
end
-- Holds the nitro for so long with the car going along a road
local function charge(seconds, keep)
	Engine.keys.W, Engine.keys.LeftShift = true, true
	for _ = 1, seconds * 20 do
		Drive.addNitro(1)
		keep()
		Engine.step(0.05)
	end
end
local function letGo()
	Engine.keys.W, Engine.keys.LeftShift = nil, nil
end

local half = process.args[1]

if not half or half == "road" then
	print("raiders come from out of sight")
	S("VehicleService").seat(player)
	Engine.run(1)
	local rng, C = Engine.Random(3), R("EventConfig").Raid
	local City = R("CityData")
	local places = {}
	for _, l in City.Locations do
		if Maps.at(l.x) == Maps.Home then
			table.insert(places, l)
		end
	end
	local least, front, far, tries = math.huge, 0, 0, 0
	local Brain = S("RaiderBrain")
	for i = 1, 150 do
		local l = places[rng:NextInteger(1, #places)]
		local s = Net.snap(l.x, l.z)
		local a = rng:NextNumber() * math.pi * 2
		local facing = V3.new(math.sin(a), 0, math.cos(a))
		local r = Brain.new(0, 0, 0, 1, ({ "chase", "block", "side" })[i % 3 + 1], i)
		Raids.deploy(r, V3.new(s.x, 2, s.z), facing, facing * 70)
		local dx, dz = r.x - s.x, r.z - s.z
		local gap = math.sqrt(dx * dx + dz * dz)
		local angle = math.deg(math.acos(math.clamp((dx * facing.X + dz * facing.Z) / gap, -1, 1)))
		least, tries = math.min(least, gap), tries + 1
		far += if gap > C.SpawnDistance[2] + 60 then 1 else 0
		front += if angle < 30 then 1 else 0
	end
	check("never nearer than that", least >= C.SpawnDistance[1] * 0.75, least)
	check("nor so far that nobody comes", far <= tries * 0.05, far)
	check("hardly ever straight ahead, where only a building hides them", front <= tries * 0.12, `{front} of {tries}`)

	print("a raider, with the nitro")
	local data = Data.get(player)
	local ended = nil
	Raids.begin(player, 2, function(outcome)
		ended = outcome
	end)
	local road = Net.snap(0, -711)
	put(player, road.x, road.z)
	Engine.run(6.5)
	local debug = Raids.debug(player)
	check("they are driving", debug ~= "" and #service("Workspace").Raiders:GetChildren() >= 2, #service("Workspace").Raiders:GetChildren())
	local spots = {}
	local function raiderAt(id)
		for _, target in
			(function()
				local out = {}
				CL("World", "Raiders").targets(out, Vehicles.get(player).chassis.Position, 1e5)
				return out
			end)()
		do
			if target.id == id then
				return target.cf.Position
			end
		end
		return nil
	end
	spots[1], spots[2] = raiderAt(1), raiderAt(2)
	check("and can be aimed at", spots[1] and spots[2])
	put(player, spots[1].X + 600, spots[1].Z, 0, 60)
	check("not from far away", not Takedowns.land(player, "Raider", 1, 1001))
	put(player, spots[1].X + 10, spots[1].Z, 0, 4)
	check("not at walking pace", not Takedowns.land(player, "Raider", 1, 1001))
	put(player, spots[1].X + 10, spots[1].Z, 0, 60)
	check("not one that does not exist", not Takedowns.land(player, "Raider", 9, 1001) and not Takedowns.land(player, "Raider", 1, 77))
	check("no junk", not Takedowns.land(player, "Raider", {}, "x") and not Takedowns.land(player, nil, nil, nil) and not Takedowns.land(player, "Player", 1, 1))
	local cash = data.cash
	local before = data.cash
	put(player, spots[1].X + 10, spots[1].Z, 0, 60)
	check("this one is", Takedowns.land(player, "Raider", 1, 1001) == true)
	check("it pays", data.cash > before, data.cash - before)
	check("the chase goes on with the other", ended == nil and Moments.current(player) == "Raid")
	check("two cannot follow at once", not Takedowns.land(player, "Raider", 2, 1001))
	Engine.run(Config.Wait + 0.2)
	local at = raiderAt(2)
	-- the real thing: the client charges and hits it by itself
	check("nothing is charged yet", Takedown.charge == 0 and not Takedown.ready)
	local landed = Store.get("TakedownLanded")
	Engine.keys.W, Engine.keys.LeftShift = true, true
	for _ = 1, 100 do
		Drive.addNitro(1)
		at = raiderAt(2) or at
		if not Takedown.ready then
			put(player, road.x, road.z, 0, 70)
		else
			put(player, at.X, at.Z + 9, 0, 70)
		end
		Engine.step(0.05)
		if ended then
			break
		end
	end
	letGo()
	check("held until charged, then into the other one", ended == "escaped", ended)
	check("which the screen is told", Store.get("TakedownLanded") ~= landed)
	check("the panels behind the banner make way", Store.get("TakedownShown") == true)
	check("the charge is spent", Takedown.charge < 0.6 and not Takedown.ready, Takedown.charge)
	check("and the parcel is safe", Moments.current(player) == nil)
	Engine.run(4)
	check("no raider is left on the road", #service("Workspace").Raiders:GetChildren() == 0, #service("Workspace").Raiders:GetChildren())

	print("traffic")
	Engine.run(2)
	local function nearest()
		local out = {}
		CL("World", "Traffic").targets(out, Vehicles.get(player).chassis.Position, 1e5)
		return out
	end
	check("there is some", #nearest() > 5, #nearest())
	local wreck = CL("World", "Traffic").cars[nearest()[1].id]
	local stood = wreck.pose.Position
	nearest()[1].blow(Engine.roblox.Vector3.new(20, 0, 0))
	local apart, seen = 0, 0
	for _ = 1, 10 do
		Engine.step(0.05)
		if wreck.state == "blown" then
			seen += 1
			apart = math.max(apart, (wreck.rig.root.Position - (wreck.pose * wreck.rig.offset).Position).Magnitude)
		end
	end
	check("the wreck is drawn where the car was hit", seen > 5 and apart < 0.1 and (wreck.pose.Position - stood).Magnitude < 60, `{seen} {apart}`)
	local count = Takedown.count
	Engine.keys.W, Engine.keys.LeftShift = true, true
	cash = data.cash
	for _ = 1, 140 do
		Drive.addNitro(1)
		local first = nearest()[1]
		if Takedown.ready and first then
			local p = first.cf.Position
			put(player, p.X, p.Z + 11, 0, 70)
		else
			put(player, road.x, road.z, 0, 70)
		end
		Engine.step(0.05)
		if Takedown.count > count then
			break
		end
	end
	letGo()
	Engine.run(1)
	check("blown up as well", Takedown.count == count + 1, Takedown.count - count)
	check("for a little money", data.cash - cash > 0 and data.cash - cash < 200, data.cash - cash)
	put(player, road.x, road.z, 0, 70)
	Engine.run(1)
	cash = data.cash
	put(player, road.x, road.z, 0, 70)
	check("the next one straight after is for the fun of it", Takedowns.land(player, "Traffic", 1) == true and data.cash == cash, data.cash - cash)
	Engine.run(6)
	count = Takedown.count
	Engine.keys.W, Engine.keys.LeftShift = true, true
	for _ = 1, 20 do
		Drive.addNitro(1)
		local first = nearest()[1]
		local p = first.cf.Position
		put(player, p.X, p.Z + 11, 0, 70)
		Engine.step(0.05)
	end
	letGo()
	check("a nitro that has only just started does nothing", Takedown.count == count and not Takedown.ready)

	print("somebody has broken down on every long haul")
	local Break, Generator = S("BreakdownService"), S("JobGenerator")
	Engine.run(1)
	local none, close, trips = 0, 0, 0
	for _ = 1, 120 do
		local from = places[rng:NextInteger(1, #places)]
		local job = Generator.create(serverEnv.Random.new(rng:NextInteger(1, 1e6)), from.x, from.z, 20, 1, "LongDistance", {}, {})
		local start, goal = Net.LocationById[job.pickup], Net.LocationById[job.dropoffs[1]]
		trips += 1
		if not Break.begin(player, start, job.dropoffs[1], function() end, false, true) then
			none += 1
		else
			local b = Store.get("Breakdown")
			Engine.step(0.05)
			b = Store.get("Breakdown") or b
			if b and b.x then
				local d1 = math.sqrt((b.x - start.x) ^ 2 + (b.z - start.z) ^ 2)
				local d2 = math.sqrt((b.x - goal.x) ^ 2 + (b.z - goal.z) ^ 2)
				close += if math.min(d1, d2) < 90 then 1 else 0
			end
			Break.stop(player)
		end
	end
	check("there is room for one on every trip", none == 0, `{none} of {trips} without`)
	check("and hardly ever at either door", close <= 2, `{close} of {trips}`)
end

if not half or half == "race" then
	local Race, Events = S("RaceService"), S("EventService")
	local Track, Town = R("RaceTrack"), R("EventConfig").Town.Race
	local tip = screen.TakedownTip.Tip
	local friend = join("Friend", 1002, false)
	Engine.run(3)
	print("the first race")
	Events.begin("Race")
	Engine.run(0.5)
	check("nothing is explained in town", not tip.Visible)
	for _, who in { player, friend } do
		local taken
		Engine.task.spawn(function()
			taken = Race.answer(who, true)
		end)
		check(`{who.Name} is in`, taken == true)
	end
	Engine.run(0.5)
	Engine.task.spawn(function()
		Events.finish()
	end)
	check(
		"on the grid",
		until_(20, function()
			return Race.current() ~= nil and Race.current().startsAt ~= nil
		end)
	)
	local race = Race.current()
	until_(20, function()
		return clock() > race.startsAt - 2
	end)
	local function said()
		local words = {}
		for _, item in tip:GetDescendants() do
			if item:IsA("TextLabel") and item.Visible then
				table.insert(words, item.Text)
			end
		end
		return table.concat(words, " ")
	end
	check("the tip is on the screen, not switched off with the rest", tip.Visible and screen.TakedownTip.Enabled ~= false)
	check("with the key to hold", said():find("SHIFT") ~= nil and said():upper():find("HOLD") ~= nil, said())
	service("UserInputService").PreferredInput = roblox.Enum.PreferredInput.Gamepad
	Engine.run(0.2)
	check("a controller's button when one is picked up", said():find("SHIFT") == nil and said():find("HOLD A ") ~= nil, said())
	service("UserInputService").PreferredInput = roblox.Enum.PreferredInput.KeyboardAndMouse
	Engine.run(0.2)
	check("and back", said():find("SHIFT") ~= nil, said())
	check("the banner is not switched off either", screen.Takedown.Enabled ~= false)

	print("cars go through each other")
	until_(10, function()
		return clock() > race.startsAt + 0.2
	end)
	local mine, theirs, ours = nil, nil, {}
	for _, entry in race.entries do
		if entry.player == player then
			mine = entry
		elseif entry.player == friend then
			theirs = entry
		else
			table.insert(ours, entry)
		end
	end
	check("two players and six of ours", mine and theirs and #ours == 6, #ours)
	Engine.run(1)
	local solid = 0
	for _, part in service("Workspace"):GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and part.CollisionGroup ~= "Default" and part.Name == "Hull" and part.Position.Z < -1300 then
			solid += 1
		end
	end
	check("nothing solid drives about on the track", solid == 0, solid)

	print("taking somebody down")
	local function to(entry, s, speed)
		local x, z, heading = Track.at(s, 0)
		put(entry.player, x, z, heading, speed)
		entry.body.s, entry.body.side = s, 0
	end
	local target = ours[1]
	to(mine, target.body.s - 400, 90)
	check("not from half the track away", not Takedowns.land(player, "Racer", target.id))
	to(mine, target.body.s - 12, 90)
	check("not yourself", not Takedowns.land(player, "Racer", mine.id))
	check("one of ours", Takedowns.land(player, "Racer", target.id) == true)
	check("who has to wait before driving on", target.racer.down > 0, target.racer.down)
	Engine.run(Config.Wait + 0.1)
	to(mine, target.body.s - 12, 90)
	check("and is left alone for a while", not Takedowns.land(player, "Racer", target.id))
	to(theirs, 900, 90)
	to(mine, 890, 90)
	check("another player too", Takedowns.land(player, "Racer", theirs.id) == true)
	Engine.run(Config.Wait + 0.1)
	-- and the other way round: we are the one who is thrown over
	Engine.keys.W = true
	to(mine, 1200, 100)
	Engine.run(0.3)
	to(theirs, mine.body.s - 5, 100)
	mine.safeUntil = nil
	check("we can be hit as well", Takedowns.land(friend, "Racer", mine.id) == true)
	Engine.run(0.6)
	local height = Vehicles.get(player).chassis.Position.Y
	check("over we go", height > 4, height)
	check("and are told by whom", Store.get("Callout") and Store.get("Callout").text:find("FRIEND") ~= nil, Store.get("Callout") and Store.get("Callout").text)
	Engine.run(2.4)
	local after = Vehicles.get(player).chassis
	check("down again, on our wheels", after.Position.Y < 5 and after.CFrame.UpVector.Y > 0.8, after.Position)
	check("and on our way", after.AssemblyLinearVelocity.Magnitude > 25, after.AssemblyLinearVelocity.Magnitude)
	Engine.keys.W = nil
	until_(8, function()
		return Store.get("Profile").learned.takedown
	end)

	print("catching up")
	local function field(a, b, best)
		local list = {}
		if a then
			table.insert(list, { player = player, body = { s = a } })
		end
		if b then
			table.insert(list, { player = friend, body = { s = b } })
		end
		table.insert(list, { body = { s = best } })
		return { entries = list }
	end
	local C = Town.catchUp
	check("not while it is close", Race.gap(field(1000, nil, 1000 - C.from)) == 0)
	check("a bit when the player is well away", Race.gap(field(1000, nil, 1000 - (C.from + C.full) / 2)) > 0.3)
	check("never more than all of it", Race.gap(field(9000, nil, 0)) == 1)
	check("with two players together too", Race.gap(field(5000, 5000 - C.behind + 10, 5000 - C.full)) > 0)
	check("not when another player is far behind", Race.gap(field(5000, 5000 - C.behind - 10, 5000 - C.full)) == 0)
	check("and it stays subtle", C.most <= 0.12, C.most)
	Engine.run(1)
	local seen = table.concat(funnels, ", ")
	check("the funnel follows both of them", seen:find("Tester Said yes") and seen:find("Friend On the grid") and seen:find("Tester Green light"), seen)
end

if not half or half == "hands" then
	print("a thumb on the wheel")
	local Dyn, Stats, Geo = R("VehicleDynamics"), R("VehicleStats"), R("VehicleGeometry")
	-- one car on flat ground, `input` at every moment; how far it has turned and how far the tail is out after each tenth
	local function drive(id, input, seconds)
		local g, stats = Geo[id], Stats.effective(id, {})
		local size = V3.new(g.width - 0.2, math.min(g.bodyTop, g.clearance + 3) - g.clearance, g.length - 0.4)
		local cy, cz = g.clearance + size.Y / 2, (g.front + g.back) / 2
		local mass = size.X * size.Y * size.Z * 1.6
		local I = V3.new(size.Y ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Y ^ 2) * (mass / 12)
		local cf, vel, ang = CF.new(0, cy, 0), V3.new(0, 0, -math.min(75, stats.topSpeed * 0.75)), V3.zero
		local rest, mounts = g.wheel + 0.6, {}
		for _, z in g.axles do
			for _, s in { -1, 1 } do
				table.insert(mounts, V3.new(s * g.track / 2, rest - cy, z - cz))
			end
		end
		local state, turned, out = Dyn.newState(), 0, {}
		local dt, most = 1 / 60, 0
		local first = nil
		for i = 1, seconds * 60 do
			local contacts = {}
			for k, m in mounts do
				contacts[k] = { distance = math.max((cf * m).Y / cf.UpVector.Y, 0), normal = V3.yAxis }
			end
			local body = { cframe = cf, velocity = vel, angularVelocity = ang, mass = mass, inertia = I }
			local f, t, tele = Dyn.step(stats, g.axles[2] - g.axles[1], mounts, rest, body, input(i / 60), contacts, state, dt)
			for _ = 1, 4 do
				local h = dt / 4
				vel += (f / mass + V3.new(0, -196.2, 0)) * h
				local tl, wl = cf:VectorToObjectSpace(t), cf:VectorToObjectSpace(ang)
				ang = cf:VectorToWorldSpace(wl + V3.new(tl.X / I.X, tl.Y / I.Y, tl.Z / I.Z) * h)
				local a = ang.Magnitude * h
				cf = (if a > 1e-9 then CF.fromAxisAngle(ang.Unit, a) * cf.Rotation else cf.Rotation) + (cf.Position + vel * h)
			end
			turned = math.deg(math.atan2(cf.LookVector.X, -cf.LookVector.Z))
			most = math.max(most, math.abs(math.deg(tele.slideAngle)))
			if not first and turned > 1.5 then
				first = i / 60
			end
			out[i] = turned
		end
		return { turned = out, slide = most, first = first or math.huge, drift = state.drift, speed = vel.Magnitude }
	end
	local function thumb(steer, swing)
		return function(t)
			local s = if type(steer) == "function" then steer(t) else steer
			return { throttle = 1, steer = s, handbrake = false, analog = true, swing = swing(t) }
		end
	end
	local function none()
		return 0
	end
	for _, id in { "Hatchback", "DeliveryVan", "Supercar" } do
		local key = drive(id, function()
			return { throttle = 1, steer = 1, handbrake = false }
		end, 0.5)
		local press = drive(id, thumb(1, none), 0.5)
		check(
			string.format("%s: turns after %.0f ms, a key after %.0f", id, press.first * 1000, key.first * 1000),
			press.first <= key.first and press.first < 0.14
		)
		local slight = drive(id, thumb(0.45, none), 1.2)
		check(string.format("%s: a thumb a little over does not slide (%.0f degrees)", id, slight.slide), slight.drift < 0.05 and slight.slide < 8)
		local half_, full = drive(id, thumb(0.4, none), 0.8), drive(id, thumb(1, none), 0.8)
		check(
			string.format("%s: further over turns more (%.0f, %.0f)", id, half_.turned[48], full.turned[48]),
			half_.turned[48] > 3 and full.turned[48] > half_.turned[48] * 1.5
		)
	end
	local Input = CL("Drive", "Input")
	Input.touch.shown, Input.touch.nitro = true, true
	local read = Input.read()
	check("the nitro button is gas as well", read.nitro and read.throttle == 1)
	Input.touch.gas, Input.touch.nitro, Input.touch.steer = true, false, 0.4
	read = Input.read()
	check("both thumbs count at once", read.throttle == 1 and math.abs(read.steer - 0.4) < 1e-6 and read.swing ~= nil and not read.handbrake)
	Input.touch.gas, Input.touch.steer, Input.touch.shown = false, 0, false
	Engine.keys.D = true
	check("keys do not steer like a thumb", Input.read().swing == nil and Input.read().steer == 1)
	Engine.keys.D = nil

	print("prompts")
	local Prompts, uis = CL("UI", "Prompts"), service("UserInputService")
	local heard = {}
	local stop = Prompts.on(function(device)
		table.insert(heard, device)
	end)
	local function use(kind)
		uis.PreferredInput = roblox.Enum.PreferredInput[kind]
		Engine.run(0.2)
	end
	use("Gamepad")
	check("a controller is noticed", Prompts.device() == "Gamepad" and heard[#heard] == "Gamepad", table.concat(heard, ", "))
	check("every key has the button that does the same", Prompts.button("Shift") ~= nil and Prompts.button("N") ~= nil and Prompts.button("Q") == nil)
	use("Touch")
	check("so are fingers", Prompts.device() == "Touch" and heard[#heard] == "Touch")
	use("KeyboardAndMouse")
	stop()
	use("Gamepad")
	check("told no more after stopping", heard[#heard] == "Keyboard", table.concat(heard, ", "))
	use("KeyboardAndMouse")

	print("the job list, again and again")
	local Phone = CL("UI", "Phone")
	local function jobs()
		local list = {}
		for _, item in screen.Phone:GetDescendants() do
			if item.Name == "Accept" and item:GetAttribute("Job") then
				table.insert(list, item)
			end
		end
		return list
	end
	local bad = {}
	for round = 1, 12 do
		use(({ "KeyboardAndMouse", "Touch", "Gamepad" })[round % 3 + 1])
		Phone.open("Jobs")
		Engine.run(if round % 2 == 0 then 0.05 else 0.5) -- in the middle of opening, too
		if round % 4 == 0 then
			Phone.close()
			Phone.open("Jobs")
			Engine.run(0.3)
		end
		local cards = jobs()
		if #cards < 3 then
			table.insert(bad, `{round}: {#cards} cards`)
			break
		end
		local card = cards[round % #cards + 1]
		Deliveries.pushAll(player) -- news arrives while the button is down: it must stay the same button
		Engine.run(0.1)
		if card.Parent == nil then
			table.insert(bad, `{round}: the button was swapped under the finger`)
		end
		Engine.fire(card, "Activated")
		Engine.fire(card, "Activated") -- twice, as impatient people do
		Engine.run(0.8)
		if Store.get("PhoneOpen") or not Store.get("Delivery") then
			table.insert(bad, `{round}: open {Store.get("PhoneOpen")} delivery {Store.get("Delivery") ~= nil}`)
		end
		Engine.task.spawn(function()
			service("ReplicatedStorage").Remotes.CancelJob:InvokeServer()
		end)
		Engine.run(1.2)
	end
	check("opens, takes the job and closes twelve times out of twelve", #bad == 0, table.concat(bad, "; "))
	Phone.open("Jobs")
	Engine.run(0.4)
	local size = screen.Phone:FindFirstChildWhichIsA("UIScale", true)
	check("nothing is left half open", size == nil or size.Scale > 0.3, size and size.Scale)
	Phone.close()
	Engine.run(0.5)
	check("and closes", not Store.get("PhoneOpen"))
end

check("no script errors", #Engine.errors == 0, Engine.errors[1])
print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
