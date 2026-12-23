--!strict
-- Town-wide events, one after another. Each gives every player a goal and a prize for reaching it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local EventConfig = require(Shared.EventConfig)
local RoadNetwork = require(Shared.RoadNetwork)

local EconomyService = require(script.Parent.EconomyService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local VehicleService = require(script.Parent.VehicleService)

type Spot = { id: number, x: number, z: number, cash: number }
type TownEvent = {
	kind: string, title: string, icon: string, body: string, unit: string, endsAt: number, goal: number,
	surge: string?,
	crates: { Spot }?, -- first come, first served
	points: { Spot }?, -- everyone collects their own
	together: number?, -- progress shared by the whole server
}
type Entry = { count: number, shown: number, won: boolean, points: { Spot }? }

local EventService = {}
local TOUCH = 16 -- studs
local current: TownEvent? = nil
local entries: { [Player]: Entry } = {}
local upcoming: { kind: string, at: number }? = nil
local lastSpot: { [Player]: { x: number, z: number, at: number } } = {}
local bag: { string } = {}
local rng = Random.new()

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function definition(kind: string): any
	return (EventConfig.Town :: any)[kind]
end

local function entryFor(player: Player, event: TownEvent): Entry
	if not entries[player] then
		entries[player] = { count = 0, shown = 0, won = false, points = event.points and table.clone(event.points) }
	end
	return entries[player]
end

function EventService.push(player: Player)
	local event = current
	if event then
		local entry = entryFor(player, event)
		local view: any = table.clone(event)
		view.mine, view.won, view.points = math.floor(entry.count), entry.won, entry.points
		Network.send(player, "TownEvent", view)
	else
		Network.send(player, "TownEvent", false)
	end
	if upcoming then
		local def = definition(upcoming.kind)
		Network.send(player, "NextEvent", { title = def.title, icon = def.icon, at = upcoming.at })
	else
		Network.send(player, "NextEvent", false)
	end
end

local function broadcast()
	for _, player in Players:GetPlayers() do
		EventService.push(player)
	end
end

-- Pay multipliers that apply to a job collected from `pickupKind`
function EventService.multipliers(pickupKind: string): { { label: string, factor: number } }
	local event = current
	local factor = event and definition(event.kind).payMultiplier
	if event and factor and (not event.surge or event.surge == pickupKind) then
		return { { label = event.title, factor = factor } }
	end
	return {}
end

local function scaled(player: Player, cash: number): number
	return math.floor(cash * (1 + EventConfig.LevelBonus * (math.min(EconomyService.level(player), EventConfig.MaxPrizeLevel) - 1)))
end

local function win(player: Player, event: TownEvent, entry: Entry)
	if entry.won then
		return
	end
	entry.won = true
	local cash = scaled(player, definition(event.kind).prize)
	EconomyService.grant(player, cash, 60, "Event")
	Network.send(player, "EventWon", { title = event.title, icon = event.icon, cash = cash })
	QuestService.progress(player, "events", 1) -- also counts towards the badge
	Moments.fire("EventWon", player, { kind = event.kind })
end

-- `player` did something the running event asks for
local function advance(player: Player, event: TownEvent, amount: number)
	local entry = entryFor(player, event)
	if entry.count == 0 then
		Moments.fire("EventJoined", player, { kind = event.kind })
	end
	entry.count += amount
	if event.together then
		event.together += amount
		if event.together >= event.goal then
			for helper, theirs in table.clone(entries) do
				if theirs.count > 0 and helper.Parent then
					win(helper, event, theirs)
				end
			end
		end
	elseif entry.count >= event.goal then
		win(player, event, entry)
	end
end

local function scatter(count: number, cash: { number }): { Spot }
	local spots: { Spot } = {}
	for id = 1, count do
		local best, bestGap = nil, -1
		for _ = 1, 6 do -- the candidate furthest from the others, so they spread over the town
			local p = RoadNetwork.laneSpot(rng:NextInteger(-700, 700), rng:NextInteger(-700, 700), 0)
			local gap = math.huge
			for _, other in spots do
				gap = math.min(gap, (Vector2.new(p.x, p.z) - Vector2.new(other.x, other.z)).Magnitude)
			end
			if gap > bestGap then
				best, bestGap = p, gap
			end
		end
		local spot = best :: any
		table.insert(spots, { id = id, x = spot.x, z = spot.z, cash = rng:NextInteger(cash[1], cash[2]) })
	end
	return spots
end

function EventService.begin(kind: string)
	local def = definition(kind)
	local people = #Players:GetPlayers()
	local event: TownEvent = {
		kind = kind, title = def.title, icon = def.icon, body = def.body, unit = def.unit, goal = def.goal, endsAt = now() + def.duration,
	}
	if kind == "Surge" then
		event.surge = ({ "Restaurant", "Shop", "Warehouse" })[rng:NextInteger(1, 3)]
		event.body = def.body:format(event.surge)
	elseif def.crates then
		event.crates = scatter(def.crates + def.perPlayer * people, def.cash)
	elseif def.points then
		event.points = scatter(def.points, def.cash)
	elseif def.together then
		event.together = 0
		event.goal = math.max(def.atLeast, def.perPlayer * people)
	end
	entries, lastSpot, upcoming = {}, {}, nil
	current = event
	broadcast()
	for _, player in Players:GetPlayers() do
		Moments.fire("EventBegan", player, { kind = kind })
	end
end

-- Every event comes round once before any repeats
local function nextKind(): string
	if #bag == 0 then
		for kind in EventConfig.Town :: any do
			table.insert(bag, kind)
		end
		table.sort(bag)
		rng:Shuffle(bag)
	end
	return table.remove(bag) :: string
end

local function plan(delay: number)
	upcoming = { kind = nextKind(), at = now() + delay }
end

function EventService.finish()
	current = nil
	plan(rng:NextInteger(EventConfig.Gap[1], EventConfig.Gap[2]))
	broadcast()
end

-- Crates and flags must be driven to: refuses anyone who covers ground faster than their best car could
local function reached(player: Player, spot: Spot): boolean
	local last = lastSpot[player]
	if last then
		local _, top = EconomyService.garageStats(player)
		local studs = (Vector2.new(last.x, last.z) - Vector2.new(spot.x, spot.z)).Magnitude - TOUCH * 2
		if now() - last.at < studs / (top * DeliveryConfig.MaxSpeedTolerance) then
			return false
		end
	end
	lastSpot[player] = { x = spot.x, z = spot.z, at = now() }
	return true
end

-- Takes the first spot within reach out of `spots`
local function collect(player: Player, position: Vector3, spots: { Spot }): Spot?
	for i, spot in spots do
		if (Vector2.new(position.X, position.Z) - Vector2.new(spot.x, spot.z)).Magnitude < TOUCH and reached(player, spot) then
			return table.remove(spots, i)
		end
	end
	return nil
end

local function finished(event: TownEvent): boolean
	if now() >= event.endsAt or (event.crates and #event.crates == 0) or (event.together and event.together >= event.goal) then
		return true
	end
	if event.points or event.kind == "DriftFever" then
		for _, player in Players:GetPlayers() do
			if not entryFor(player, event).won then
				return false
			end
		end
		return true
	end
	return false
end

function EventService.step(dt: number?)
	local event = current
	if not event then
		return
	end
	if finished(event) then
		EventService.finish()
		return
	end
	for _, player in Players:GetPlayers() do
		local vehicle = VehicleService.get(player)
		if vehicle and vehicle.seat.Occupant then
			local entry = entryFor(player, event)
			local position = vehicle.chassis.Position
			local crate = event.crates and collect(player, position, event.crates)
			local flag = entry.points and collect(player, position, entry.points)
			if crate then
				local cash = scaled(player, crate.cash)
				EconomyService.grant(player, cash, 15, "Crate")
				QuestService.progress(player, "crates", 1)
				Network.send(player, "Notice", { title = "Crate collected!", body = `+£{cash}`, tone = "good", sound = "Pickup" })
				advance(player, event, 1)
				broadcast()
			elseif flag then
				local cash = scaled(player, flag.cash)
				EconomyService.grant(player, cash, 5, "Event")
				advance(player, event, 1)
				Network.send(player, "Flag", { count = entry.count, goal = event.goal, cash = cash })
				EventService.push(player)
			elseif event.kind == "DriftFever" and not entry.won and VehicleService.sliding(vehicle) then
				advance(player, event, dt or 0)
				if math.floor(entry.count) ~= entry.shown then
					entry.shown = math.floor(entry.count)
					EventService.push(player)
				end
			end
		end
	end
end

function EventService.start()
	Moments.on("Delivered", function(player, info)
		local event = current
		if not event then
			return
		elseif event.together then
			advance(player, event, 1)
			broadcast()
		elseif #EventService.multipliers(RoadNetwork.LocationById[info.job.pickup].kind) > 0 then
			advance(player, event, 1)
			EventService.push(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		entries[player], lastSpot[player] = nil, nil
	end)
	plan(EventConfig.FirstEventAfter)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			local passed = acc
			acc = 0
			if current then
				EventService.step(passed)
			elseif upcoming and now() >= upcoming.at then
				EventService.begin(upcoming.kind)
			end
		end
	end)
end

return EventService
