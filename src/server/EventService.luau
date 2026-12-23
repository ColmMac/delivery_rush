--!strict
-- Town-wide events on a loose timer: rush hour, surge pricing and supply crates.
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local RoadNetwork = require(Shared.RoadNetwork)

local EconomyService = require(script.Parent.EconomyService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local VehicleService = require(script.Parent.VehicleService)

type Crate = { id: number, x: number, z: number, cash: number }
type TownEvent = { kind: string, title: string, icon: string, body: string, endsAt: number, surge: string?, crates: { Crate }? }

local EventService = {}
local current: TownEvent? = nil
local rng = Random.new()

function EventService.push(player: Player)
	Network.send(player, "TownEvent", current or false)
end

local function broadcast()
	for _, player in Players:GetPlayers() do
		EventService.push(player)
	end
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
		kind = kind, title = def.title, icon = def.icon, body = def.body, endsAt = workspace:GetServerTimeNow() + def.duration,
	}
	if kind == "Surge" then
		event.surge = ({ "Restaurant", "Shop", "Warehouse" })[rng:NextInteger(1, 3)]
		event.body = def.body:format(event.surge)
	elseif kind == "CrateDrop" then
		event.crates = {}
		for i = 1, def.crates do
			local p = RoadNetwork.laneSpot(rng:NextInteger(-700, 700), rng:NextInteger(-700, 700), 0)
			table.insert(event.crates :: { Crate }, { id = i, x = p.x, z = p.z, cash = rng:NextInteger(def.cash[1], def.cash[2]) })
		end
	end
	current = event
	broadcast()
	for _, player in Players:GetPlayers() do
		Moments.fire("EventBegan", player, { kind = kind })
	end
end

function EventService.finish()
	current = nil
	broadcast()
end

function EventService.step()
	local event = current
	if not event then
		return
	end
	if workspace:GetServerTimeNow() >= event.endsAt or (event.crates and #event.crates == 0) then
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
					EconomyService.grant(player, cash, 15, "Crate")
					Moments.fire("EventJoined", player, { kind = event.kind })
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
			EventService.begin(last)
			while current do
				task.wait(0.15)
				EventService.step()
			end
			task.wait(rng:NextInteger(EventConfig.Gap[1], EventConfig.Gap[2]))
		end
	end)
end

return EventService
