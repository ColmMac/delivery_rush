--!strict
--[[
	Raider chases. Raiders are simulated as plain numbers on the server and drawn by clients, so they
	cost the server no physics; the car being chased finds them solid (World/Raiders). There are two ways to lose the
	parcel: the car has a health bar and they shoot at it, and a raider right beside it for 5 seconds in one go grabs the
	parcel. Stay clear of them for the duration (or deliver) for a bonus.
	Each car has its own job (RaiderBrain), and half a minute in another one turns up. They all start on a road out of
	sight and drive up from there. After a few shots each has to reload and drops back: the time to get away. Stopping is
	the worst thing to do: they box the car in and more of them come.
	A nitro takedown (TakedownService) puts one out of the chase for good, and with the last one the chase is won.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityData = require(Shared.CityData)
local EventConfig = require(Shared.EventConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local Config = EventConfig.Raid

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local RaiderBrain = require(script.Parent.RaiderBrain)
local VehicleService = require(script.Parent.VehicleService)

type Finish = (string, boolean?) -> () -- "escaped" or "stolen", and whether they grabbed it
type Raid = {
	raiders: { RaiderBrain.Raider },
	joined: number, -- how many there have been, which numbers them for the clients
	downed: number, -- how many of those were blown up
	startsAt: number,
	endsAt: number,
	health: number, -- 1 is a car without a scratch, 0 the end
	told: number, -- the health the player last heard of
	grab: number, -- how far they are with grabbing the parcel, 1 is all the way
	toldGrab: number,
	hitAt: number, -- when the last shot hit
	gentle: boolean,
	slow: number, -- seconds the player has been sitting still
	reinforceAt: number?, -- when one more turns up
	pace: number, -- how fast they can go, against the usual
	room: ((number, number) -> boolean)?, -- does the car need room to swing where it is?
	finish: Finish,
	counted: boolean?, -- a real one, not a test or the trailer
}

local RaidService = {}
local raids: { [Player]: Raid } = {}
local lastRaid: { [Player]: number } = {}
local rng = Random.new()
local Positions = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Raiders") :: UnreliableRemoteEvent
local EYE = 3.5 -- studs above the ground that is looked along, over kerbs and under branches
local RINGS = 3 -- distances at which a place to start is looked for, twelve directions each
local lakes: { { x: number, z: number, w: number, d: number } } = {}

function RaidService.isActive(player: Player): boolean
	return raids[player] ~= nil
end

local function push(player: Player, outcome: string?)
	local raid = raids[player]
	if raid then
		raid.told, raid.toldGrab = raid.health, raid.grab
	end
	Network.send(
		player,
		"Raid",
		if raid then { startsAt = raid.startsAt, endsAt = raid.endsAt, health = raid.health, grab = raid.grab } else { over = outcome or "cleared" }
	)
end

-- A player's first chase is guaranteed, with one weak raider, and comes back until they escape one
function RaidService.firstDue(player: Player): boolean
	local data = DataService.get(player)
	return data ~= nil
		and data.raidsEscaped == 0
		and data.deliveries >= Config.FirstAfter
		and Workspace:GetServerTimeNow() - (lastRaid[player] or 0) >= Config.Cooldown
end

-- Whether the next chase would still be the gentle one
function RaidService.isFirst(player: Player): boolean
	local data = DataService.get(player)
	return data ~= nil and data.raidsEscaped == 0
end

-- Sends the raiders after a parcel. True if it is a player's gentle first chase.
function RaidService.send(player: Player, finish: Finish): boolean
	local gentle = RaidService.isFirst(player)
	RaidService.begin(player, if gentle then 1 else 2, finish, gentle)
	raids[player].counted = true
	Analytics.raid(player, gentle, Config.Warning)
	return gentle
end

local ROLES: { RaiderBrain.Role } = { "chase", "block", "side" }
local function add(raid: Raid)
	raid.joined += 1
	local i = raid.joined
	table.insert(raid.raiders, RaiderBrain.new(0, 0, 0, if i % 2 == 0 then 1 else -1, ROLES[(i - 1) % #ROLES + 1], i))
end

function RaidService.begin(player: Player, count: number, finish: Finish, gentle: boolean?)
	local now = Workspace:GetServerTimeNow()
	local starts = now + Config.Warning
	lastRaid[player] = now
	Moments.begin(player, "Raid")
	raids[player] = {
		raiders = {},
		joined = 0,
		downed = 0,
		startsAt = starts,
		endsAt = starts + (if gentle then Config.FirstDuration else Config.Duration),
		health = 1,
		told = 1,
		grab = 0,
		toldGrab = 0,
		hitAt = 0,
		gentle = gentle == true,
		slow = 0,
		reinforceAt = if gentle then nil else starts + Config.ReinforceAfter,
		pace = 1,
		finish = finish,
	}
	for _ = 1, count do
		add(raids[player])
	end
	push(player)
end

-- For the trailer (FilmService): they set off at once from where they are put, stay close without touching, and nobody shoots
function RaidService.film(player: Player, starts: { Vector3 }, room: (number, number) -> boolean, finish: Finish)
	RaidService.begin(player, #starts, finish)
	local raid = raids[player]
	raid.startsAt, raid.reinforceAt, raid.pace, raid.room = Workspace:GetServerTimeNow(), nil, 1.3, room
	for i, r in raid.raiders do
		local at = starts[i]
		local s = RoadNetwork.snap(at.X, at.Z)
		r.x, r.z = s.x + (if i % 2 == 0 then 6 else -6), s.z
		r.role = if i % 2 == 0 then "side" else "chase"
		r.side = if r.role == "side" then -1 else 1 -- the kerb side: every corner of the route goes the other way
		r.wait, r.hold = math.huge, math.huge
		r.shy = if r.role == "side" then 5 else 15 -- one step at speed brings it 10 studs closer before our car has moved on
	end
	push(player)
end

-- Blown up by a nitro takedown, by the player it was after or by somebody who came to help. `reach`: studs that `by` may
-- be from it. Returns where it was.
function RaidService.takeDown(owner: Player, id: number, by: Vector3, reach: number): Vector3?
	local raid = raids[owner]
	for i, r in if raid then raid.raiders else {} do
		if raid and r.id == id and (r.x ~= 0 or r.z ~= 0) and (Vector2.new(r.x, r.z) - Vector2.new(by.X, by.Z)).Magnitude < reach then
			table.remove(raid.raiders, i)
			raid.downed += 1
			if #raid.raiders == 0 then
				RaidService.stop(owner, "escaped")
			end
			return Vector3.new(r.x, by.Y, r.z)
		end
	end
	return nil
end

function RaidService.stop(player: Player, outcome: string?)
	local raid = raids[player]
	if raid then
		raids[player] = nil
		Moments.finish(player, "Raid")
		Positions:FireAllClients(player.UserId, {})
		push(player, outcome)
		if raid.counted then
			local how = if outcome == "escaped"
				then (if #raid.raiders == 0 then "Blew them all up" else "Escaped")
				elseif outcome ~= "stolen" then "Called off"
				elseif raid.grab >= 1 then "Grabbed"
				else "Shot to pieces"
			Analytics.raidOver(player, how, raid.gentle, Workspace:GetServerTimeNow() - raid.startsAt)
		end
		if outcome then
			raid.finish(outcome, raid.grab >= 1)
		end
	end
end

-- What counts as in the way: the town and the land, not the cars
local solid: RaycastParams? = nil
local function look(from: Vector3, way: Vector3): RaycastResult?
	local params = solid
	if not params then
		local new = RaycastParams.new()
		new.FilterType = Enum.RaycastFilterType.Include
		new.FilterDescendantsInstances = { Workspace:FindFirstChild("City") or Workspace, Workspace.Terrain }
		new.IgnoreWater, new.RespectCanCollide = true, true
		solid, params = new, new
	end
	return Workspace:Raycast(from, way, params)
end

local function wet(x: number, z: number): boolean
	local river = CityData.River
	for i = 1, #river.points - 1 do
		local a, b = river.points[i], river.points[i + 1]
		if z >= a.z and z < b.z then
			return math.abs(x - (a.x + (b.x - a.x) * (z - a.z) / (b.z - a.z))) < river.half + 6
		end
	end
	return false
end
for _, areas in { CityData.Areas, CityData.Metro.Areas } do
	for _, area in areas do
		if area.kind == "lake" then
			table.insert(lakes, area)
		end
	end
end

-- For RaiderBrain, off the road: is there a way through from here?
local function open(x: number, z: number, dx: number, dz: number): boolean
	local tx, tz = x + dx, z + dz
	if wet(tx, tz) then
		return false
	end
	for _, lake in lakes do
		if ((tx - lake.x) / (lake.w / 2 + 6)) ^ 2 + ((tz - lake.z) / (lake.d / 2 + 6)) ^ 2 < 1 then
			return false
		end
	end
	local hit = look(Vector3.new(x, EYE, z), Vector3.new(dx, 0, dz))
	return hit == nil or hit.Normal.Y > 0.6 -- a slope is no wall
end

-- Out of the player's sight: behind them or well to the side, or with something in between
local function unseen(from: Vector3, facing: Vector3, x: number, z: number): (boolean, number)
	local way = Vector3.new(x - from.X, 0, z - from.Z)
	local ahead = way.Unit:Dot(facing)
	if ahead < math.cos(math.rad(Config.SpawnView)) then
		return true, ahead
	end
	local eye = Vector3.new(from.X, from.Y + EYE, from.Z)
	return look(eye, Vector3.new(x, EYE, z) - eye) ~= nil, ahead
end

-- A road nearby where the player does not see it appear: never on the road in front of them. It drives up from there.
function RaidService.deploy(r: RaiderBrain.Raider, at: Vector3, facing: Vector3, v: Vector3)
	facing = Vector3.new(facing.X, 0, facing.Z).Unit
	local soon = at + Vector3.new(v.X, 0, v.Z) * 0.8 -- not where the player is about to be either
	local least, most = Config.SpawnDistance[1], Config.SpawnDistance[2]
	local best, highest = nil :: RoadNetwork.Point?, -math.huge
	local turn = rng:NextNumber() * math.pi * 2
	for k = 0, RINGS * 12 - 1 do
		local a, away = turn + k * math.pi / 6, least + (most - least) * (k // 12 + 0.5) / RINGS
		local s = RoadNetwork.snap(at.X + math.cos(a) * away, at.Z + math.sin(a) * away)
		local gap = (Vector2.new(s.x, s.z) - Vector2.new(at.X, at.Z)).Magnitude
		local next = (Vector2.new(s.x, s.z) - Vector2.new(soon.X, soon.Z)).Magnitude
		if gap < least * 0.75 then
			continue
		end
		local hidden, ahead = unseen(at, facing, s.x, s.z)
		-- The one that blocks the way would rather come out of a side road in front, the others from behind
		local score = rng:NextNumber() * 0.4 + (if r.role == "block" then ahead * 0.5 else -ahead * 0.5)
		if not hidden then
			score -= 10 + ahead -- only if there is nothing else, and then as far from straight ahead as it gets
		end
		score -= math.max(0, least - next) * 0.02 + math.max(0, gap - most) * 0.01
		if score > highest then
			best, highest = { x = s.x, z = s.z }, score
		end
	end
	local spot = best or RoadNetwork.snap(at.X - facing.X * least, at.Z - facing.Z * least) :: any
	r.x, r.z = spot.x, spot.z
	r.heading = math.atan2(-(at.X - r.x), -(at.Z - r.z))
end

local function turn(player: Player, raid: Raid, now: number, dt: number)
	local vehicle = VehicleService.get(player)
	if not vehicle or now < raid.startsAt then
		return
	end
	local p, v = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity
	local slow = v.Magnitude < Config.SlowSpeed and not Moments.held(player)
	raid.slow = if slow then raid.slow + dt else math.max(0, raid.slow - dt * 0.5) -- being shoved about is not driving
	if raid.slow > Config.BackupAfter and #raid.raiders < (if raid.gentle then 2 else Config.Most) then
		raid.slow = 0
		add(raid)
	end
	if raid.reinforceAt and now >= raid.reinforceAt then
		raid.reinforceAt = nil
		if #raid.raiders < Config.Most then
			add(raid)
			Network.send(player, "Notice", { icon = "raider", title = "Here comes another one!", body = "Charge your nitro and ram it", tone = "warn" })
		end
	end
	local packed = {}
	local facing = vehicle.chassis.CFrame.LookVector
	local body = RaiderBrain.body(vehicle.chassis.Size, math.atan2(-facing.X, -facing.Z))
	local beside = false
	local held = Moments.held(player) -- by a saucer: they wait below
	local armoured = EconomyService.hasPass(player, "ArmouredCargo")
	local damage = (if raid.gentle then Config.FirstDamage else Config.Damage) * (if armoured then Config.ArmouredDamage else 1)
	for _, r in raid.raiders do
		if r.speed == 0 and r.x == 0 then
			RaidService.deploy(r, p, facing, v)
		end
		if raid.room then
			r.back = if raid.room(p.X, p.Z) then (if r.role == "side" then 26 else 6) else 0
		end
		local gap = RaiderBrain.step(r, p.X, p.Z, v.X, v.Z, vehicle.stats.topSpeed * raid.pace, body, dt, open)
		if not held and RaiderBrain.shoot(r, p.X, p.Z, gap, slow, now - raid.hitAt < Config.HitPause, dt, rng) and r.hit then
			raid.hitAt = now
			raid.health = math.max(0, raid.health - damage)
		end
		beside = beside or RaiderBrain.beside(r, p.X, p.Z, body, Config.GrabReach)
		table.insert(packed, { r.x, r.z, r.heading, r.id, r.shots, if r.hit then 1 else 0 })
	end
	RaiderBrain.spread(raid.raiders)
	RaiderBrain.regroup(raid.raiders, rng)
	raid.grab = RaiderBrain.grab(raid.grab, beside and not held, raid.gentle, dt, armoured)
	Positions:FireAllClients(player.UserId, packed, p.X, p.Z)
	if raid.health < 0.001 or raid.grab >= 1 then
		RaidService.stop(player, "stolen")
	elseif now >= raid.endsAt then
		RaidService.stop(player, "escaped")
	elseif raid.health < raid.told or math.abs(raid.grab - raid.toldGrab) > 0.03 or (raid.grab == 0) ~= (raid.toldGrab == 0) then
		push(player)
	end
end

-- Each chase takes a turn of its own, so an error in one is reported and never holds up the rest
function RaidService.step(dt: number)
	local now = Workspace:GetServerTimeNow()
	for player, raid in raids do
		task.spawn(turn, player, raid, now, dt)
	end
end

-- used by tests/integration to trace a chase
function RaidService.debug(player: Player): string
	local raid, vehicle = raids[player], VehicleService.get(player)
	if not raid or not vehicle then
		return ""
	end
	local r, p = raid.raiders[1], vehicle.chassis.Position
	return string.format(
		"raider(%.0f,%.0f) v%.0f gap%.0f health%.2f grab%.2f",
		r.x,
		r.z,
		r.speed,
		math.sqrt((r.x - p.X) ^ 2 + (r.z - p.Z) ^ 2),
		raid.health,
		raid.grab
	)
end

function RaidService.removePlayer(player: Player)
	if raids[player] then
		raids[player] = nil
		Positions:FireAllClients(player.UserId, {})
	end
	lastRaid[player] = nil
end

-- How a chase was going when the player left the game
local function standing(player: Player): string?
	local raid = raids[player]
	if not raid then
		return nil
	elseif Workspace:GetServerTimeNow() < raid.startsAt then
		return "Not begun yet"
	elseif raid.grab > 0 then
		return "Being grabbed"
	end
	return if raid.health > 0.7 then "Hardly hit" elseif raid.health > 0.35 then "Hit a few times" else "Nearly lost"
end

function RaidService.start()
	Analytics.describe("Chased by raiders", standing)
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			local passed = math.min(acc, 0.25)
			acc = 0
			RaidService.step(passed)
		end
	end)
end

return RaidService
