--[[ lune run tests/integration   (needs build/DeliveryRush.rbxl: rojo build -o build/DeliveryRush.rbxl)
	Boots the real server and client from the built place and drives real deliveries end to end.
]]
local Engine = require("./engine")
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
Engine.task.spawn(Engine.load(Server, serverEnv))
local player = Engine.addPlayer("Tester", 1001, true)
Engine.fire(service("Players"), "PlayerAdded", player)
local Points = serverEnv.require(Shared.CityData).Points
Engine.spawnCharacter(player, Points.player.x, Points.player.z)
Engine.task.spawn(Engine.load(service("ReplicatedFirst").Loading, clientEnv))
local covered = player.PlayerGui:FindFirstChild("Loading") ~= nil
Engine.task.spawn(Engine.load(Client, clientEnv))
Engine.run(2.5)
check("loading screen shows, then lifts", covered and player:GetAttribute("Ready") == true and player.PlayerGui:FindFirstChild("Loading") == nil)
check("no script errors at boot", #Engine.errors == 0)

local Store = CL("Store")
local profile = Store.get("Profile")
check("profile replicated with £500", profile and profile.cash == 500)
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

print("driving")
Engine.fire(vehicle.prompt, "Triggered", player)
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
			wanted = math.min(wanted, math.sqrt(30 ^ 2 + 2 * 45 * math.max(0, corner - 22)))
			if math.min(left, walked) < 150 then
				wanted = math.min(wanted, math.sqrt(2 * 45 * math.max(0, left - 6)))
			end
			if math.abs(bearing) > 0.7 then
				wanted = math.min(wanted, 16)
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
			print(string.format("   t%.0f p(%.0f,%.0f) v%.0f head(%.1f,%.1f) tgt(%.0f,%.0f) route%d keys%s%s%s%s %s", Engine.now(), p.X, p.Z, speed, look.X, look.Z, target and target.x or 0, target and target.z or 0, #Navigator.route, keys.W and "W" or "", keys.S and "S" or "", keys.A and "A" or "", keys.D and "D" or "", r or ""))
		end
		stats.top = math.max(stats.top, speed)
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

print("onboarding")
local Onboarding, Coach = CL("UI", "Onboarding"), player.PlayerGui.Onboarding
Engine.run(0.5)
check("checklist shows for a new player, now on step 2", Coach.FirstShift.Visible and Onboarding.step(false, true, 1) == 2 and not Coach.NextCar.Visible)
check("steps follow the delivery", Onboarding.step(false, false, 1) == 1 and Onboarding.step(false, false, 2) == 2 and Onboarding.step({ stage = "ToPickup" }, true, 2) == 3 and Onboarding.step({ stage = "ToDropoff" }, true, 3) == 4)

print("deliveries")
local Pacer, paceSeen, paceWild, paceLast = CL("UI", "PaceMeter"), 0, 0, nil
service("RunService").Heartbeat:Connect(function()
	local d = Store.get("Delivery")
	if d and d.deadline then
		paceSeen += 1
		if paceLast and math.abs(Pacer.share - paceLast) > 0.05 then
			paceWild += 1
		end
		paceLast = Pacer.share
	else
		paceLast = nil
	end
end)
local count = tonumber(process.args[1]) or 4
local cash0 = Data.get(player).cash
local total, onTime = 0, 0
for i = 1, count do
	local job = Store.get("Offers").jobs[1]
	local cashBefore = Data.get(player).cash
	local ok, seconds = deliver(job)
	local result = Store.get("Completed")
	if ok then
		local real = result.timeLeft / job.timeLimit
		check(string.format("pace meter foresaw the finish: %.0f%% against %.0f%%", Pacer.share * 100, real * 100), math.abs(Pacer.share - real) < 0.08)
	end
	total += seconds
	if ok and result.payout.onTime then
		onTime += 1
	end
	check(string.format("%s: %d+%d studs, limit %ds, %.0fs total, left %.0fs, £%d", job.type, job.pickupDistance, job.distance, job.timeLimit, seconds, result and result.timeLeft or 0, Data.get(player).cash - cashBefore), ok)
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
local welcome = serverEnv.require(Shared.GameConfig).FirstDeliveryBonus
check("welcome bonus paid once", Data.get(player).cash >= cash0 + Data.get(player).earned + welcome and Data.get(player).cash < cash0 + Data.get(player).earned + welcome * 2 + 900, Data.get(player).cash - Data.get(player).earned)
check("checklist gives way to a next-car goal", not Coach.FirstShift.Visible and Coach.NextCar.Visible and Onboarding.goal(Store.get("Profile")).id == "DeliveryVan")
check("money earned", Data.get(player).cash > cash0)
check("most deliveries on time", onTime >= count * 0.7, onTime)
check(string.format("stays upright (max tilt %.3f) and on roads (%.1f%% off), top %.0f studs/s", stats.maxRoll, stats.off / stats.samples * 100, stats.top), stats.maxRoll < 0.1 and stats.off / stats.samples < 0.05)
print(string.format("  average delivery %.0fs", total / count))
check("client HUD cash matches server", Store.get("Profile").cash == Data.get(player).cash)

check("pace meter moves smoothly", paceSeen > 100 and paceWild == 0, `{paceWild} jumps in {paceSeen}`)

local data
print("quick accept")
Engine.run(1)
local nextCard = player.PlayerGui.Hud.NextJob
check("next job is offered while driving", nextCard.Visible)
Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = Engine.roblox.Enum.KeyCode.T, UserInputType = Engine.roblox.Enum.UserInputType.Keyboard }, false)
Engine.run(0.5)
check("T accepts it", Store.get("Delivery") and Store.get("Delivery").stage == "ToPickup" and not nextCard.Visible)
Engine.run(1)
data = Data.get(player)
local keptStreak = data.streak
check("cancelling before pickup", remote("CancelJob"))
data.streak = keptStreak
Engine.run(1)

print("street life")
local TS = clientEnv.require(Shared.TrafficSignals)
local lamp, axis
for _, m in service("Workspace").City.Signals:GetChildren() do
	lamp, axis = m, m:GetAttribute("Axis")
	break
end
local agree = true
for _ = 1, 26 do
	Engine.run(1)
	local lit = {}
	for _, p in lamp:GetChildren() do
		if p.Name:find("^Lamp") and tostring(p.Material):find("Neon") then
			lit[p.Name] = true
		end
	end
	local want = "Lamp" .. TS.state(axis, service("Workspace"):GetServerTimeNow() - 0.25)
	local alt = "Lamp" .. TS.state(axis, service("Workspace"):GetServerTimeNow())
	agree = agree and (lit[want] or lit[alt]) == true
end
check("traffic lights follow the shared clock", agree)
local wheel
for _, m in service("Workspace").City.Landmarks:GetChildren() do
	wheel = if m:GetAttribute("Asset") == "FerrisWheel" then m else wheel
end
local base = wheel:GetAttribute("Base")
local cabin = wheel and wheel:FindFirstChild("WheelCabin")
service("Workspace").CurrentCamera.CFrame = Engine.roblox.CFrame.new(base.Position + Engine.roblox.Vector3.new(60, 20, 0))
local c1 = cabin.CFrame
Engine.fire(service("RunService"), "PreRender", 0.05)
Engine.run(0.2)
local hub = base.Position + Engine.roblox.Vector3.new(0, 31, 0)
local c2 = cabin.CFrame
check("the big wheel turns and its cabins stay level", c2.UpVector.Y > 0.99 and math.abs((c2.Position + Engine.roblox.Vector3.new(0, 4, 0) - hub).Magnitude - 24) < 2.5, `{c2.Position} hub {hub}`)
local sunk, counted = 0, 0
for _, car in service("Workspace").Traffic:GetChildren() do
	if car:IsA("Model") and car.PrimaryPart then
		counted += 1
		local lowest = math.huge
		for _, p in car:GetDescendants() do
			if p:IsA("BasePart") then
				lowest = math.min(lowest, p.Position.Y)
			end
		end
		if lowest < 0 or math.abs(car:GetPivot().Position.Y) > 0.6 then
			sunk += 1
		end
	end
end
check("traffic stands on the road, not in it", counted > 0 and sunk == 0, `{sunk} of {counted}`)
check("townsfolk are out walking nearby", #service("Workspace").Pedestrians:GetChildren() > 0, #service("Workspace").Pedestrians:GetChildren())
check("the sky keeps time", service("Lighting").ClockTime ~= 15.2)

print("slow devices")
local Quality = CL("World", "Quality")
local strikes, down = 0, false
for _, fps in { 20, 20, 60, 20, 20 } do
	strikes, down = Quality.judge(strikes, fps)
end
check("a brief dip changes nothing", strikes == 2 and not down)
check("a steady one steps down", select(2, Quality.judge(strikes, 20)) == true)
Quality.set(2)
Engine.run(0.6)
check("lowest quality clears pedestrians and shadows", #service("Workspace").Pedestrians:GetChildren() == 0 and service("Lighting").GlobalShadows == false)
Quality.set(0)

print("sound and feel")
local mySounds = service("SoundService")
CL("Audio").setNight(1)
check("night sounds replace the street", mySounds.Night.Volume > 0.1 and mySounds.City.Volume < 0.1)
Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = Engine.roblox.Enum.KeyCode.H, UserInputType = Engine.roblox.Enum.UserInputType.Keyboard }, false)
check("the horn sounds", mySounds.Horn.Volume > 0 and CL("Store").get("Horn") ~= nil)
Engine.run(0.3)
check("the server passes the horn on, not too often", (Vehicles.get(player).model:GetAttribute("Honk") or 0) >= 1 and not (remote("Honk") and remote("Honk")))
check("one switch mutes everything", CL("Audio").toggle() == false and mySounds.Game.Volume == 0 and mySounds.Horn.SoundGroup == mySounds.Game)
CL("Audio").toggle()

check("sound choice is saved", remote("SetMuted", true) and Data.get(player).muted == 1 and not remote("SetMuted", "yes"))
Engine.run(0.5)
remote("SetMuted", false)
local Drifts = CL("Drive", "Drifts")
for _ = 1, 25 do
	Drifts.step(true, 0.1)
end
for _ = 1, 5 do
	Drifts.step(false, 0.1)
end
check("a long drift is called out", (CL("Store").get("Callout") or ""):find("Great drift") ~= nil)
local Windows = CL("World", "Windows")
local lit, was, all = 0, {}, 0
Engine.task.spawn(function()
	Windows.sweep(1)
end)
Engine.run(0.1) -- before the game's own daytime sweep
for _, building in service("Workspace").City.Landmarks:GetChildren() do
	for _, p in building:GetChildren() do
		if p.Name == "Glass" then
			all += 1
			lit += if tostring(p.Material):find("Neon") then 1 else 0
		end
	end
end
Engine.task.spawn(function()
	Windows.sweep(0)
end)
Engine.run(1)
local left = 0
for _, building in service("Workspace").City.Landmarks:GetChildren() do
	for _, p in building:GetChildren() do
		left += if p.Name == "Glass" and tostring(p.Material):find("Neon") then 1 else 0
	end
end
check("some windows light up at night and all go dark by day", lit > all * 0.3 and lit < all * 0.9 and left == 0, `{lit} of {all}, {left} left`)
check("cash sits below Roblox's own buttons", player.PlayerGui.Hud.Wallet.Position.Y.Offset >= 58, player.PlayerGui.Hud.Wallet.Position.Y.Offset)
local mapFrame = player.PlayerGui.Minimap.Map
local small = mapFrame.Size.X.Offset
local function press(key)
	Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = Engine.roblox.Enum.KeyCode[key], UserInputType = Engine.roblox.Enum.UserInputType.Keyboard }, false)
	Engine.run(0.2)
