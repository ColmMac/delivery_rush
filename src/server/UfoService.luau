--!strict
--[[
	The saucers of an "Invasion". EventService puts them over the roads, away from everybody, each patrolling one lane
	with its beam on. Whoever drives through a beam is lifted off the road for a couple of seconds and set down again;
	the delivery clock gets the time back. Nobody is followed, and a car that stands still is left alone.

	The server decides who was caught. The lift itself is done by the driver's own computer, which moves their car anyway
	(Drive/DriveController), and the saucers are drawn by World/Invasion.
]]
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local Format = require(Shared.Format)
local SaucerPath = require(Shared.SaucerPath)
local Config = EventConfig.Town.Invasion

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local DeliveryService = require(script.Parent.DeliveryService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local VehicleService = require(script.Parent.VehicleService)

type Visit = {
	at: Vector2?, -- where the car was a moment ago
	safeUntil: number, -- set down a moment ago
	near: { [number]: boolean }, -- saucers being passed right now
	done: { [number]: boolean }, -- saucers that caught this player or were dodged already
	dodged: number,
	caught: number,
}

local UfoService = {}
local visits: { [Player]: Visit } = {}

local function finish()
	for player, visit in visits do
		if visit.dodged > 0 and player.Parent then
			local cash = EconomyService.scale(player, Config.cash * visit.dodged)
			Network.send(player, "Notice", {
				icon = "ufo",
				title = "The saucers have gone",
				body = `{visit.dodged} beam{if visit.dodged > 1 then "s" else ""} dodged: +{Format.money(cash)}`,
				tone = "good",
				sound = "Purchase",
			})
			EconomyService.grant(player, cash, Config.xp * visit.dodged)
		end
		Analytics.custom(player, "Invasion", visit.dodged, `Caught - {math.min(visit.caught, 5)}`)
	end
	visits = {}
end

-- How close the way from `a` to `b` comes to `c`: a fast car crosses a beam between two looks
local function closest(a: Vector2, b: Vector2, c: Vector2): number
	local way = b - a
	local length = way.Magnitude
	if length < 0.01 or length > 60 then -- standing still, or put somewhere else
		return (b - c).Magnitude
	end
	local t = math.clamp((c - a):Dot(way) / (length * length), 0, 1)
	return (a + way * t - c).Magnitude
end

local function catch(player: Player, visit: Visit, id: number, now: number)
	visit.caught += 1
	visit.done[id] = true
	visit.safeUntil = now + Config.lift + Config.rest
	Moments.hold(player, now + Config.lift + 1)
	DeliveryService.forgive(player, Config.lift + 1)
	Analytics.setback(player, "Caught by a saucer")
	for _, other in Players:GetPlayers() do -- everybody sees it happen
		Network.send(other, "Beam", { userId = player.UserId, id = id, caught = true })
	end
end

function UfoService.step()
	local event = EventService.current()
	if not event or not event.saucers then
		if next(visits) then
			finish()
		end
		return
	end
	local now = workspace:GetServerTimeNow()
	if now < (event.beamsAt or 0) then
		return
	end
	for _, player in Players:GetPlayers() do
		local vehicle, data = VehicleService.get(player), DataService.get(player)
		if not vehicle or not data or Moments.racing(player) then
			continue
		end
		local visit: Visit = visits[player] or { at = nil, safeUntil = 0, near = {}, done = {}, dodged = 0, caught = 0 }
		visits[player] = visit
		local p, v = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity
		local here = Vector2.new(p.X, p.Z)
		local before = visit.at or here
		visit.at = here
		if vehicle.chassis.Anchored or not vehicle.seat.Occupant or now < visit.safeUntil then
			continue
		end
		local driving = Vector3.new(v.X, 0, v.Z).Magnitude > Config.minSpeed
		for _, saucer in event.saucers do
			if saucer.map ~= data.map then
				continue
			end
			local x, z = SaucerPath.at(saucer, now)
			local gap = closest(before, here, Vector2.new(x, z))
			if gap <= Config.radius and driving and p.Y < saucer.y + 12 then
				catch(player, visit, saucer.id, now)
				visit.near[saucer.id] = nil
				break
			elseif gap < Config.near then
				visit.near[saucer.id] = driving or visit.near[saucer.id]
			elseif visit.near[saucer.id] and gap > Config.near + 10 then
				visit.near[saucer.id] = nil
				if not visit.done[saucer.id] then
					visit.done[saucer.id] = true
					visit.dodged += 1
					Network.send(player, "Beam", { userId = player.UserId, id = saucer.id, dodged = visit.dodged })
				end
			end
		end
	end
end

function UfoService.removePlayer(player: Player)
	visits[player] = nil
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
