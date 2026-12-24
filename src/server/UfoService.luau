--!strict
--[[
	The saucers of an "Invasion". One hunts each player who has nothing else going on: every few seconds it marks a ring on
	the road just ahead of the car, and a moment later a beam comes down on it. Whoever is still in the ring is lifted off
	the road for a couple of seconds and set down again. Nothing is taken: the delivery clock gets the time back.

	The server picks the spots and counts who was in them. The lift itself is done by the driver's own computer, which
	moves their car anyway (Drive/DriveController), and the saucers are drawn by World/Invasion.
]]
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local Format = require(Shared.Format)
local Config = EventConfig.Town.Invasion

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local DeliveryService = require(script.Parent.DeliveryService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local VehicleService = require(script.Parent.VehicleService)

type Beam = { x: number, z: number, at: number }
type Hunt = { nextAt: number, beam: Beam?, dodged: number, caught: number }

local UfoService = {}
local hunts: { [Player]: Hunt } = {}
local rng = Random.new()

local function tell(player: Player, message: any)
	message.userId = player.UserId
	for _, other in Players:GetPlayers() do -- everybody sees the saucers
		Network.send(other, "Beam", message)
	end
end

-- Not somebody being chased, against the clock, helping or carrying something that breaks, and not a beginner
local function huntable(player: Player, vehicle: VehicleService.Vehicle): boolean
	local data = DataService.get(player)
	return data ~= nil
		and data.deliveries >= Config.minDeliveries
		and Moments.current(player) == nil
		and not DeliveryService.carriesFragile(player)
		and vehicle.seat.Occupant ~= nil
		and not vehicle.chassis.Anchored
end

local function finish()
	for player, hunt in hunts do
		if hunt.dodged > 0 and player.Parent then
			local cash = EconomyService.scale(player, Config.cash * hunt.dodged)
			Network.send(player, "Notice", {
				icon = "ufo",
				title = "The saucers have gone",
				body = `{hunt.dodged} beam{if hunt.dodged > 1 then "s" else ""} dodged: +{Format.money(cash)}`,
				tone = "good",
				sound = "Purchase",
			})
			EconomyService.grant(player, cash, Config.xp * hunt.dodged)
		end
		Analytics.custom(player, "Invasion", hunt.dodged, `Caught - {math.min(hunt.caught, 5)}`)
	end
	hunts = {}
end

function UfoService.step()
	local event = EventService.current()
	if not event or event.kind ~= "Invasion" then
		if next(hunts) then
			finish()
		end
		return
	end
	local now = workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		local vehicle = VehicleService.get(player)
		if not vehicle then
			continue
		end
		local hunt = hunts[player]
		if not hunt then
			hunt = { nextAt = event.endsAt - Config.duration + Config.settle, beam = nil, dodged = 0, caught = 0 }
			hunts[player] = hunt
		end
		local p, v = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity
		local beam = hunt.beam
		if beam then
			if now >= beam.at then
				hunt.beam = nil
				hunt.nextAt = now + Config.lift + rng:NextNumber(Config.gap[1], Config.gap[2])
				if not huntable(player, vehicle) then
					tell(player, { over = true })
				elseif (Vector2.new(p.X, p.Z) - Vector2.new(beam.x, beam.z)).Magnitude <= Config.radius then
					hunt.caught += 1
					DeliveryService.forgive(player, Config.lift + 1)
					tell(player, { x = beam.x, z = beam.z, caught = true })
				else
					hunt.dodged += 1
					tell(player, { x = beam.x, z = beam.z, dodged = hunt.dodged })
				end
			end
		elseif now >= hunt.nextAt and now + Config.warning < event.endsAt - 1 and huntable(player, vehicle) then
			local reach = Config.warning * Config.lead
			local spot = { x = p.X + v.X * reach, z = p.Z + v.Z * reach, at = now + Config.warning }
			hunt.beam = spot
			tell(player, { x = spot.x, z = spot.z, at = spot.at })
		end
	end
end

function UfoService.removePlayer(player: Player)
	hunts[player] = nil
end

function UfoService.start()
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			UfoService.step()
		end
	end)
end

return UfoService