end
press("M")
local large = mapFrame.Size.X.Offset
press("M")
check("M opens and closes the full map", large > small * 2 and mapFrame.Size.X.Offset == small, large)
local Toast = CL("UI", "Toasts")
Engine.run(7)
for i = 1, 5 do
	Toast.notice(`Queue {i}`)
end
local function shownToasts()
	local names = {}
	for _, d in player.PlayerGui:GetDescendants() do
		if d.Name == "Toast" then
			table.insert(names, d)
		end
	end
	return #names
end
local first = shownToasts()
Engine.run(4)
check("messages queue instead of replacing each other", first == 3 and shownToasts() == 2, `{first} then {shownToasts()}`)
Engine.run(5)
Toast.notice("Level 9!")
do
	local job = { type = "Standard", item = "Test", dropoffs = { serverEnv.require(Shared.CityData).Locations[1].id }, timeLimit = 40 }
	Store.set("Completed", { job = job, payout = { lines = {}, total = 0, onTime = true }, xp = 0, streak = 0, timeLeft = 5 })
	Toast.notice("Welcome bonus")
	Engine.run(1)
	local during = shownToasts()
	Engine.run(5.2)
	check("messages wait for the receipt to close", during == 0 and shownToasts() == 2, `{during} then {shownToasts()}`)
	Engine.run(4)
