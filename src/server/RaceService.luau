--!strict
--[[
	The speedway race, a town event for whoever joins (EventConfig.Town.Race). While the invitation is up, players in both
	towns say yes or no. When its minute is over, those who said yes are put on the grid in their own cars, racers of our
	own fill the rest (RaceDriver), and it is three laps from the green light. One player is enough; with none there is
	no race. The track is closed to everybody else until the last player is home.

	All of it is judged here from where the cars are: how far round everybody is, who is ahead and when they cross the
	line. A player's own computer only shows its finish at once (Drive/RaceRun). Afterwards they are taken back: to
	Manhaven if that is where they came from, otherwise to the road just outside the track.

	The cars go through each other (EventConfig.Town.Race.solid): a race is lost to a better driver, not to somebody who
	parks across the track. The way to hurt a rival is a nitro takedown (TakedownService).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local MapConfig = require(Shared.MapConfig)
local PaintConfig = require(Shared.PaintConfig)
local RaceTrack = require(Shared.RaceTrack)
local TakedownConfig = require(Shared.TakedownConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleStats = require(Shared.VehicleStats)
local Config = EventConfig.Town.Race

local Analytics = require(script.Parent.Analytics)
local BreakdownService = require(script.Parent.BreakdownService)
local DataService = require(script.Parent.DataService)
local DeliveryService = require(script.Parent.DeliveryService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local RaceDriver = require(script.Parent.RaceDriver)
local RaidService = require(script.Parent.RaidService)
local SpeedwayService = require(script.Parent.SpeedwayService)
local VehicleService = require(script.Parent.VehicleService)

type Entry = { -- a car on the grid: a player's, or one of ours
	id: number,
	name: string,
	top: number, -- speed of the car, to match racers with players
	body: RaceDriver.Other, -- how far along it is; for ours, the whole RaceDriver.Racer
	racer: RaceDriver.Racer?,
	car: string?, -- ours only: what it drives
	style: { [string]: string | number }?,
	player: Player?,
	from: Vector3?, -- where the player goes afterwards
	prizes: { number },
	ready: boolean, -- sitting on the grid
	away: boolean, -- being taken back, or gone
	lost: number, -- seconds off the track
	laps: number, -- that a player has done
	lapAt: number?, -- when the last one was over
	finishedAt: number?,
	place: number?, -- final, once the player has been told
	timeUp: boolean?, -- was still driving when the race was called off
	safeUntil: number?, -- nobody can blow them up again before then
	told: string, -- lap and place on the player's screen
}
type Race = {
	id: number,
	entries: { Entry },
	bodies: { RaceDriver.Other },
	startsAt: number?,
	firstHome: number?,
	gate: Instance?,
	chase: number, -- how hard ours are after a player who is far ahead, 0 to 1
}

local RaceService = {}
local LAPS, FINISH = Config.laps, Config.laps * RaceTrack.Length
local OUTSIDE = Vector3.new(8, 0, -1452) -- on the road to town, facing away from the track
local GATE = CFrame.new(0, 0, -1516) -- across the way in
local DARK = 0.45 -- seconds the screen takes to go black before anybody is moved
local TOO_FAST = 1.9 -- times top speed: nitro and upgrades stay well below this
local WIDEST = 80 -- studs from the middle of the track that a car can still be on it
local PACE = { 0.95, 0.8 } -- of the best and the slowest of ours
local NAMES = {
	{ "Dusty", "Nell", "Big Al", "Priya", "Tam", "Jonah", "Skye", "Mags", "Ivor", "Bess" },
	{ "Kofi", "Lena", "Otis", "Fern", "Duke", "Zara", "Murdo", "Hattie", "Rocket Ron", "Wee Jim" },
}
local WRAPS = { 1, 1, 1, 2, 2, 4, 8, 9 } -- places in StyleConfig: racing stripes, rally, chequers, flames, lightning
local LIMO = 2 -- windows: nobody is modelled inside

local answers: { [Player]: boolean } = {} -- to the invitation that is up now
local shown: { [Player]: number } = {} -- the first prize on it
local current: Race? = nil
local races = 0
local rng = Random.new()
local Positions: UnreliableRemoteEvent

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- For first, second and third, by the player's level and best car
function RaceService.prizes(player: Player): { number }
	local first = math.min(Config.cap, EconomyService.scale(player, Config.cash))
	local out = {}
	for i, share in Config.shares do
		out[i] = math.floor(first * share / 5 + 0.5) * 5
	end
	return out
end

local function going(): number
	local count = 0
	for _, yes in answers do
		count += if yes then 1 else 0
	end
	return count
end

-- Telling clients ---------------------------------------------------------------------------------
-- Who is on the track, for everybody: World/Racers draws the ones that are ours
local function field(race: Race?): any
	if not race then
		return false
	end
	local cars = {}
	for i, entry in race.entries do
		cars[i] = { id = entry.id, name = entry.name, car = entry.car, style = entry.style, userId = if entry.player then entry.player.UserId else nil }
	end
	return { id = race.id, cars = cars, startsAt = race.startsAt }
end

function RaceService.push(player: Player)
	Network.send(player, "RaceField", field(current))
end

local function pushField()
	for _, player in Players:GetPlayers() do
		RaceService.push(player)
	end
end

local function lapOf(entry: Entry): number
	return math.clamp(math.floor(entry.body.s / RaceTrack.Length) + 1, 1, LAPS)
end

-- What a racer sees: UI/Race
local function push(race: Race, entry: Entry, stage: string, place: number?)
	if entry.player then
		Network.send(entry.player, "Race", {
			stage = stage, -- "Grid", "Race", "Done" or "Back"
			me = entry.id,
			startsAt = race.startsAt,
			lap = lapOf(entry),
			place = place or #race.entries,
			prizes = entry.prizes,
		})
	end
end

-- The invitation ----------------------------------------------------------------------------------
function RaceService.answer(player: Player, yes: unknown): (boolean, string?)
	local race, event = current, EventService.current()
	if yes == false and race and Moments.racing(player) then
		return RaceService.leave(player), "Just a moment"
	elseif not event or event.kind ~= "Race" then
		return false, "The race has already started"
	elseif race then
		return false, "The track is still busy"
	elseif yes == true and not answers[player] and going() >= Config.most then
		return false, "The grid is full"
	end
	if yes == true then
		Analytics.race(player, "Said yes")
	end
	answers[player] = yes == true
	EventService.pushAll() -- everybody sees how many are in
	return true
end

-- Cars --------------------------------------------------------------------------------------------
local function spot(race: Race, entry: Entry): CFrame
	local s, side = entry.body.s, entry.body.side
	if race.startsAt and now() > race.startsAt then
		side = RaceTrack.line(s) * 0.6 -- back on the road after a crash
	end
	local x, z, heading = RaceTrack.at(s, side)
	return CFrame.new(x, 0, z) * CFrame.Angles(0, heading, 0)
end

-- Cars about as quick as one with this top speed, the closest first
local function garage(top: number): { string }
	local list = {}
	for _, stats in VehicleConfig.List do
		if not stats.pass then
			table.insert(list, stats)
		end
	end
	table.sort(list, function(a, b)
		return math.abs(a.topSpeed - top) < math.abs(b.topSpeed - top)
	end)
	local ids = {}
	for i = 1, 7 do
		ids[i] = list[i].id
	end
	return ids
end

local function shuffled<T>(list: { T }): { T }
	local out = table.clone(list)
	rng:Shuffle(out)
	return out
end

local function dressed(): { [string]: string | number }
	local style: { [string]: string | number } = { paint = PaintConfig[rng:NextInteger(1, #PaintConfig)].color:ToHex(), tint = LIMO }
	if rng:NextNumber() < 0.75 then
		style.wrap = WRAPS[rng:NextInteger(1, #WRAPS)]
	end
	if rng:NextNumber() < 0.5 then
		style.wheels = rng:NextInteger(2, 6)
	end
	return style
end

-- Ours at the front, the players behind them, so there is somebody to catch
local function lineUp(players: { Player }): { Entry }
	local people: { Entry } = {}
	for _, player in shuffled(players) do
		local data = DataService.get(player)
		if data then
			local stats = VehicleStats.effective(data.equipped, data.upgrades[data.equipped])
			table.insert(
				people,
				{
					id = 0,
					name = player.DisplayName,
					top = stats.topSpeed,
					body = { s = 0, side = 0, speed = 0 },
					player = player,
					prizes = RaceService.prizes(player),
					ready = false,
					away = false,
					lost = 0,
					laps = 0,
					told = "",
					stats = stats,
					long = VehicleGeometry[data.equipped].length,
				} :: any
			)
		end
	end
	table.sort(people, function(a, b)
		return a.top > b.top
	end)
	local count = math.max(0, Config.cars - #people)
	local names = shuffled(NAMES[rng:NextInteger(1, #NAMES)])
	local entries: { Entry } = {}
	local taken: { [string]: number } = {}
	for i = 1, count do
		if #people == 0 then
			break
		end
		-- spread over the players' cars, from the fastest to the slowest
		local share = if count > 1 then (i - 1) / (count - 1) else 0
		local rival = people[math.floor(share * (#people - 1) + 0.5) + 1] :: any
		local car, fewest = "", math.huge
		for _, id in shuffled(garage(VehicleConfig.ById[rival.stats.id].topSpeed)) do
			if (taken[id] or 0) < fewest then
				car, fewest = id, taken[id] or 0
			end
		end
		taken[car] = fewest + 1
		local pace = PACE[1] + (PACE[2] - PACE[1]) * (if #people > 1 then rng:NextNumber() else share)
		local s, side = RaceTrack.slot(i, VehicleGeometry[car].length)
		local racer = RaceDriver.new(rival.stats, pace, s, side, rng)
		table.insert(entries, {
			id = i,
			name = names[i],
			top = rival.top,
			body = racer,
			racer = racer,
			car = car,
			style = dressed(),
			prizes = {},
			ready = true,
			away = false,
			lost = 0,
			laps = 0,
			told = "",
		})
	end
	for _, entry in people do
		entry.id = #entries + 1
		entry.body.s, entry.body.side = RaceTrack.slot(entry.id, (entry :: any).long)
		table.insert(entries, entry)
	end
	return entries
end

-- There and back ----------------------------------------------------------------------------------
-- With the screen dark: the car goes, the player is taken there, and the car is brought round to them
local function move(player: Player, at: Vector3): boolean
	local deadline = os.clock() + 8
	while VehicleService.moving[player] and os.clock() < deadline do
		task.wait(0.1) -- on their way to the other map
	end
	VehicleService.moving[player] = true
	local ok, there = pcall(function()
		local done = VehicleService.relocate(player, at.X, at.Z)
		if player.Parent then
			VehicleService.callEquipped(player, true)
		end
		return done
	end)
	VehicleService.moving[player] = nil
	if not ok then -- the race has to go on, and to end, whatever happens to one car
		warn(`[Race] {player.Name} could not be moved: {there}`)
	end
	return ok and there
end

-- Their car is not on the track any more, so nobody has to steer round it
local function clear(entry: Entry)
	entry.body.side, entry.body.speed = 500, 0
end

local function sendBack(race: Race, entry: Entry)
	local player = entry.player
	if not player or entry.away then
		return
	end
	entry.away = true
	push(race, entry, "Back", entry.place)
	task.wait(DARK)
	clear(entry)
	VehicleService.spots[player] = nil
	move(player, entry.from or OUTSIDE)
	Moments.race(player, false)
	if entry.finishedAt and not entry.timeUp then
		Analytics.race(player, "Back in town")
	end
	DeliveryService.hold(player, false)
	Network.send(player, "Race", false)
end

local function bring(race: Race, entry: Entry)
	local player = entry.player :: Player
	local data, vehicle = DataService.get(player), VehicleService.get(player)
	local at = if vehicle then vehicle.chassis.Position else Vector3.zero
	-- somebody who was at work in Manhaven goes back to the street they came from
	entry.from = if data and data.map ~= MapConfig.Home.id
		then (if MapConfig.at(at.X).id == data.map then at else Vector3.new(MapConfig.ById[data.map].arrive.x, 0, MapConfig.ById[data.map].arrive.z))
		else OUTSIDE
	RaidService.stop(player)
	local stranded = BreakdownService.stop(player, "Called away to a race")
	SpeedwayService.cancel(player)
	DeliveryService.hold(player, true, stranded)
	Moments.race(player, true)
	push(race, entry, "Grid")
	task.wait(DARK)
	if not player.Parent then
		return -- left the game
	end
	VehicleService.spots[player] = function()
		return spot(race, entry)
	end
	local grid = spot(race, entry).Position
	move(player, grid)
	entry.ready = true
	Analytics.race(player, "On the grid")
end

-- Whoever is looking round the track when it closes is shown out
local function clearTrack()
	for _, player in Players:GetPlayers() do
		local vehicle = VehicleService.get(player)
		local p = if vehicle then vehicle.chassis.Position else nil
		if vehicle and p and not Moments.racing(player) and p.Z < GATE.Z and MapConfig.at(p.X) == MapConfig.Home then
			local _, side = RaceTrack.near(p.X, p.Z)
			if side < 45 then
				task.spawn(function()
					VehicleService.spots[player] = function()
						return VehicleService.road(player, OUTSIDE.X, OUTSIDE.Z)
					end
					VehicleService.reset(player)
					VehicleService.spots[player] = nil
				end)
				Network.send(player, "Notice", { icon = "flag", title = "Race on!", body = "The track opens again when it is over", tone = "warn" })
			end
		end
	end
end

local function openGate(race: Race)
	if race.gate then
		race.gate:Destroy()
		race.gate = nil
	end
	SpeedwayService.closed = false
end

local function closeGate(race: Race)
	SpeedwayService.closed = true
	local city = Workspace:FindFirstChild("City")
	local gate = ReplicatedStorage.Assets.Props:FindFirstChild("TrackGate")
	if city and gate then
		local copy = gate:Clone() :: Model
		for _, part in copy:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		copy.WorldPivot = CFrame.identity -- it stands on the ground, and does not hang by its middle
		copy:PivotTo(GATE)
		copy.Parent = city
		race.gate = copy
	end
end

-- The race ----------------------------------------------------------------------------------------
local function finish(race: Race, entry: Entry, at: number, timeUp: boolean?)
	entry.finishedAt, entry.timeUp = at, timeUp
	race.firstHome = math.min(race.firstHome or at, at)
	local player = entry.player
	if not player then
		return
	end
	-- a player who has been told their place keeps it
	local place = 1
	for _, other in race.entries do
		if other ~= entry and ((other.finishedAt and (other.finishedAt <= at or other.place)) or (timeUp and other.body.s > entry.body.s)) then
			place += 1
		end
	end
	entry.place = place
	local cash = entry.prizes[place] or 0
	local xp = if timeUp and cash == 0 then 0 else Config.xp[math.min(place, #Config.xp)]
	EconomyService.grant(player, cash, xp)
	local vehicle = VehicleService.get(player)
	Analytics.custom(
		player,
		"Race",
		if timeUp then 0 else place,
		`Car - {if vehicle then vehicle.stats.id else "None"}`,
		if timeUp then "How - Out of time" else "How - Finished"
	)
	if timeUp then
		Analytics.setback(player, "Ran out of time in a race")
	else
		Analytics.race(player, "Finished")
		if cash == 0 then
			Analytics.setback(player, "Won nothing in a race")
		end
	end
	Network.send(player, "RaceResult", {
		place = place,
		of = #race.entries,
		cash = cash,
		xp = xp,
		seconds = at - (race.startsAt or at),
		timeUp = timeUp == true,
	})
	push(race, entry, "Done", place)
	task.delay(if timeUp then 2.5 else Config.show, sendBack, race, entry)
end

-- How far round a player is. Only where their car can have driven counts, and only on the track.
local function follow(race: Race, entry: Entry, t: number, dt: number)
	local player, body = entry.player :: Player, entry.body
	local vehicle = VehicleService.get(player)
	if not vehicle or VehicleService.moving[player] then
		body.speed = 0
		return
	end
	local p, v = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity
	local s, side = RaceTrack.near(p.X, p.Z, body.s)
	if math.abs(side) > WIDEST or p.Y < -6 then
		entry.lost += dt
		if entry.lost > 2 then
			entry.lost = 0
			task.spawn(VehicleService.reset, player)
		end
		return
	end
	entry.lost, body.side = 0, side
	body.speed = Vector3.new(v.X, 0, v.Z).Magnitude
	body.s = math.min(s, body.s + vehicle.stats.topSpeed * TOO_FAST * dt + 2)
	local laps = math.floor(body.s / RaceTrack.Length)
	if laps > entry.laps and not entry.finishedAt then
		-- crossed between two looks, and what is seen here happened a moment ago there
		local late = (body.s - laps * RaceTrack.Length) / math.max(body.speed, 20) + math.min(player:GetNetworkPing(), 0.2)
		local at = t - math.min(late, 0.5)
		SpeedwayService.lapped(at - (entry.lapAt or race.startsAt or at))
		entry.laps, entry.lapAt = laps, at
		if laps < LAPS then
			Analytics.race(player, `Lap {laps} done`)
		else
			finish(race, entry, at)
		end
	end
end

-- The player one of ours is up against: still racing, in the car closest to its own
local function rivalOf(race: Race, entry: Entry): number?
	local best, nearest = nil :: number?, math.huge
	for _, other in race.entries do
		if other.player and not other.finishedAt and not other.away and math.abs(other.top - entry.top) < nearest then
			best, nearest = other.body.s, math.abs(other.top - entry.top)
		end
	end
	return best
end

-- How much harder ours should be trying, 0 to 1. Only for a player who has left all of them well behind, and only as long as
-- no other player is far behind that one: they would be the ones to be overtaken.
function RaceService.gap(race: Race): number
	local config = Config.catchUp
	local lead, last, best = -math.huge, math.huge, -math.huge
	for _, entry in race.entries do
		if entry.finishedAt or entry.away then
			continue
		elseif entry.player then
			lead, last = math.max(lead, entry.body.s), math.min(last, entry.body.s)
		else
			best = math.max(best, entry.body.s)
		end
	end
	if last == math.huge or best == -math.huge or lead - last > config.behind then
		return 0
	end
	return math.clamp((lead - best - config.from) / (config.full - config.from), 0, 1)
end

-- A nitro takedown (TakedownService), by one racer on another. `by` may be this far off on the server: `reach`.
-- Returns where it happened and who it was, if that was a player.
function RaceService.takeDown(player: Player, id: number, reach: number): (Vector3?, Player?)
	local race, t = current, now()
	local mine: Entry?, target: Entry? = nil, nil
	for _, entry in if race then race.entries else {} do
		if entry.player == player then
			mine = entry
		elseif entry.id == id then
			target = entry
		end
	end
	if not race or not race.startsAt or t < race.startsAt or not mine or not target then
		return nil
	elseif mine.away or mine.finishedAt or target.away or target.finishedAt or t < (target.safeUntil or 0) then
		return nil
	elseif math.abs(RaceTrack.gap(mine.body.s, target.body.s)) > reach then
		return nil
	end
	local config = TakedownConfig.Racer
	target.safeUntil = t + config.Down + config.Shield
	if target.racer then
		RaceDriver.takeDown(target.racer, config.Down)
	end
	local x, z = RaceTrack.at(target.body.s, target.body.side)
	return Vector3.new(x, 0, z), target.player
end

local function ranking(race: Race): { Entry }
	local order = table.clone(race.entries)
	table.sort(order, function(a, b)
		if a.finishedAt and b.finishedAt then
			return a.finishedAt < b.finishedAt
		elseif a.finishedAt or b.finishedAt then
			return a.finishedAt ~= nil
		end
		return a.body.s > b.body.s
	end)
	return order
end

local function broadcast(race: Race, t: number)
	local list: { number } = {}
	for _, entry in race.entries do
		local r = entry.racer
		if r then
			for _, value in { entry.id, r.s, r.side, r.speed, r.slide } do
				table.insert(list, value)
			end
		end
	end
	Positions:FireAllClients(race.id, t, list)
end

function RaceService.step(dt: number)
	local race = current
	if not race then
		return
	end
	local t, startsAt = now(), race.startsAt
	if not startsAt or t < startsAt then
		broadcast(race, t)
		return
	end
	dt = math.min(dt, t - startsAt)
	local step = Config.catchUp.ease * dt
	race.chase += math.clamp(RaceService.gap(race) - race.chase, -step, step)
	local extra = race.chase * Config.catchUp.most
	for _, entry in race.entries do
		local racer = entry.racer
		if racer then
			RaceDriver.step(racer, race.bodies, rivalOf(race, entry), entry.finishedAt ~= nil, dt, extra)
			if racer.s >= FINISH and not entry.finishedAt then
				finish(race, entry, t - (racer.s - FINISH) / math.max(racer.speed, 20))
			end
		elseif not entry.away then
			follow(race, entry, t, dt)
		end
	end
	for place, entry in ranking(race) do
		if entry.player and not entry.away and not entry.finishedAt then
			local told = `{lapOf(entry)}:{place}`
			if told ~= entry.told then
				entry.told = told
				push(race, entry, "Race", place)
			end
		end
	end
	broadcast(race, t)
	-- nobody waits for ever for the last one round
	if t > startsAt + Config.longest or (race.firstHome and t > race.firstHome + Config.after) then
		for _, entry in ranking(race) do
			if entry.player and not entry.finishedAt and not entry.away then
				finish(race, entry, t, true)
			end
		end
	end
end

local function run(players: { Player })
	races += 1
	local entries = lineUp(players)
	local race: Race = { id = races, entries = entries, bodies = {}, startsAt = nil, firstHome = nil, gate = nil, chase = 0 }
	for i, entry in entries do
		race.bodies[i] = entry.body
	end
	if #entries == 0 then
		return
	end
	current = race
	for _, entry in entries do
		if entry.player then
			task.spawn(bring, race, entry)
		end
	end
	closeGate(race)
	clearTrack()
	pushField()
	local function waiting(check: (Entry) -> boolean): boolean
		for _, entry in entries do
			if entry.player and check(entry) then
				return true
			end
		end
		return false
	end
	local deadline = os.clock() + 12
	repeat
		task.wait(0.1)
	until os.clock() > deadline or not waiting(function(entry)
		return not entry.ready and not entry.away
	end)
	race.startsAt = now() + Config.countdown
	pushField()
	for _, entry in entries do
		if not entry.away then
			push(race, entry, "Grid")
		end
	end
	task.delay(Config.countdown, function()
		for _, entry in entries do
			if entry.player and not entry.away then
				Analytics.race(entry.player, "Green light")
			end
		end
	end)
	-- until the last player has been taken back
	while waiting(function(entry)
		return Moments.racing(entry.player :: Player) and (entry.player :: Player).Parent ~= nil
	end) do
		task.wait(0.25)
	end
	openGate(race)
	current = nil
	pushField()
end

-- Gives up: back to work, without a prize
function RaceService.leave(player: Player): boolean
	local race = current
	for _, entry in if race then race.entries else {} do
		if race and entry.player == player and entry.ready and not entry.away and not entry.finishedAt then
			Analytics.custom(player, "Race", 0, nil, "How - Gave up")
			Analytics.setback(player, "Gave up a race")
			task.spawn(sendBack, race, entry)
			return true
		end
	end
	return false
end

-- Straight to the grid (DevTools and the tests)
function RaceService.now(players: { Player })
	EventService.finish()
	EventService.begin("Race")
	for _, player in players do
		RaceService.answer(player, true)
	end
	EventService.finish()
end

function RaceService.current(): Race?
	return current
end

function RaceService.removePlayer(player: Player)
	answers[player], shown[player] = nil, nil
	VehicleService.spots[player] = nil
	for _, entry in if current then current.entries else {} do
		if entry.player == player then
			entry.away, entry.ready = true, true
			clear(entry)
		end
	end
end

-- How a race was going when the player left the game
local function standing(player: Player): string?
	local race = current
	for place, entry in if race then ranking(race) else {} do
		if race and entry.player == player then
			if entry.finishedAt then
				return "Over"
			elseif not race.startsAt or now() < race.startsAt then
				return "On the grid"
			end
			return `Lap {lapOf(entry)}, {if place <= 3 then "in the top 3" else "further back"}`
		end
	end
	return nil
end

function RaceService.start()
	Analytics.describe("In a race", standing)
	Positions = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Racers") :: UnreliableRemoteEvent
	Network.handle("JoinRace", 0.3, RaceService.answer)
	EventService.host("Race", {
		begin = function()
			answers = {}
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data and data.deliveries > 0 and not current then -- as UI/RaceInvite does
					Analytics.race(player, "Invited")
				end
			end
		end,
		view = function(player)
			local prizes = RaceService.prizes(player)
			shown[player] = prizes[1]
			return { prizes = prizes, joined = answers[player], going = going(), laps = LAPS, cars = Config.cars }
		end,
		finish = function()
			local players = {}
			for player, yes in answers do
				if yes and player.Parent and DataService.get(player) then
					table.insert(players, player)
				end
			end
			answers, shown = {}, {}
			if #players > 0 and not current then
				task.spawn(run, players)
			end
		end,
	})
	-- the prize on the invitation goes up with the player
	EconomyService.onProfile(function(player)
		local event = EventService.current()
		if event and event.kind == "Race" and shown[player] ~= RaceService.prizes(player)[1] then
			EventService.push(player)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			local passed = math.min(acc, 0.25)
			acc = 0
			RaceService.step(passed)
		end
	end)
end

return RaceService
