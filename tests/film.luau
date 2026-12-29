--[[ lune run tests/film take   and   lune run tests/film stops   (needs build/DeliveryRush.rbxl: rojo build -o build/DeliveryRush.rbxl)
	Films the whole trailer in the imitation of Roblox: does the car get round the route in time, do the raiders keep up, does
	every cut land on the beat, and is everything put back afterwards. TRACE=1 prints the drive.
	There are no walls or shops here, so how a shot looks has to be judged in Studio. ]]
local process = require("@lune/process")
local Engine = require("./engine")

local passed, failed = 0, 0
local function check(name, ok, info)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print(`  {if ok then "ok  " else "FAIL"} {name}  {if ok then "" else tostring(info or "")}`)
end

Engine.loadPlace("build/DeliveryRush.rbxl")
local serverEnv, clientEnv = Engine.environment({}), Engine.environment({})
local service = Engine.service
local Server, Client = service("ServerScriptService").Server, service("StarterPlayer").StarterPlayerScripts.Client
local Shared, Workspace = service("ReplicatedStorage").Shared, service("Workspace")
local function S(name)
	return serverEnv.require(Server[name])
end
local function CL(...)
	local at = Client
	for _, n in { ... } do
		at = at[n]
	end
	return clientEnv.require(at)
end