end

print("sightseeing")
local Sights = S("SightService")
local mine = Data.get(player)
mine.sights = {}
local wheelSight = serverEnv.require(Shared.SightConfig).ById.wheel
local cashThen, car = mine.cash, Vehicles.get(player)
local home = car.model:GetPivot()
car.model:PivotTo(Engine.roblox.CFrame.new(wheelSight.x + 50, 2, wheelSight.z))
Sights.check(player)
check("teleporting to a landmark pays nothing", mine.sights.wheel == nil and mine.cash == cashThen)
Vehicles.get(player).seenAt, Vehicles.get(player).jumped = nil, -math.huge
Sights.check(player)
check("driving past one pays", mine.sights.wheel == true and mine.cash > cashThen)
cashThen = mine.cash
Sights.check(player)
check("only once", mine.cash == cashThen)
Vehicles.get(player).seenAt = nil
car.model:PivotTo(home)
check("saves keep real landmarks only", (function()
	local d = Data.reconcile({ sights = { wheel = true, nowhere = true, crane = "yes" } })
	return d.sights.wheel and not d.sights.nowhere and not d.sights.crane
end)())

print("self-test")
local clean, clientClean
Engine.task.spawn(function()
	clean = S("SelfTest").run()
	clientClean = CL("SelfTest").run()
end)
Engine.run(8)
-- one server failure is right here: these tests load the town without its scenery
check("Studio self-test runs on the server", clean == 1, clean)
check("and on the client, noticing the missing lamps and fountains", clientClean == 2, clientClean)

