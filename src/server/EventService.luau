--!strict
-- Town-wide events at a steady pace: rush hour, surge pricing, rain, supply crates, big orders and, rarely, saucers.
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local Format = require(Shared.Format)
local MapConfig = require(Shared.MapConfig)
local RoadNetwork = require(Shared.RoadNetwork)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local VehicleService = require(script.Parent.VehicleService)

type Crate = { id: number, map: string, x: number, z: number, cash: number }
type TownEvent = { kind: string, title: string, icon: string, body: string, endsAt: number, surge: string?, crates: { Crate }?, goal: number?, done: number? }

local EventService = {}
local current: TownEvent? = nil
local rng = Random.new()
local helpers: { [Player]: boolean } = {} -- who has delivered towards the big order

local dropped: { [string]: boolean } = {} -- maps that have had their crates in this event

local function mapOf(player: Player): string
	local data = DataService.get(player)
	return if data then data.map else MapConfig.Home.id
end

-- Everyone is only told about the crates on their own map
function EventService.push(player: Player)
	local event: any = current
	if event and event.crates then
		local crates, map = {}, mapOf(player)
		for _, crate in event.crates do
			if crate.map == map then
				table.insert(crates, crate)
			end
		end
		event = table.clone(event)
		event.crates = crates
	end
	Network.send(player, "TownEvent", event or false)
end

local function dropCrates(event: TownEvent, id: string)
	if dropped[id] then
		return
	end
	dropped[id] = true
	local def, map, list = EventConfig.Town.CrateDrop, MapConfig.ById[id], event.crates :: { Crate }
	local base = map.crates
	local first = 0
	for _, crate in list do
		first = math.max(first, crate.id)
	end
	local spots: { { x: number, z: number } } = {}
	for i = 1, def.crates do
		-- the first try that is far enough from the others, otherwise the furthest of them all
		local p, room = nil :: any, -1
		for _ = 1, 40 do
			local try = RoadNetwork.laneSpot(base.x + rng:NextInteger(-base.reach, base.reach), base.z + rng:NextInteger(-base.reach, base.reach), 0)
			local nearest = math.huge
			for _, other in spots do
				nearest = math.min(nearest, math.sqrt((try.x - other.x) ^ 2 + (try.z - other.z) ^ 2))
			end
			if nearest > room then
				p, room = try, nearest
			end
			if room >= base.reach * def.apart then
				break
			end
		end
		spots[i] = p
		table.insert(list, { id = first + i, map = id, x = p.x, z = p.z, cash = rng:NextInteger(def.cash[1], def.cash[2]) * map.pay })
	end
end

-- After travelling: show what is going on here
function EventService.arrived(player: Player)
	if current and current.crates and workspace:GetServerTimeNow() < current.endsAt then
		dropCrates(current, mapOf(player))
	end
	EventService.push(player)
end

local function broadcast()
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
		dropped = {}
		dropCrates(event, MapConfig.Home.id)
		for _, player in Players:GetPlayers() do
			dropCrates(event, mapOf(player))
		end
	end
	helpers = {}
	if kind == "BigOrder" then
		event.goal = math.min(def.base + def.perPlayer * #Players:GetPlayers(), def.most)
		event.done = 0
	end
	current = event
	broadcast()
end

-- A finished delivery counts towards the big order
function EventService.delivered(player: Player)
	local event = current
	if event and event.goal and event.done and event.done < event.goal and workspace:GetServerTimeNow() < event.endsAt then
		event.done += 1
		helpers[player] = true
		broadcast()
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
				title = if filled then "Big order filled!" else "Big order finished",
				body = `Your share: +{Format.money(cash)}`,
				tone = "good",
				sound = "Purchase",
			})
			EconomyService.grant(player, cash, def.xp)
			Analytics.custom(player, "BigOrder", count, if filled then "Filled" else "Not filled")
		end
	end
	broadcast()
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
					local cash = math.floor(crate.cash * (1 + 0.1 * (EconomyService.level(player) - 1)))
					EconomyService.grant(player, cash, 15)
					QuestService.progress(player, "crates", 1)
					Network.send(player, "Notice", { title = "Crate collected!", body = `+£{cash}`, tone = "good", sound = "Pickup" })
					broadcast()
				end
			end
		end
	end
end

function EventService.start()
	task.spawn(function()
		task.wait(EventConfig.FirstEventAfter)
		local last = ""
		while true do
			local pool = {}
			for kind, def in EventConfig.Town :: any do
				if kind ~= last then
					for _ = 1, def.weight do
						table.insert(pool, kind)
					end
				end
			end
			last = pool[rng:NextInteger(1, #pool)]
			local started = os.clock()
			EventService.begin(last)
			while current do
				task.wait(0.15)
				EventService.step()
			end
			task.wait(math.max(0, EventConfig.Every - (os.clock() - started)))
		end
	end)
end

return EventService
