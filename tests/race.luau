--[[ lune run tests/race   (needs build/DeliveryRush.rbxl: rojo build -o build/DeliveryRush.rbxl)
	The speedway race from the invitation to the trip back, with the real server and client. The player's car is moved
	along the fast way round instead of being steered, which is quick; how cars and racers really go round is measured by
	tests/racecheck. Shared out like the other tests: "race one" is somebody on their own in a starter car, "race two" is
	two players from different towns.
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
local service = Engine.service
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
local saves = {}
Data.load = function(player)
	local profile = load(player)
	local d = profile.data
	for key, value in saves[player.Name] or {} do
		d[key] = value
	end
	return profile
end
local function join(name, id, isLocal, save)
	saves[name] = save
	local player = Engine.addPlayer(name, id, isLocal)
	Engine.fire(service("Players"), "PlayerAdded", player)
	local at = R("CityData").Points.player
	Engine.spawnCharacter(player, at.x, at.z)
	return player
end

print("boot")
R("EventConfig").FirstEventAfter = 1e6 -- no other event gets in the way
Engine.task.spawn(Engine.load(Server, serverEnv))
local played = { deliveries = 12, funnelSeen = 2 ^ 20 - 1, goalsDone = 3, raidsEscaped = 1, eventIn = 5 }
local player = join("Tester", 1001, true, table.clone(played))
Engine.task.spawn(Engine.load(Client, clientEnv))
Engine.run(6)
local Store, Drive = CL("Store"), CL("Drive", "DriveController")
local Race, Events, Vehicles, Deliveries, Moments = S("RaceService"), S("EventService"), S("VehicleService"), S("DeliveryService"), S("Moments")
local Track, Config, Geometry = R("RaceTrack"), R("EventConfig").Town.Race, R("VehicleGeometry")
local Run, Racers = CL("Drive", "RaceRun"), CL("World", "Racers")
local screen = player.PlayerGui
local function camera()
	return service("Workspace").CurrentCamera.CFrame.Position
end
check("in the car, no script errors", Drive.ride ~= nil and #Engine.errors == 0, `{Drive.ride} {#Engine.errors}`)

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

-- Takes cars round at a share of their top speed, a tenth of a second at a time
local function lap(drivers, seconds, untilFn)
	local stop = Engine.now() + seconds
	while Engine.now() < stop do
		for _, d in drivers do
			local vehicle = Vehicles.get(d.player)
			if vehicle and Moments.racing(d.player) then
				d.s += vehicle.stats.topSpeed * d.pace * 0.1
				local x, z, heading = Track.at(d.s, Track.line(d.s) * 0.8)
				local cf = Engine.roblox.CFrame.new(x, 0.1, z) * Engine.roblox.CFrame.Angles(0, heading, 0)
				vehicle.model:PivotTo(cf)
				vehicle.chassis.AssemblyLinearVelocity = cf.LookVector * vehicle.stats.topSpeed * d.pace
			end
		end
		Engine.step(0.1)
		if untilFn and untilFn() then
			return true
		end
	end
	return false
end
local function until_(seconds, fn)
	for _ = 1, seconds * 10 do
		if fn() then
			return true
		end
		Engine.step(0.1)
	end
	return fn()
end
local function away(vehicle, x, z)
	local p = vehicle.chassis.Position
	return math.sqrt((p.X - x) ^ 2 + (p.Z - z) ^ 2)
end

local half = process.args[1]
if half ~= "two" then
	print("the invitation")
	local data = Data.get(player)
	Events.begin("Race")
	Engine.run(0.3)
	local event = Store.get("TownEvent")
	check("everybody is asked, for a minute", event and event.kind == "Race" and math.abs(event.endsAt - clock() - 60) < 1.5, event and event.endsAt)
	check("the first prize is about 1000 for a beginner", event.prizes[1] >= 1000 and event.prizes[1] <= 1200, event.prizes[1])
	local invite = screen.RaceInvite.Invite
	check(
		"it is on the screen, with that prize and both answers",
		invite.Visible and invite.Prize.Text:find("£1,000") and invite.Join.Visible and invite.Decline.Visible,
		invite.Prize.Text
	)
	check("and is not told twice", #screen.Toasts.Stack:GetChildren() == 2, #screen.Toasts.Stack:GetChildren()) -- its list and its scale
	Engine.run(7)
	check("it stays when other notices go", invite.Visible)
	check("second and third are smaller", event.prizes[2] < event.prizes[1] and event.prizes[3] < event.prizes[2] and event.prizes[3] > 0)
	local xp, owned = data.xp, data.owned
	data.xp = 30000
	S("EconomyService").pushProfile(player)
	Engine.run(0.2)
	local more = Store.get("TownEvent").prizes[1]
	data.xp, data.owned = 1e6, table.clone(owned)
	for _, car in R("VehicleConfig").List do
		data.owned[car.id] = true
	end
	S("EconomyService").pushProfile(player)
	Engine.run(0.2)
	local most = Store.get("TownEvent").prizes[1]
	check("it grows with the player, up to 5000", more > event.prizes[1] and most == 5000, `{event.prizes[1]} {more} {most}`)
	data.xp, data.owned = xp, owned
	S("EconomyService").pushProfile(player)
	check("the invitation shows it at once", screen.RaceInvite.Invite.Prize.Text:find("£5,000") ~= nil, screen.RaceInvite.Invite.Prize.Text)
	check("declining is taken", remote("JoinRace", false) and Store.get("TownEvent").joined == false)
	check("and puts it away", not invite.Visible and not screen.RaceInvite.Ready.Visible)
	Engine.run(0.4)
	check("changing your mind works", remote("JoinRace", true) and Store.get("TownEvent").joined == true and Store.get("TownEvent").going == 1)
	check(
		"a small plate counts down",
		screen.RaceInvite.Ready.Visible and screen.RaceInvite.Ready.Starts.Text:find("RACE IN 0:") ~= nil,
		screen.RaceInvite.Ready.Starts.Text
	)

	print("taken to the grid, in the middle of a delivery")
	assert(remote("AcceptJob", Store.get("Offers").jobs[1].id))
	Engine.run(1)
	check("nothing happens before the minute is over", not Moments.racing(player) and Race.current() == nil)
	Engine.skip(50)
	for _ = 1, 15 do
		Events.step()
		Engine.step(0.1)
	end
	check("then it starts, with one player", Race.current() ~= nil and Moments.racing(player), Race.current())
	check(
		"on the grid within seconds",
		until_(8, function()
			return Race.current().startsAt ~= nil
		end)
	)
	local race = Race.current()
	local mine = nil
	for _, entry in race.entries do
		mine = if entry.player then entry else mine
	end
	local vehicle = Vehicles.get(player)
	local gx, gz = Track.at(mine.body.s, mine.body.side)
	check("eight cars, seven of them ours", #race.entries == 8 and mine.id == 8, #race.entries)
	check("in a painted box, facing the way round", away(vehicle, gx, gz) < 2 and vehicle.chassis.CFrame.LookVector.X > 0.99, away(vehicle, gx, gz))
	local gate, across = service("Workspace").City:FindFirstChild("TrackGate"), {}
	for _, block in if gate then gate:GetDescendants() else {} do
		local at, half = block:IsA("BasePart") and block.CanCollide and block.Position, block:IsA("BasePart") and block.Size / 2
		if at and at.Y + half.Y > 2.5 and at.Y - half.Y < 1.5 and math.abs(at.Z + 1516) < 1 then
			table.insert(across, { at.X - half.X, at.X + half.X })
		end
	end
	table.sort(across, function(a, b)
		return a[1] < b[1]
	end)
	local reach = -31.2
	for _, block in across do
		reach = if block[1] < reach + 1 then math.max(reach, block[2]) else reach
	end
	check("the way in is closed from wall to wall, at the height of a car", reach > 30.8, reach)
	check("the delivery clock waits", Store.get("Delivery").pausedAt ~= nil)
	check(
		"no job, trip, trial or other car meanwhile",
		not remote("AcceptJob", "x") and not remote("Travel", "Manhaven") and not remote("TimeTrial") and not remote("SpawnVehicle", "Hatchback")
	)
	local seen = Store.get("RaceField")
	check("the field is sent to everybody", seen and #seen.cars == 8 and seen.cars[1].car ~= nil and seen.cars[8].userId == 1001)

	Engine.run(1.5)
	check("racers are drawn for everybody", #service("Workspace").Racers:GetChildren() >= 7, #service("Workspace").Racers:GetChildren())
	check("the board takes the place of the delivery", screen.Race.Board.Visible and not screen.Hud.Delivery.Visible and not screen.Hud.NextJob.Visible)
	check("no arrows to the delivery", CL("World", "Navigator").target == nil)
	check(
		"no menus in a race",
		(function()
			CL("UI", "Garage").open()
			CL("UI", "Maps").open()
			return CL("UI", "Garage").page() == nil and not CL("UI", "Maps").isOpen()
		end)()
	)
	check("the car is held", Run.placed and Drive.pilot ~= nil and Drive.pilot().throttle == 0)

	local function tags()
		local n = 0
		for _, each in service("Workspace").Racers:GetDescendants() do
			n += if each:IsA("BillboardGui") and each.Enabled then 1 else 0
		end
		return n
	end
	check("no names on the grid", tags() == 0, tags())
	local function nearest()
		local least = math.huge
		for _, spot in Racers.spots() do
			least = math.min(least, away(vehicle, spot.X, spot.Z))
		end
		return least
	end
	local function room() -- the least road between any two of them, bumper to bumper
		local spots, least = Racers.spots(), math.huge
		for i = 1, #spots do
			for j = i + 1, #spots do
				local long = (Geometry[race.entries[i].car].length + Geometry[race.entries[j].car].length) / 2
				least = math.min(least, (spots[i] - spots[j]).Magnitude - long)
			end
		end
		return least
	end
	local before = nearest()
	Racers.film(34, Run.side)
	check("nobody next to us in the picture of the finish", before < 23 and nearest() > 24, `{before} {nearest()}`)
	check("and no two others in the same place", #Racers.spots() == 7 and room() > 3.5, room())
	Engine.run(2)
	check("nobody drives through anybody in it either", race.startsAt - clock() > 0.5 and room() > 3.5, `{race.startsAt - clock()} {room()}`)
	Racers.show = nil
	Engine.run(0.2)

	local record = clientEnv.Instance.new("TextLabel") -- on the big screen, which is not in this small world
	record.Name = "LapRecord"
	record.Parent = service("Workspace").City

	print("three laps")
	local early = race.entries[1].body.s
	Engine.run(math.max(0, race.startsAt - clock() - 0.3))
	check("nobody moves before the green light", race.entries[1].body.s == early and math.abs(vehicle.chassis.AssemblyLinearVelocity.Magnitude) < 1)
	local cash, startXP = data.cash, data.xp
	local driver = { player = player, s = mine.body.s, pace = 1 }
	local laps, said = {}, {}
	Engine.run(0.5)
	check("then those of the cars around us", tags() >= 1 and tags() <= 2, tags())
	local home = lap({ driver }, 200, function()
		laps[Store.get("Race") and Store.get("Race").lap or 0] = true
		said[if screen.Race.Count.Visible then screen.Race.Count.Text else ""] = true
		return Store.get("RaceResult") ~= nil
	end)
	local result = Store.get("RaceResult")
	check("laps are counted", laps[1] and laps[2] and laps[3])
	check("and called out", said["GO!"] and said["LAP 2"] and said["FINAL LAP!"] and said[""])
	Engine.run(2.2)
	check("a camera in the stand films the finish", Run.filming and Store.get("Finish") and camera().Z > -1530 and camera().X > 150, camera())
	local shown = screen.Race.Result
	check(
		"with the place and the money",
		shown.Visible and shown.Place.Text == "1ST PLACE" and shown.Won.Text:find("£1,000") ~= nil,
		`{shown.Place.Text} {shown.Won.Text}`
	)
	check("and nothing else on the screen", not screen.Hud.Enabled and not screen.Minimap.Enabled and not screen.Race.Board.Visible)
	check(
		"the car drives itself down the straight, slowly",
		(function()
			local p = Vehicles.get(player).chassis
			return Drive.pilot ~= nil and p.AssemblyLinearVelocity.Magnitude < 45 and math.abs(p.Position.Z + 1560) < 22
		end)(),
		Vehicles.get(player).chassis.AssemblyLinearVelocity.Magnitude
	)
	local quickest = Track.Length / vehicle.stats.topSpeed
	check(
		"the big screen shows the quickest lap",
		record.Text:match("^%d:%d%d%.%d%d$") and math.abs(tonumber(record.Text:sub(1, 1)) * 60 + tonumber(record.Text:sub(3)) - quickest) < 1.5,
		`{record.Text} {quickest}`
	)
	check("over the line at top speed first, against starter cars", home and result.place == 1, result and result.place)
	check(string.format("in %.0f s", result.seconds), math.abs(result.seconds - 3 * Track.Length / vehicle.stats.topSpeed) < 4)
	check(
		"paid once, what the invitation said",
		result.cash == mine.prizes[1] and data.cash - cash >= result.cash and data.cash - cash < result.cash + 400,
		data.cash - cash
	)
	check("and experience", data.xp - startXP == Config.xp[1], data.xp - startXP)

	print("afterwards")
	check(
		"taken back within ten seconds",
		until_(10, function()
			return not Moments.racing(player)
		end)
	)
	Engine.run(1)
	vehicle = Vehicles.get(player)
	local p = vehicle.chassis.Position
	check("to the road just outside the track", math.abs(p.X) < 25 and p.Z > -1494 and p.Z < -1380, `{p.X} {p.Z}`)
	check("in the car, facing away from it", Drive.ride ~= nil and vehicle.chassis.CFrame.LookVector.Z > 0.9, vehicle.chassis.CFrame.LookVector.Z)
	Engine.run(1)
	check("the ordinary screen is back", screen.Hud.Enabled and screen.Hud.Delivery.Visible and screen.Menu.Enabled and not screen.Race.Result.Visible)
	check(
		"the camera is behind the car again",
		(camera() - vehicle.chassis.Position).Magnitude < 40 and not Run.filming,
		(camera() - vehicle.chassis.Position).Magnitude
	)
	check("and the player has the wheel", Drive.pilot == nil)
	check("the delivery goes on", Store.get("Delivery") and Store.get("Delivery").pausedAt == nil and Deliveries.isBusy(player))
	Engine.run(1)
	check("the track is open again", Race.current() == nil and service("Workspace").City:FindFirstChild("TrackGate") == nil and Store.get("RaceField") == false)
	check("our racers are gone", #service("Workspace").Racers:GetChildren() == 0 and #Racers.spots() == 0)
	check("no script errors", #Engine.errors == 0)
end

if half ~= "one" then
	print("two players from different towns")
	local rich = table.clone(played)
	rich.xp, rich.maps, rich.map = 60000, { Manhaven = true }, "Manhaven"
	rich.owned, rich.equipped = { Hatchback = true, Supercar = true }, "Supercar"
	local other = join("Visitor", 1002, false, rich)
	Engine.run(6)
	local before = Vehicles.get(other).chassis.Position
	check("one of them works in Manhaven", R("MapConfig").at(before.X).id == "Manhaven", before.X)
	Race.now({ player, other })
	check(
		"both on the grid",
		until_(12, function()
			local race = Race.current()
			return race ~= nil and race.startsAt ~= nil
		end)
	)
	local race = Race.current()
	check("six of ours make it eight", #race.entries == 8 and race.entries[7].player and race.entries[8].player and not race.entries[6].player)
	check("each with a prize of their own", race.entries[7].prizes[1] ~= race.entries[8].prizes[1], race.entries[7].prizes[1])
	local fast, slow = race.entries[7], race.entries[8]
	check("the quicker car in front", fast.player == other)
	Engine.run(math.max(0, race.startsAt - clock()) + 0.2)
	local drivers = { { player = other, s = fast.body.s, pace = 0.98 }, { player = player, s = slow.body.s, pace = 0.4 } }
	local cash = Data.get(other).cash
	lap(drivers, 100, function()
		return fast.place ~= nil
	end)
	check("the quicker car wins", fast.place == 1 and Data.get(other).cash >= cash + fast.prizes[1], fast.place)
	check("the other is still racing", Moments.racing(player) and slow.place == nil)
	check(
		"and home to Manhaven",
		until_(10, function()
			return not Moments.racing(other)
		end)
	)
	Engine.run(1)
	local after = Vehicles.get(other).chassis.Position
	check("to the street they came from", (after - before).Magnitude < 60 and Data.get(other).map == "Manhaven", (after - before).Magnitude)
	check(
		"the slow one is not waited for all day",
		lap({ drivers[2] }, 120, function()
			return slow.place ~= nil
		end),
		slow.body.s / Track.Length
	)
	check("placed where they are, without a prize", slow.place == 8 and Store.get("RaceResult").timeUp and Store.get("RaceResult").cash == 0, slow.place)
	Engine.run(1)
	local shown = screen.Race.Result
	check(
		"told so, with nothing else on the screen",
		shown.Visible and shown.Heading.Text == "TIME IS UP" and not screen.Hud.Enabled and not screen.Minimap.Enabled
	)
	Engine.run(7)
	check("everything is over", Race.current() == nil and not Moments.racing(player) and screen.Hud.Enabled and not shown.Visible)

	print("giving up, and leaving the game")
	Race.now({ player, other })
	until_(12, function()
		return Race.current() and Race.current().startsAt ~= nil
	end)
	Engine.run(math.max(0, Race.current().startsAt - clock()) + 1)
	check("one gives up", remote("JoinRace", false))
	Engine.run(4)
	check("and is back at work without a prize", not Moments.racing(player) and Race.current() ~= nil and Vehicles.get(player).chassis.Position.Z > -1494)
	Engine.fire(service("Players"), "PlayerRemoving", other)
	other.Parent = nil
	Engine.run(1.5)
	check("the other leaves, and the race ends", Race.current() == nil)
	check(
		"nobody, no race",
		(function()
			Race.now({})
			Engine.run(0.5)
			return Race.current() == nil
		end)()
	)
	check("no script errors", #Engine.errors == 0)
end

print(`\n{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