print("together")
local Board, Friends = S("LeaderboardService"), S("FriendService")
local weekKey = `DeliveryRush_Week_{Data.get(player).weekly.week}`
Board.submit(player)
Engine.stores[weekKey]["55"] = 10
check("weekly score matches delivery income", Engine.stores[weekKey]["1001"] == Data.get(player).weekly.earned and Data.get(player).weekly.earned > 0, Engine.stores[weekKey]["1001"])
check("board lists couriers, best first", Board.refresh() and (function()
	local first
	for _, label in service("Workspace").Leaderboard.Board.Rankings:GetChildren() do
		first = first or (label.Text:find("^1%.") and label.Text)
	end
	return first and first:find("User1001") ~= nil
end)())
check("no friend, no bonus", not Friends.has(player))
local pal = Engine.addPlayer("Pal", 2002, false)
Engine.friends["1001-2002"] = true
Friends.addPlayer(pal)
Engine.run(0.2)
check("a friend joining starts the bonus for both", Friends.has(player) and Friends.has(pal))
Friends.removePlayer(pal)
pal.Parent = nil
check("and leaving ends it", not Friends.has(player))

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
	local d = (l.x - from.X) ^ 2 + (l.z - from.Z) ^ 2
	if (not farD or d > farD) and not table.find(offer.dropoffs, id) then
		far, farD = l, d
	end
end
offer.pickup = far.id -- same table as the server's copy in this harness
vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x, 0.1, far.z))
vehicle.chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.zero
Engine.run(3)
check("teleporting does not load the parcel", Store.get("Delivery").stage == "ToPickup", Store.get("Delivery").stage)
Engine.run(14)
check("loads once the time is plausible", Store.get("Delivery").stage == "ToDropoff", Store.get("Delivery").stage)
Engine.run(1)
local streakBefore = Data.get(player).streak
check("cancel", remote("CancelJob") and Data.get(player).streak == 0 and streakBefore > 0)
check("cancel removes cargo", vehicle.model:FindFirstChild("Cargo") == nil)
check("cannot refresh instantly", not remote("RefreshJobs"))

