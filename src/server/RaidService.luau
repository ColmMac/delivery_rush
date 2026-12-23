--!strict
--[[
	Raider chases. Raiders are simulated as plain numbers on the server and drawn by clients, so they
	cost no physics. Stay clear of them for the duration (or deliver) for a bonus. Each time one sits
	alongside until the grab meter fills, another share of the pay is gone. Stopping is the worst thing to do:
	they grab much faster, a second car joins in, and they keep going until nearly everything is taken.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local Config = EventConfig.Raid

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local RaiderBrain = require(script.Parent.RaiderBrain)
local VehicleService = require(script.Parent.VehicleService)

-- "escaped" or "stolen", and the share of the pay that was taken
type Finish = (string, number) -> ()
type Raid = {
	raiders: { RaiderBrain.Raider },
	startsAt: number,
	endsAt: number,
	meter: number,
	gentle: boolean,
	bites: number, -- grabs so far
	pause: number, -- seconds until they can grab again
	slow: number, -- seconds the player has been sitting still
	finish: Finish,
}

local RaidService = {}
local raids: { [Player]: Raid } = {}
local lastRaid: { [Player]: number } = {}
local rng = Random.new()
local Positions = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Raiders") :: UnreliableRemoteEvent

function RaidService.isActive(player: Player): boolean
	return raids[player] ~= nil
end

function RaidService.meterOf(player: Player): number
	local raid = raids[player]
	return if raid then raid.meter else 0
end

local function push(player: Player, outcome: string?, lost: number?)
	local raid = raids[player]
	Network.send(
		player,
		"Raid",
		if raid
			then { startsAt = raid.startsAt, endsAt = raid.endsAt, meter = raid.meter, bites = raid.bites, lost = Config.Bites[raid.bites] or 0 }
			else { over = outcome or "cleared", lost = lost or 0 }
	)
end

-- Rolls the dice when a parcel is picked up. See Finish for what `finish` receives.
function RaidService.maybeStart(player: Player, jobType: string, finish: Finish)
	local data = DataService.get(player)
	if not data then
		return
	end
	local now = workspace:GetServerTimeNow()
	local certain = Config.Chance[jobType] == 1
	-- a player's first chase is guaranteed, with one slow-handed raider, and comes back until they escape one
	local first = data.raidsEscaped == 0
		and data.deliveries >= Config.FirstAfter
		and (Config.Chance[jobType] or 0) > 0
		and now - (lastRaid[player] or 0) >= Config.Cooldown
	if not certain and not first then
		if
			EconomyService.level(player) < Config.MinLevel
			or data.deliveries < Config.MinDeliveries
			or now - (lastRaid[player] or 0) < Config.Cooldown
			or rng:NextNumber() > (Config.Chance[jobType] or 0)
		then
			return
		end
	end
	RaidService.begin(player, if first then 1 elseif certain then 2 else 1, finish, first)
end

function RaidService.begin(player: Player, count: number, finish: Finish, gentle: boolean?)
	local now = workspace:GetServerTimeNow()
	lastRaid[player] = now
	raids[player] = {
		raiders = {},
		startsAt = now + Config.Warning,
		endsAt = now + Config.Warning + Config.Duration,
		meter = 0,
		gentle = gentle == true,
		bites = 0,
		pause = 0,
		slow = 0,
		finish = finish,
	}
	for i = 1, count do
		table.insert(raids[player].raiders, RaiderBrain.new(0, 0, 0, if i % 2 == 0 then 1 else -1))
	end
	push(player)
end

function RaidService.stop(player: Player, outcome: string?)
	local raid = raids[player]
	if raid then
		raids[player] = nil
		Positions:FireAllClients(player.UserId, {})
		local lost = Config.Bites[raid.bites] or 0
		if outcome == "escaped" and lost > 0 then
			outcome = "stolen" -- got away, but not with everything
		end
		push(player, outcome, lost)
		if outcome then
			raid.finish(outcome, lost)
		end
	end
end

-- Picks a road spot on a ring around the player
local function deploy(r: RaiderBrain.Raider, x: number, z: number)
	local start = rng:NextNumber() * math.pi * 2
	local best, bestMiss = nil :: any, math.huge
	for k = 0, 11 do
		local a = start + k * math.pi / 6
		local s = RoadNetwork.snap(x + math.cos(a) * Config.SpawnDistance, z + math.sin(a) * Config.SpawnDistance)
		local miss = math.abs(math.sqrt((s.x - x) ^ 2 + (s.z - z) ^ 2) - Config.SpawnDistance)
		if miss < bestMiss then
			best, bestMiss = s, miss
		end
	end
	r.x, r.z = best.x, best.z
	r.heading = math.atan2(-(x - r.x), -(z - r.z))
end

function RaidService.step(dt: number)
	local now = workspace:GetServerTimeNow()
	for player, raid in raids do
		local vehicle = VehicleService.get(player)
		if not vehicle or now < raid.startsAt then
			continue
		end
		local p, v = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity
		local slow = v.Magnitude < Config.SlowSpeed
		raid.slow = if slow then raid.slow + dt else math.max(0, raid.slow - dt * 0.5) -- being shoved about is not driving
		if raid.slow > Config.BackupAfter and #raid.raiders < 2 then
			table.insert(raid.raiders, RaiderBrain.new(0, 0, 0, 1))
		end
		local closest, packed = math.huge, {}
		for _, r in raid.raiders do
			if r.speed == 0 and r.x == 0 then
				deploy(r, p.X, p.Z)
			end
			local gap = RaiderBrain.step(r, p.X, p.Z, v.X, v.Z, vehicle.stats.topSpeed, dt)
			closest = math.min(closest, gap)
			table.insert(packed, { r.x, r.z, r.heading })
		end
		Positions:FireAllClients(player.UserId, packed)

		local grab = Config.GrabTime
			* (if EconomyService.hasPass(player, "ArmouredCargo") then 2 else 1)
			* (if raid.gentle then Config.FirstGrabFactor else 1)
			/ (if slow then Config.SlowFactor else 1)
		local before = raid.meter
		raid.pause = math.max(0, raid.pause - dt)
		raid.meter = math.clamp(raid.meter + (if closest <= Config.GrabRadius and raid.pause == 0 then dt / grab else -dt / Config.CoolTime), 0, 1)
		if raid.meter >= 1 then
			raid.bites += 1
			raid.meter, raid.pause = 0, Config.BitePause
			if raid.bites >= #Config.Bites then
				RaidService.stop(player, "stolen")
			else
				push(player)
			end
		elseif now >= raid.endsAt then
			RaidService.stop(player, "escaped")
		elseif raid.meter ~= before then
			push(player)
		end
	end
end

-- used by tests/integration to trace a chase
function RaidService.debug(player: Player): string
	local raid, vehicle = raids[player], VehicleService.get(player)
	if not raid or not vehicle then
		return ""
	end
	local r, p = raid.raiders[1], vehicle.chassis.Position
	return string.format("raider(%.0f,%.0f) v%.0f gap%.0f meter%.2f", r.x, r.z, r.speed, math.sqrt((r.x - p.X) ^ 2 + (r.z - p.Z) ^ 2), raid.meter)
end

function RaidService.removePlayer(player: Player)
	if raids[player] then
		raids[player] = nil
		Positions:FireAllClients(player.UserId, {})
	end
	lastRaid[player] = nil
end

function RaidService.start()
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			RaidService.step(math.min(acc, 0.25))
			acc = 0
		end
	end)
end

return RaidService