Engine.task.spawn(Engine.load(Server, serverEnv))
local player = Engine.addPlayer("Tester", 1001, true)
Engine.fire(service("Players"), "PlayerAdded", player)
local Points = serverEnv.require(Shared.CityData).Points
Engine.spawnCharacter(player, Points.player.x, Points.player.z)
Engine.task.spawn(Engine.load(Client, clientEnv))
Engine.run(24) -- the opening scene plays
local Store, Drive, Film = CL("Store"), CL("Drive", "DriveController"), CL("Film")
local Config = clientEnv.require(Shared.FilmConfig)
local Raids, Data = S("RaidService"), S("DataService")
check("no errors before filming", #Engine.errors == 0 and Drive.ride ~= nil, Engine.errors[1])

local function send(text)
	Workspace:SetAttribute("Dev", text)
	Engine.run(0.3)
end

print("outside Studio")
send("film")
check("the command does nothing", Film.take == nil and not Store.get("Filming") and not Raids.isActive(player))
check("nor does the server's half", S("FilmService").start(player) == false)
S("Network").send(player, "Film", { goesAt = Workspace:GetServerTimeNow() })
Engine.run(0.5)
check("nor does a player's game listen", Film.take == nil and Drive.pilot == nil)
Workspace:SetAttribute("Dev", nil)
Engine.run(5)

Engine.studio = true
S("DevTools").start()
S("Network").send(player, "Film", {})
Engine.run(0.1)
Film.start()

local camera = Workspace.CurrentCamera
local Tune = CL("Film", "Autopilot").Tune -- TUNE="limit=0.9 early=0.1" tries other numbers for the corners
for key, value in (process.env.TUNE or ""):gmatch("(%a+)=([%d%.%-]+)") do
	Tune[key] = tonumber(value)
end
-- plays the song along with the clock, in the uneven steps the engine reports it in
local function roll(seconds, each)
	local rate = 1 / 60
	for _ = 1, math.ceil(seconds / rate) do
		local take = Film.take
		if take then
			local song = Engine.raw[take.song].props
			song.IsLoaded = true
			song.IsPlaying = take.playing
			if take.playing then
				song.TimePosition = (song.TimePosition or 0) + rate
			end
		end
		-- the raiders' boxes are moved by Roblox's physics, which this engine only does for cars
		for _, item in Workspace.Raiders:GetChildren() do
			if item.Name == "Hull" then
				item.CFrame += item.AssemblyLinearVelocity * rate
			end
		end
		Engine.step(rate)
		if each and Film.take then
			each(Film.take)
		end
	end
end

local function enabled()
	local n = 0
	for _, gui in player.PlayerGui:GetChildren() do
		if gui.ClassName == "ScreenGui" and gui.Enabled and gui.Name ~= "Film" then
			n += 1
		end
	end
	return n
end

-- After a take: on a road, standing still, free to drive off and with its driver in it
local function parked(label)
	Engine.run(1)
	local vehicle = S("VehicleService").get(player)
	local at, speed = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity.Magnitude
	local off = clientEnv.require(Shared.RoadNetwork).snap(at.X, at.Z).off
	check(label, off < 14 and speed < 3 and not vehicle.chassis.Anchored and vehicle.seat.Occupant ~= nil, `{off} off, {speed} fast`)
end

local function take_(label)
	print(label)
	local before = { screens = enabled(), world = CL("Audio").group("World").Volume, menus = CL("Audio").group("Interface").Volume }
	send("film")
	check("starts", Film.take ~= nil and Store.get("Filming") == true)
	roll(0.2)
	check("nothing drawn over the picture", enabled() == 0, enabled())
	local start = Drive.ride.chassis.Position
	check("the car is at the start", math.abs(start.X - Config.Route[1].x) < 2 and math.abs(start.Z - Config.Route[1].z) < 2, start)
	local drifts, sliding, nitroAt, worst, close, alongside, last = 0, 0, nil, 0, 0, 0, -1
	local swallowed = 0
	local inside, frames, jump, eye, cut = 0, 0, 0, nil, 0
	local lost = false
	local wide: { [number]: { number } } = {} -- studs left and right of the line in each drifted corner, and the biggest slide
	roll(3 + Config.Length + Config.Hold + 1, function(take)
		if not take.playing then
			return
		end
		local t, ride = take.clock, Drive.ride
		local telemetry = Drive.telemetry
		for i, zone in take.pilot.path.corners do
			if zone.drift and take.pilot.s > zone.from - 10 and take.pilot.s < zone.to + 50 then
				local seen = wide[i] or { 0, 0, 0 }
				seen[1], seen[2] = math.min(seen[1], take.pilot.side), math.max(seen[2], take.pilot.side)
				seen[3] = math.max(seen[3], math.deg(math.abs(telemetry.slideAngle)))
				wide[i] = seen
			end
		end
		if telemetry.drifting and math.abs(telemetry.slideAngle) > 0.2 then
			sliding += 1 / 60
		else
			if sliding > 0.6 then
				drifts += 1
			end
			sliding = 0
		end
		if Drive.nitroActive and not nitroAt then
			nitroAt = t
		end
		worst = math.max(worst, math.abs(take.pilot.side))
		local p = ride.chassis.Position
		local nearest = math.huge
		for _, cf in CL("World", "Raiders").shown() do
			nearest = math.min(nearest, (cf.Position - p).Magnitude)
			local at = cf:PointToObjectSpace(camera.CFrame.Position)
			if math.abs(at.X) < 4 and math.abs(at.Z) < 9 and at.Y < 4.5 then
				swallowed += 1
				if process.env.TRACE then
					print(string.format("   IN A RAIDER in %s at %.2f (%.1f, %.1f, %.1f)", Config.Shots[take.cut].name, t, at.X, at.Y, at.Z))
				end
			end
		end
		if t > 7 and t < Config.Length then
			frames += 1
			close += if nearest < 60 then 1 else 0
		end
		if (camera.CFrame.Position - p).Magnitude < 5 then
			inside += 1
		end
		if eye and take.cut == cut then
			local moved = (camera.CFrame.Position - eye).Magnitude
			if process.env.TRACE and moved > 4 then
				print(string.format("   JUMP %.1f in %s at %.2f", moved, Config.Shots[cut].name, t))
			end
			jump = math.max(jump, moved)
		end
		eye, cut = camera.CFrame.Position, take.cut
		if process.env.TRACE and t - last >= 0.5 then
			last = t
			local raiders = ""
			for _, cf in CL("World", "Raiders").shown() do
				local at = ride.chassis.CFrame:PointToObjectSpace(cf.Position)
				raiders ..= string.format(" (%.0f,%.0f)", at.X, -at.Z)
			end
			print(
				string.format(
					"   %s\n   %5.2f %-10s s%.0f side%.1f v%.0f slide%.0f steer%.2f%s at(%.0f,%.0f) raiders%s eye y%.1f",
					Raids.debug(player),
					t,
					Config.Shots[take.cut].name,
					take.pilot.s,
					take.pilot.side,
					telemetry.forwardSpeed,
					math.deg(telemetry.slideAngle),
					Drive.steer,
					if Drive.nitroActive then " N" else "",
					p.X,
					p.Z,
					raiders,
					camera.CFrame.Position.Y
				)
			)
		end
		lost = lost or (Store.get("Raid") ~= nil and Store.get("Raid").over == "stolen")
	end)
	local tidy = true
	for i, seen in wide do
		tidy = tidy and seen[1] > -11 and seen[2] < 11
		print(string.format("   corner %d: %.1f left, %.1f right, slide %.0f", i, -seen[1], seen[2], seen[3]))
	end
	check("keeps to its line in the corners", tidy)
	check("every shot was used", #Film.cuts == #Config.Shots, #Film.cuts)
	local late = 0
	for _, c in Film.cuts do
		late = math.max(late, math.abs(c.at - c.wanted))
	end
	check("every cut within a frame of its beat", late <= 1 / 60 + 0.001, late)
	check("at least two drifts", drifts >= 2, drifts)
	check("nitro on the drop", nitroAt and math.abs(nitroAt - Config.Drop) < 0.15, nitroAt)
	check("stays on the road", worst < 17, worst)
	check("a raider close by most of the time", close / math.max(frames, 1) > 0.75, close / math.max(frames, 1))
	check("the parcel is kept", not lost)
	check("the camera is never inside the car", inside == 0, inside)
	check("nor inside a raider's", swallowed == 0, swallowed)
	check("the camera moves smoothly within a shot", jump < 5, jump)
	check("it ends by itself", Film.take == nil and Store.get("Filming") == false)
	Engine.run(0.5)
	check("the raiders and the parcel are gone", not Raids.isActive(player) and not Store.get("Delivery"), Raids.isActive(player))
	check("the wheel is handed back", Drive.pilot == nil)
	parked("the car stands on the road")
	check("the screens are back", enabled() == before.screens, `{enabled()} of {before.screens}`)
	check("the sound is back", CL("Audio").group("World").Volume == before.world and CL("Audio").group("Interface").Volume == before.menus)
	check("the song is gone", service("SoundService"):FindFirstChild("FilmSong") == nil)
	check("no errors", #Engine.errors == 0, Engine.errors[1])
end

local part = process.args[1] or "take"
if part == "take" then
	take_("a whole take")
	print(`{passed} passed, {failed} failed`)
	process.exit(if failed > 0 then 1 else 0)
end

print("ending early")
local guis = enabled()
send("film")
roll(8)
send("film stop")
roll(0.5)
check("film stop ends it", Film.take == nil and Drive.pilot == nil and not Raids.isActive(player) and enabled() == guis)
parked("and the car stands on the road")
send("film")
roll(8)
check("filming again", Film.take ~= nil)
Engine.task.spawn(S("VehicleService").reset, player)
roll(0.5)
check("a respawned car ends it", Film.take == nil and Drive.pilot == nil and enabled() == guis)
send("film")
roll(8)
Engine.task.spawn(Raids.stop, player, "stolen")
roll(0.5)
check("a lost parcel ends it", Film.take == nil and Drive.pilot == nil)
check("events may start again", S("EventService").held == false)
check("no errors", #Engine.errors == 0, Engine.errors[1])

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