print("dealership")
data = Data.get(player)
data.cash = 100000
Engine.run(1)
vehicle.model:PivotTo(Engine.roblox.CFrame.new(700, 0.1, 700))
check("cannot buy from across town", not remote("BuyVehicle", "DeliveryVan"))
vehicle.model:PivotTo(Engine.roblox.CFrame.new(Points.dealer.x, 0.1, Points.dealer.z))
Engine.run(1)
data.cash = 500000
local refused, why = remote("BuyVehicle", "Aurora")
check("cars above your level are refused", not refused and data.cash == 500000 and tostring(why):find("level 18"), why)
Engine.run(1)
data.cash = 2499
check("cannot buy when £1 short", not remote("BuyVehicle", "DeliveryVan"))
data.cash = 2600
Engine.run(1)
check("buy van", remote("BuyVehicle", "DeliveryVan"))
check("a new car waits to be driven, so the button offers it", Data.get(player).equipped ~= "DeliveryVan")
check("charged exactly once", data.cash == 100 and data.owned.DeliveryVan)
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
local hits, lostSpeed = 0, 0
Drive.onImpact(function(lost)
	hits, lostSpeed = hits + 1, lost
end)
vehicle.chassis.AssemblyLinearVelocity = vehicle.chassis.CFrame.LookVector * 60
Engine.run(0.1)
check("driving off is not an impact", hits == 0, lostSpeed)
vehicle.chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.zero
Engine.run(0.1)
check("hitting a wall is felt once", hits == 1 and lostSpeed > 30, `{hits} hits, {lostSpeed}`)
check("bad upgrade refused", not remote("BuyUpgrade", "DeliveryVan", "Wings"))
check("respray", remote("Respray", "DeliveryVan", 3) and data.paints.DeliveryVan == 3)
Engine.run(0.5)
check("bad paint refused", not remote("Respray", "DeliveryVan", 99))
check("exit", remote("ExitVehicle"))
check("get in without the prompt, only when close", (function()
	Engine.run(0.5)
	local character, car = player.Character, Vehicles.get(player)
	local beside = character:GetPivot()
	character:PivotTo(beside * Engine.roblox.CFrame.new(60, 0, 0))
	local far = remote("EnterVehicle")
	character:PivotTo(beside)
	Engine.run(0.5)
	local near = remote("EnterVehicle")
	Engine.run(0.5)
	local driving = car.seat.Occupant ~= nil and not car.chassis.Anchored
	remote("ExitVehicle")
	return not far and near and driving
end)())
Engine.run(0.5)
check("car parks and controls return", vehicle.chassis.Anchored and Drive.ride == nil)
Engine.fire(vehicle.prompt, "Triggered", player)
Engine.run(0.5)
check("reset", remote("ResetVehicle"))
Engine.run(1)
check("still driving after reset", Drive.ride ~= nil and not vehicle.chassis.Anchored)

