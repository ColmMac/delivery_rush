--!strict
--[[
	Raider chases. Raiders are simulated as plain numbers on the server and drawn by clients, so they
	cost no physics. Stay clear of them for the duration (or deliver) for a bonus; let one sit
	alongside until the grab meter fills and part of the pay is gone.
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

type Raid = { raiders: { RaiderBrain.Raider }, startsAt: number, endsAt: number, meter: number, gentle: boolean, finish: (string) -> () }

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

local function push(player: Player, outcome: string?)
	local raid = raids[player]
	Network.send(player, "Raid", if raid then { startsAt = raid.startsAt, endsAt = raid.endsAt, meter = raid.meter } else { over = outcome or "cleared" })
end

-- Rolls the dice when a parcel is picked up. `finish` receives "escaped" or "stolen".
function RaidService.maybeStart(player: Player, jobType: string, finish: (string) -> ())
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

function RaidService.begin(player: Player, count: number, finish: (string) -> (), gentle: boolean?)
	local now = workspace:GetServerTimeNow()
	lastRaid[player] = now
	raids[player] = {
		raiders = {},
		startsAt = now + Config.Warning,
		endsAt = now + Config.Warning + Config.Duration,
		meter = 0,
		gentle = gentle == true,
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
		push(player, outcome)
		if outcome then
			raid.finish(outcome)
		end
	end
end

-- Pick road spots on a ring around the player
local function deploy(raid: Raid, x: number, z: number)
	local start = rng:NextNumber() * math.pi * 2
	for i, r in raid.raiders do
		local best, bestMiss = nil :: any, math.huge
		for k = 0, 11 do
			local a = start + i * 2.4 + k * math.pi / 6
			local s = RoadNetwork.snap(x + math.cos(a) * Config.SpawnDistance, z + math.sin(a) * Config.SpawnDistance)
			local miss = math.abs(math.sqrt((s.x - x) ^ 2 + (s.z - z) ^ 2) - Config.SpawnDistance)
			if miss < bestMiss then
				best, bestMiss = s, miss
			end
		end
		r.x, r.z = best.x, best.z
		r.heading = math.atan2(-(x - r.x), -(z - r.z))
	end
end

function RaidService.step(dt: number)
	local now = workspace:GetServerTimeNow()
	for player, raid in raids do
		local vehicle = VehicleService.get(player)
		if not vehicle or now < raid.startsAt then
			continue
		end
		local p, v = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity
		if raid.raiders[1].speed == 0 and raid.raiders[1].x == 0 then
			deploy(raid, p.X, p.Z)
		end
		local closest, packed = math.huge, {}
		for _, r in raid.raiders do
			local gap = RaiderBrain.step(r, p.X, p.Z, v.X, v.Z, vehicle.stats.topSpeed, dt)
			closest = math.min(closest, gap)
			table.insert(packed, { r.x, r.z, r.heading })
		end
		Positions:FireAllClients(player.UserId, packed)

		local grab = Config.GrabTime * (if EconomyService.hasPass(player, "ArmouredCargo") then 2 else 1) * (if raid.gentle then Config.FirstGrabFactor else 1)
		local before = raid.meter
		raid.meter = math.clamp(raid.meter + (if closest <= Config.GrabRadius then dt / grab else -dt / Config.CoolTime), 0, 1)
		if raid.meter >= 1 then
			RaidService.stop(player, "stolen")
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
