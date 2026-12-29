--!strict
-- Town-wide events at a steady pace: rush hour, surge pricing, rain, supply crates, big orders, races and, rarely, saucers.
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local Format = require(Shared.Format)
local MapConfig = require(Shared.MapConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local SaucerPath = require(Shared.SaucerPath)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local VehicleService = require(script.Parent.VehicleService)

type Crate = { id: number, map: string, x: number, z: number, cash: number }
export type TownEvent = {
	kind: string,
	title: string,
	icon: string,
	body: string,
	endsAt: number,
	surge: string?,
	crates: { Crate }?,
	saucers: { SaucerPath.Saucer }?,
	beamsAt: number?,
	goal: number?,
	done: number?,
}

local EventService = {}
EventService.held = false -- no new ones for now (FilmService)
local current: TownEvent? = nil
local rng = Random.new()
local helpers: { [Player]: number } = {} -- what everybody has delivered towards the big order

local dropped: { [string]: boolean } = {} -- maps that have had their crates or saucers in this event

-- A kind of event that another service runs: told when it begins and ends, and asked what to add for each player
export type Host = { begin: (TownEvent) -> (), finish: (TownEvent) -> (), view: (Player) -> { [string]: any } }
local hosts: { [string]: Host } = {}
function EventService.host(kind: string, host: Host)
	hosts[kind] = host
end

local function mapOf(player: Player): string
	local data = DataService.get(player)
	return if data then data.map else MapConfig.Home.id
end

-- Everyone is only told about the crates and the saucers on their own map
function EventService.push(player: Player)
	local event: any = current
	for _, what in { "crates", "saucers" } do
		if event and event[what] then
			local here, map = {}, mapOf(player)
			for _, thing in event[what] do
				if thing.map == map then
					table.insert(here, thing)
				end
			end
			event = table.clone(event)
			event[what] = here
		end
	end
	if event and event.goal then
		event = table.clone(event)
		event.mine, event.prize = helpers[player] or 0, EconomyService.scale(player, EventConfig.Town.BigOrder.cash)
	end
	if event and hosts[event.kind] then
		event = table.clone(event)
		for key, value in hosts[event.kind].view(player) do
			event[key] = value
		end
	end
	Network.send(player, "TownEvent", event or false)
end

-- Spots on the roads of a map, at least `apart` of its reach from each other. `fits` turns down
-- the ones that will not do. If nowhere has enough room, the best of what was tried.
local function spread(
	base: { x: number, z: number, reach: number },
	count: number,
	apart: number,
	fits: ((RoadNetwork.Point) -> boolean)?
): { RoadNetwork.Point }
	local spots: { RoadNetwork.Point } = {}
	for _ = 1, count do
		local best, room = nil :: RoadNetwork.Point?, -1
		for _ = 1, 40 do
			local x, z = base.x + rng:NextInteger(-base.reach, base.reach), base.z + rng:NextInteger(-base.reach, base.reach)
			local try = RoadNetwork.laneSpot(x, z, 0)
			if fits and not fits(try) then
				continue
			end
			local nearest = math.huge
			for _, other in spots do
				nearest = math.min(nearest, math.sqrt((try.x - other.x) ^ 2 + (try.z - other.z) ^ 2))
			end
			if nearest > room then
				best, room = try, nearest
			end
			if room >= base.reach * apart then
				break
			end
		end
		if best then
			table.insert(spots, best)
		end
	end
	return spots
end

local function dropCrates(list: { Crate }, id: string)
	local def, map = EventConfig.Town.CrateDrop, MapConfig.ById[id]
	local first = 0
	for _, crate in list do
		first = math.max(first, crate.id)
	end
	for i, p in spread(map.crates, def.crates, def.apart) do
		table.insert(list, { id = first + i, map = id, x = p.x, z = p.z, cash = rng:NextInteger(def.cash[1], def.cash[2]) * map.pay })
	end
end

-- The height of the road at a spot, or nil under a bridge or a roof
local function openRoad(x: number, z: number): number?
	local hit = workspace:Raycast(Vector3.new(x, 90, z), Vector3.new(0, -120, 0))
	if not hit then
		return 0
	end
	return if hit.Position.Y < 6 then hit.Position.Y else nil
end

local function sendSaucers(list: { SaucerPath.Saucer }, id: string)
	local def, map = EventConfig.Town.Invasion, MapConfig.ById[id]
	local keep = { Vector2.new(map.arrive.x, map.arrive.z) }
	for _, player in Players:GetPlayers() do
		local vehicle = VehicleService.get(player)
		if vehicle then
			table.insert(keep, Vector2.new(vehicle.chassis.Position.X, vehicle.chassis.Position.Z))
		end
	end
	local first = #list
	local function lane(p: RoadNetwork.Point): (RoadNetwork.Point, RoadNetwork.Point)
		-- as far as the lane goes straight on, over junctions too
		local _, way = RoadNetwork.laneSpot(p.x, p.z, 0)
		local start = RoadNetwork.snap(p.x, p.z).off
		local function reach(sign: number): RoadNetwork.Point
			local last = p
			for d = 5, def.patrol, 5 do
				local at = { x = p.x + way.x * d * sign, z = p.z + way.z * d * sign }
				local snap = RoadNetwork.snap(at.x, at.z)
				if snap.off > math.min(start + 3, snap.half - 3) then
					break
				end
				last = at
			end
			return last
		end
		return reach(-1), reach(1)
	end
	local function fits(p: RoadNetwork.Point): boolean
		for _, spot in keep do
			if (spot - Vector2.new(p.x, p.z)).Magnitude < def.clear + def.patrol then
				return false
			end
		end
		local a, b = lane(p)
		return openRoad(p.x, p.z) ~= nil and openRoad(a.x, a.z) ~= nil and openRoad(b.x, b.z) ~= nil
	end
	for i, p in spread(map.crates, def.saucers, def.apart, fits) do
		local a, b = lane(p)
		table.insert(list, {
			id = first + i,
			map = id,
			y = openRoad(p.x, p.z) or 0,
			ax = a.x,
			az = a.z,
			bx = b.x,
			bz = b.z,
			phase = rng:NextNumber() * math.pi * 2,
		})
	end
end

-- What an event has lying about on a map, the first time somebody is there to see it
local function furnish(event: TownEvent, id: string)
	if dropped[id] then
		return
	end
	dropped[id] = true
	if event.crates then
		dropCrates(event.crates, id)
	elseif event.saucers then
		sendSaucers(event.saucers, id)
	end
end

-- After travelling: show what is going on here
function EventService.arrived(player: Player)
	if current and workspace:GetServerTimeNow() < current.endsAt then
		furnish(current, mapOf(player))
	end
	EventService.push(player)
end

function EventService.pushAll()
	for _, player in Players:GetPlayers() do
		EventService.push(player)
	end
end

function EventService.current(): TownEvent?
	return current
end

-- Pay multipliers that apply to a job collected from `pickupKind`
function EventService.multipliers(pickupKind: string): { { label: string, factor: number } }
	if current then
		if current.kind == "Rain" then
			return { { label = "Rain bonus", factor = EventConfig.Town.Rain.payMultiplier } }
		elseif current.kind == "RushHour" then
			return { { label = "Rush hour", factor = EventConfig.Town.RushHour.payMultiplier } }
		elseif current.kind == "Surge" and current.surge == pickupKind then
			return { { label = "Surge pricing", factor = EventConfig.Town.Surge.payMultiplier } }
		end
	end
	return {}
end

function EventService.begin(kind: string)
	local def = (EventConfig.Town :: any)[kind]
	local event: TownEvent = {
		kind = kind,
		title = def.title,
		icon = def.icon,
		body = def.body,
		endsAt = workspace:GetServerTimeNow() + def.duration,
	}
	if kind == "Surge" then
		event.surge = ({ "Restaurant", "Shop", "Warehouse" })[rng:NextInteger(1, 3)]
		event.body = def.body:format(event.surge)
	elseif kind == "CrateDrop" then
		event.crates = {}
	elseif kind == "Invasion" then
		event.saucers = {}
		event.beamsAt = workspace:GetServerTimeNow() + def.settle
	end
	dropped = {}
	furnish(event, MapConfig.Home.id)
	for _, player in Players:GetPlayers() do
		furnish(event, mapOf(player))
	end
	helpers = {}
	if kind == "BigOrder" then
		event.goal = math.min(def.base + def.perPlayer * #Players:GetPlayers(), def.most)
		event.done = 0
	end
	current = event
	if hosts[kind] then
		hosts[kind].begin(event)
	end
	EventService.pushAll()
end

-- A finished delivery counts towards the big order
function EventService.delivered(player: Player)
	local event = current
	if event and event.goal and event.done and event.done < event.goal and workspace:GetServerTimeNow() < event.endsAt then
		event.done += 1
		helpers[player] = (helpers[player] or 0) + 1
		EventService.pushAll()
	end
end

function EventService.removePlayer(player: Player)
	helpers[player] = nil
end

function EventService.finish()
	local event, paid = current, helpers
	current, helpers = nil, {} -- before paying, so an order can never pay twice
	if event and event.goal and event.done then
		local def = EventConfig.Town.BigOrder
		local filled = event.done >= event.goal
		local count = 0
		for player in paid do
			count += 1
			local cash = EconomyService.scale(player, if filled then def.cash else def.cash / 2)
			Network.send(player, "Notice", {
				title = if filled then "Together you did it!" else "Time is up!",
				body = if filled then `The bar is full. Your share: +{Format.money(cash)}` else `The bar was not full. Half pay: +{Format.money(cash)}`,
				tone = "good",
				sound = "Purchase",
			})
			EconomyService.grant(player, cash, def.xp)
			Analytics.custom(player, "BigOrder", count, if filled then "How - Filled" else "How - Not filled")
		end
	end
	EventService.pushAll()
	if event and hosts[event.kind] then
		hosts[event.kind].finish(event)
	end
end

function EventService.step()
	local event = current
	if not event then
		return
	end
	if workspace:GetServerTimeNow() >= event.endsAt or (event.crates and #event.crates == 0) or (event.goal and event.done == event.goal) then
		EventService.finish()
		return
	end
	local crates = event.crates
	if not crates then
		return
	end
	for _, player in Players:GetPlayers() do
		local vehicle = VehicleService.get(player)
		if vehicle and vehicle.seat.Occupant then
			local p = vehicle.chassis.Position
			for i = #crates, 1, -1 do
				local crate = crates[i]
				if (Vector2.new(p.X, p.Z) - Vector2.new(crate.x, crate.z)).Magnitude < 16 then
					table.remove(crates, i)
					local cash = EconomyService.scale(player, crate.cash)
					EconomyService.grant(player, cash, 15)
					QuestService.progress(player, "crates", 1)
					Network.send(player, "Notice", { title = "Crate collected!", body = `+{Format.money(cash)}`, tone = "good", sound = "Pickup" })
					EventService.pushAll()
				end
			end
		end
	end
end

-- The next event somebody here has paid for, and who that was. It stays in their save until it starts, so one that
-- never got its turn is still there the next time they play.
local function order(): (string?, Player?)
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data and data.shop.events[1] then
			return data.shop.events[1], player
		end
	end
	return nil, nil
end

-- Waits for the next event to be due, or for one that was paid for
local function pause(seconds: number)
	local til = os.clock() + seconds
	while (os.clock() < til and not order()) or EventService.held do
		task.wait(0.5)
	end
end

local function thank(player: Player, kind: string)
	for _, other in Players:GetPlayers() do
		Network.send(other, "Notice", {
			icon = (EventConfig.Town :: any)[kind].icon,
			title = `{player.DisplayName} started this one!`,
			body = "A treat for the whole town",
			tone = "good",
		})
	end
end

local last = ""

-- One event from start to finish, and the quiet time after it
local function round()
	while current do -- started by DevTools: it is not cut short
		task.wait(0.5)
		EventService.step()
	end
	local pool = {}
	for kind, def in EventConfig.Town :: any do
		if kind ~= last then
			for _ = 1, def.weight do
				table.insert(pool, kind)
			end
		end
	end
	local paid, buyer = order()
	last = paid or pool[rng:NextInteger(1, #pool)]
	local started = os.clock()
	EventService.begin(last)
	local data = buyer and DataService.get(buyer)
	if paid and buyer and data then
		table.remove(data.shop.events, 1)
		thank(buyer, paid)
		task.spawn(DataService.save, buyer)
	end
	while current do
		task.wait(0.15)
		EventService.step()
	end
	task.wait(5) -- a breath between two that were paid for
	pause(EventConfig.Every - (os.clock() - started))
end

function EventService.start()
	task.spawn(function()
		pause(EventConfig.FirstEventAfter)
		while true do
			local ok, message = xpcall(round, debug.traceback)
			if not ok then -- reported, and the town gets its next event all the same
				task.spawn(error, message, 0)
				current = nil
				task.spawn(EventService.pushAll)
				task.wait(5)
			end
		end
	end)
end

return EventService