print("raids")
data.deliveries, data.xp = 10, 5000
Economy.pushProfile(player)
local outcome
Raids.begin(player, 2, function(o)
	outcome = o
end)
Engine.run(5.5)
check("raiders drawn on the client", #CL("World", "Raiders").mine() == 2)
Engine.run(40)
check("sitting still gets you robbed", outcome == "stolen", outcome)
outcome = nil
-- run away along the ring road
local JG = S("JobGenerator")
Engine.run(1)
local escapes, trials = 0, tonumber(process.env.RAIDS) -- RAIDS=5 measures the escape rate
for _ = 1, trials or 3 do -- the bot is a clumsy driver, so normally it gets three tries
outcome = nil
Engine.run(1)
Navigator.setOverride({ x = 700, z = -700, name = "x", color = Engine.roblox.Color3.new(1, 1, 1), radius = 20 })
Raids.begin(player, 1, function(o)
	outcome = o
end)
local laps = { { 700, 700 }, { -700, 700 }, { -700, -700 }, { 700, -700 } }
local lap = 1
drive(60, function()
	if not Navigator.target then
		local c = laps[lap % 4 + 1]
		lap += 1
		Navigator.setOverride({ x = c[1], z = c[2], name = "x", color = Engine.roblox.Color3.new(1, 1, 1), radius = 20 })
	end
	return outcome ~= nil
end)
Navigator.setOverride(nil)
	escapes += if outcome == "escaped" then 1 else 0
	if escapes > 0 and not trials then
		break
	end
end
check(`driving hard shakes them off ({escapes} of {trials or "up to 3"})`, escapes >= (trials or 1) * 0.6, outcome)

print("events")
Events.begin("CrateDrop")
Engine.run(0.3)
local crate = Store.get("TownEvent").crates[1]
check("crates announced", crate ~= nil)
vehicle = Vehicles.get(player)
vehicle.model:PivotTo(Engine.roblox.CFrame.new(crate.x, 0.1, crate.z))
vehicle.chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.zero
local c0, n0 = data.cash, #Store.get("TownEvent").crates
Engine.run(0.5)
check("teleporting to a crate collects nothing", data.cash == c0 and #Store.get("TownEvent").crates == n0)
Engine.run(6)
Events.step()
Engine.run(0.3)
check("crate pays the first to arrive", data.cash > c0 and #Store.get("TownEvent").crates == n0 - 1)
Events.begin("RushHour")
check("rush hour multiplier", Events.multipliers("Shop")[1].factor == 1.5)
Events.finish()

print("dev tools")
check("inert outside Studio", (function()
	local cash = data.cash
	service("Workspace"):SetAttribute("Dev", "cash 500")
	Engine.run(0.2)
	return data.cash == cash
end)())
service("Workspace"):SetAttribute("Dev", nil)
Engine.studio = true
S("DevTools").start()
local devCash = data.cash
service("Workspace"):SetAttribute("Dev", "cash 500")
Engine.run(0.2)
check("cash command", data.cash == devCash + 500, data.cash - devCash)
service("Workspace"):SetAttribute("Dev", "time 22")
do
	local offset = service("Workspace"):GetAttribute("ClockOffset") or 0
	local hour = serverEnv.require(Shared.DayCycle).hour(service("Workspace"):GetServerTimeNow() + offset)
	check("time 22 means ten at night", math.abs(hour - 22) < 0.1, hour)
	service("Workspace"):SetAttribute("ClockOffset", nil)
end
service("Workspace"):SetAttribute("Dev", "time 900")
check("dev clock jump", service("Workspace"):GetAttribute("ClockOffset") == 900)
service("Workspace"):SetAttribute("ClockOffset", nil)
service("Workspace"):SetAttribute("Dev", "event RushHour")
Engine.run(0.2)
check("event command", Store.get("TownEvent") and Store.get("TownEvent").kind == "RushHour")
Events.finish()
Engine.studio = false

print("depot")
local R_DEPOT = serverEnv.require(Shared.DepotConfig)
data.cash, data.xp = 12000, 0
Economy.pushProfile(player)
check("depot locked at level 1", not remote("HireCourier"))
data.xp = 5000
Engine.run(0.5)
check("hire charges the listed price", remote("HireCourier") and data.cash == 7000 and data.depot.couriers == 1, data.cash)
Engine.run(0.5)
check("second courier costs more", remote("HireCourier") and data.cash == 7000 - R_DEPOT.cost(1), data.cash)
Engine.run(0.5)
check("cannot hire without cash", not remote("HireCourier"))
Engine.skip(120)
Engine.run(5)
c0 = data.cash
check("couriers earn at the stated rate", data.depot.banked > 0 and data.depot.banked <= 2 * R_DEPOT.PayPerMinute * 3, data.depot.banked)
check("collect pays the safe out once", remote("CollectDepot") and data.cash > c0 and data.depot.banked < 1)
Engine.run(0.6)
data.depot.banked, data.depot.seen = 0, os.time() - 100 * 3600
S("DepotService").addPlayer(player)
check("offline pay is capped", math.abs(data.depot.banked - R_DEPOT.cap(data.depot.couriers)) < 1, data.depot.banked)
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
check("long break restarts at day 1", remote("ClaimDaily") and data.daily.index == 1)
check("quests roll over", #data.quests.list == 4)
check("playtime locked early", not remote("ClaimPlaytime", 6))
Engine.skip(200)
check("playtime reward after 3 minutes", remote("ClaimPlaytime", 1))
Engine.run(1)
check("playtime reward once", not remote("ClaimPlaytime", 1))
check("junk quest index refused", not remote("ClaimQuest", 77))
Quests.progress(player, S("QuestService") and "deliveries", 0)
local quest = data.quests.list[1]
quest.progress = 1e6
Engine.run(1)
c0 = data.cash
check("quest claim", remote("ClaimQuest", 1) and data.cash > c0 and quest.claimed)
Engine.run(1)
check("quest claim once", not remote("ClaimQuest", 1))

print("rush shift")
local Shift = S("ShiftService")
local xpBefore = data.xp
data.xp = 0
check("shift locked at level 1", not remote("StartShift"))
data.xp = 5000
Engine.run(1.1)
check("shift starts", remote("StartShift") and Store.get("Shift").active)
Engine.run(1.1)
check("cannot start twice", not remote("StartShift"))
for _ = 1, 4 do
	Shift.drop(player)
end
c0 = data.cash
Engine.skip(485)
Engine.run(1)
check("four drops earn bronze", data.cash == c0 + Store.get("Shift").medals[1] and Store.get("ShiftResult").medal == 1 and data.shiftBest == 4, data.cash - c0)
check("cooldown between shifts", not Store.get("Shift").active and not remote("StartShift"))
Shift.removePlayer(player)
Engine.run(1.1)
check("leaving does not clear the cooldown", not remote("StartShift") and Data.reconcile({ shiftReady = data.shiftReady }).shiftReady == math.floor(data.shiftReady))
Shift.drop(player)
check("drops outside a shift do not count", data.shiftBest == 4)
data.xp = xpBefore

print("city sprint")
local Race, RaceConfig = S("SprintService"), serverEnv.require(Shared.SprintConfig)
xpBefore, data.xp = data.xp, 0
check("sprint locked at level 1", not remote("Sprint"))
data.xp = 5000
data.sprint = { week = 0, best = 0, medal = 0 }
if S("DeliveryService").isBusy(player) then
	Engine.run(1.1)
	check("no sprint during a delivery", not remote("Sprint"))
	remote("CancelJob")
end
Engine.run(1.1)
if not Vehicles.get(player).seat.Occupant then
	Vehicles.seat(player)
	Engine.run(1)
end
check("sprint starts", remote("Sprint") and Store.get("Sprint").active and Store.get("Sprint").startedAt == 0)
local raceCar = Vehicles.get(player)
local course = RaceConfig.course(RaceConfig.week())
local garage = raceCar.model:GetPivot()
local function visit(i, honest)
	local p = course.points[i]
	raceCar.model:PivotTo(Engine.roblox.CFrame.new(p.x, 3, p.z))
	if honest then
		raceCar.seenAt, raceCar.jumped = nil, -math.huge
	end
	Race.step()
	Engine.run(0.05) -- lets the client hear about it
end
Engine.run(0.5)
visit(1, true)
check("the clock starts on the line", Store.get("Sprint").next == 2 and Store.get("Sprint").startedAt > 0)
visit(3, true)
check("checkpoints cannot be skipped", Store.get("Sprint").next == 2)
visit(2, false)
check("teleporting ends the run", not Store.get("Sprint").active)
Engine.run(6)
raceCar.seenAt, raceCar.jumped = nil, -math.huge
c0 = data.cash
check("sprint restarts", remote("Sprint"))
for i = 1, #course.points do
	visit(i, true)
	if i == 1 then
		Engine.skip(RaceConfig.goal(RaceConfig.week(), 2, raceCar.stats.topSpeed) - 1)
	end
end
local result, prizes = Store.get("SprintResult"), Store.get("Sprint").cash
check("a silver time pays bronze and silver", result.medal == 2 and data.cash - c0 == prizes[1] + prizes[2] and data.sprint.medal == 2, data.cash - c0)
Engine.run(1.1)
raceCar.seenAt, raceCar.jumped = nil, -math.huge
c0 = data.cash
remote("Sprint")
for i = 1, #course.points do
	visit(i, true)
	if i == 1 then
		Engine.skip(RaceConfig.goal(RaceConfig.week(), 1, raceCar.stats.topSpeed) - 1)
	end
end
check("the same medals never pay twice", data.cash == c0 and not Store.get("SprintResult").best and data.sprint.medal == 2)
raceCar.seenAt = nil
raceCar.model:PivotTo(garage)
data.xp = xpBefore

print("heavy loads")
local StoreModule = CL("Store")
local real = StoreModule.get("Delivery")
local light = Drive.ride and Drive.ride.stats.accel
if light then
	StoreModule.set("Delivery", { stage = "ToDropoff", deadline = nil, target = RN.LocationById[far.id].id, stop = 1, integrity = 1, loading = false, job = { id = "T", type = "Standard", item = "Piano", modifier = "Heavy", bonus = 10, payment = 100, dropoffs = { far.id }, timeLimit = 60 } })
	check("a heavy load slows the car", Drive.ride.stats.accel < light * 0.8)
	StoreModule.set("Delivery", real)
	check("and unloading restores it", Drive.ride.stats.accel == light)
end

print("milestones")
local MiS = S("MilestoneService")
data.deliveries, data.milestones, data.stats = 39, {}, { distance = 5 }
MiS.check(player)
check("tier not reached is refused", remote("ClaimMilestone", "deliveries") and not remote("ClaimMilestone", "streakk"))
Engine.run(0.5)
check("next tier waits for its goal", not remote("ClaimMilestone", "deliveries") and data.milestones.deliveries == 1)
check("locked paint refused", not remote("Respray", "DeliveryVan", 13))
data.deliveries = 40
Engine.run(0.5)
c0 = data.cash
check("claiming pays the tier once", remote("ClaimMilestone", "deliveries") and data.cash == c0 + 1200 and data.milestones.deliveries == 2)
Engine.run(0.5)
check("unlocked paint works", remote("Respray", "DeliveryVan", 13) and data.paints.DeliveryVan == 13)
local dressed = Vehicles.get(player)
check("glow needs its milestone", not remote("SetGlow", dressed.stats.id, 2) and not remote("SetGlow", dressed.stats.id, 0.5))
Engine.run(0.5)
check("glow is drawn on the car", remote("SetGlow", dressed.stats.id, 1) and (Engine.run(0.2) or true) and dressed.model:FindFirstChild("Underglow") ~= nil)
Engine.run(0.5)
check("glow switches off", remote("SetGlow", dressed.stats.id, 0) and (Engine.run(0.2) or true) and dressed.model:FindFirstChild("Underglow") == nil)
Quests.progress(player, "distance", 100)
Quests.progress(player, "nonsense", 100)
check("lifetime stats count only known things", data.stats.distance == 105 and data.stats.nonsense == nil)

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
check("cash pack granted", receipt(small.id, "p1"):find("PurchaseGranted") and data.cash == c0 + 2500)
check("same receipt never grants twice", receipt(small.id, "p1"):find("PurchaseGranted") and data.cash == c0 + 2500)
Engine.storeFailures = 30 -- enough for any autosave that lands in the same moment
check("not confirmed while saving fails", receipt(small.id, "p2"):find("NotProcessedYet") and data.cash == c0 + 5000)
Engine.storeFailures = 0
check("retry confirms without a second grant", receipt(small.id, "p2"):find("PurchaseGranted") and data.cash == c0 + 5000)
check("unknown product refused", receipt(5, "p3"):find("NotProcessedYet"))
Engine.fire(service("MarketplaceService"), "PromptGamePassPurchaseFinished", player, MC.ByKey.BigRig.id, true)
Engine.skip(50)
check("faked gamepass purchase grants nothing", not Economy.owns(player, "BigStomper"))
Engine.owned[`1001:{MC.ByKey.VoltEV.id}`] = true
Engine.fire(service("MarketplaceService"), "PromptGamePassPurchaseFinished", player, MC.ByKey.VoltEV.id, true)
Engine.run(0.5)
check("gamepass car owned immediately", Economy.owns(player, "VoltEV"))
check("gamepass car never written to the save", data.owned.VoltEV == nil)
Engine.run(4)
check("gamepass car drives", remote("SpawnVehicle", "VoltEV"))
Engine.run(1)

print("saving")
local expected = data.cash
Engine.fire(service("Players"), "PlayerRemoving", player)
player.Parent = nil
Engine.run(1)
local saved = Engine.stores.DeliveryRush_Player_v1.Player_1001
check("saved on leave", saved and saved.data.cash == expected and saved.data.owned.DeliveryVan)
check("lock released", saved and saved.lock == nil)
local late
Engine.task.spawn(function()
	late = Data.write(player, { cash = 1 }, false)
end)
Engine.run(0.5)
check("a late save cannot touch a released profile", late == false and saved.data.cash == expected and Engine.stores.DeliveryRush_Player_v1.Player_1001.lock == nil)
check("car removed", #service("Workspace").Vehicles:GetChildren() == 0)
local again = Engine.addPlayer("Tester", 1001, false)
Engine.fire(service("Players"), "PlayerAdded", again)
Engine.run(1)
check("reload restores progress", Data.get(again) and Data.get(again).cash == expected and Data.get(again).upgrades.DeliveryVan.Engine == 1)
-- a different server holds the lock
Engine.stores.DeliveryRush_Player_v1.Player_7 = { data = { cash = 999 }, lock = { id = "other", time = 1.8e9 + 1e9 } }
local locked = Engine.addPlayer("Locked", 7, false)
Engine.fire(service("Players"), "PlayerAdded", locked)
Engine.skip(40)
check("locked save is never overwritten", Engine.stores.DeliveryRush_Player_v1.Player_7.data.cash == 999 and Data.waitForProfile(locked, 1).persistent == false)
check("corrupt save repaired", (function()
	local d = Data.reconcile({ cash = 0 / 0, owned = { Nope = true, Supercar = true }, equipped = "Nope", paints = { Supercar = "x" } })
	return d.cash == 500 and not d.owned.Nope and d.owned.Supercar and d.equipped == "Hatchback"
end)())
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
