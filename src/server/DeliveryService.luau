--!strict
--[[
	Delivery state machine, fully server-side:

		Offers -> ToPickup -> ToDropoff -> (reward) -> Offers

	The client only ever says "accept offer <id>", "cancel" or "refresh". Loading and unloading are
	detected here from the vehicle's replicated position, so there is no "complete" remote to abuse.
]]
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local RoadNetwork = require(Shared.RoadNetwork)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local JobGenerator = require(script.Parent.JobGenerator)
local Network = require(script.Parent.Network)
local VehicleService = require(script.Parent.VehicleService)

type Active = {
	job: JobGenerator.Job,
	stage: "ToPickup" | "ToDropoff",
	legStart: number,
	legFrom: Vector3,
	deadline: number?,
	dwell: number,
}
type Session = { offers: { JobGenerator.Job }, refreshAt: number, active: Active? }

local DeliveryService = {}
local sessions: { [Player]: Session } = {}
local rng = Random.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

local function position(player: Player): Vector3
	local vehicle = VehicleService.get(player)
	if vehicle then
		return vehicle.chassis.Position
	end
	local root = player.Character and player.Character.PrimaryPart
	return if root then root.Position else Vector3.zero
end

local function pushOffers(player: Player, session: Session)
	Network.send(player, "Offers", { jobs = session.offers, refreshAt = session.refreshAt })
end

local function pushActive(player: Player, session: Session)
	local active = session.active
	Network.send(player, "Delivery", if active
		then { job = active.job, stage = active.stage, deadline = active.deadline, dwell = active.dwell > 0 }
		else false)
end

local function newOffers(player: Player, session: Session)
	local p = position(player)
	local tier = EconomyService.garageStats(player)
	session.offers = JobGenerator.offers(rng, p.X, p.Z, EconomyService.level(player), tier)
	session.refreshAt = now() + DeliveryConfig.RefreshCooldown
	pushOffers(player, session)
end

function DeliveryService.pushAll(player: Player)
	local session = sessions[player]
	if session then
		pushOffers(player, session)
		pushActive(player, session)
	end
end

function DeliveryService.addPlayer(player: Player)
	local session: Session = { offers = {}, refreshAt = 0, active = nil }
	sessions[player] = session
	newOffers(player, session)
end

function DeliveryService.removePlayer(player: Player)
	sessions[player] = nil
end

function DeliveryService.accept(player: Player, id: unknown): (boolean, string?)
	local session = sessions[player]
	if not session or type(id) ~= "string" then
		return false, "Invalid job"
	end
	if session.active then
		return false, "Finish your current delivery first"
	end
	for _, job in session.offers do
		if job.id == id then
			session.active = {
				job = job, stage = "ToPickup", legStart = now(), legFrom = position(player), deadline = nil, dwell = 0,
			}
			session.offers = {} -- each offer can be used once
			pushOffers(player, session)
			pushActive(player, session)
			return true
		end
	end
	return false, "That job has expired"
end

function DeliveryService.cancel(player: Player): (boolean, string?)
	local session = sessions[player]
	if not session or not session.active then
		return false, "No active delivery"
	end
	session.active = nil
	VehicleService.setCargo(player, false)
	EconomyService.breakStreak(player)
	pushActive(player, session)
	newOffers(player, session)
	return true
end

function DeliveryService.refresh(player: Player): (boolean, string?)
	local session = sessions[player]
	if not session or session.active then
		return false, "Finish your current delivery first"
	end
	if now() < session.refreshAt then
		return false, "New jobs are on the way"
	end
	newOffers(player, session)
	return true
end

local function complete(player: Player, session: Session, active: Active, vehicle: VehicleService.Vehicle)
	session.active = nil -- cleared before paying: a job can never be rewarded twice
	local data = DataService.get(player)
	if not data then
		return
	end
	local timeLeft = (active.deadline or 0) - now()
	local payout = JobGenerator.payout(active.job, vehicle.stats, timeLeft, data.streak)
	local xp = if payout.onTime then active.job.xp else active.job.xp // 2
	local before, after = EconomyService.rewardDelivery(player, payout.total, xp, payout.onTime)
	VehicleService.setCargo(player, false)
	Network.send(player, "Completed", {
		job = active.job, payout = payout, xp = xp, streak = data.streak, timeLeft = timeLeft,
		levelUp = if after > before then after else nil,
	})
	pushActive(player, session)
	newOffers(player, session)
end

-- Has enough time passed for this leg to be physically possible?
local function plausible(player: Player, active: Active, target: Vector3): boolean
	local _, top = EconomyService.garageStats(player)
	local straight = (Vector3.new(target.X, 0, target.Z) - Vector3.new(active.legFrom.X, 0, active.legFrom.Z)).Magnitude
	local minimum = math.max(0, straight - DeliveryConfig.ZoneRadius * 2) / (top * DeliveryConfig.MaxSpeedTolerance)
	return now() - active.legStart >= minimum
end

function DeliveryService.step(dt: number)
	for player, session in sessions do
		local active = session.active
		local vehicle = active and VehicleService.get(player)
		if active and vehicle then
			local location = RoadNetwork.LocationById[if active.stage == "ToPickup" then active.job.pickup else active.job.dropoff]
			local target = Vector3.new(location.x, 0, location.z)
			local p, v = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity
			local inside = (Vector2.new(p.X, p.Z) - Vector2.new(target.X, target.Z)).Magnitude <= DeliveryConfig.ZoneRadius
				and math.abs(p.Y) < 25
				and v.Magnitude <= DeliveryConfig.StopSpeed
				and vehicle.seat.Occupant ~= nil
				and plausible(player, active, target)

			local before = active.dwell
			active.dwell = if inside then active.dwell + dt else 0
			if active.dwell >= DeliveryConfig.DwellTime then
				if active.stage == "ToPickup" then
					active.stage = "ToDropoff"
					active.legStart, active.legFrom, active.dwell = now(), target, 0
					active.deadline = now() + active.job.timeLimit
					VehicleService.setCargo(player, true)
					pushActive(player, session)
				else
					complete(player, session, active, vehicle)
				end
			elseif (before > 0) ~= (active.dwell > 0) then
				pushActive(player, session) -- start / stop the loading ring on the client
			end
		end
	end
end

function DeliveryService.hasCargo(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.active ~= nil and session.active.stage == "ToDropoff"
end

function DeliveryService.start()
	Network.handle("AcceptJob", 0.3, DeliveryService.accept)
	Network.handle("CancelJob", 1, DeliveryService.cancel)
	Network.handle("RefreshJobs", 1, DeliveryService.refresh)
	VehicleService.onSpawned(function(player)
		if DeliveryService.hasCargo(player) then
			VehicleService.setCargo(player, true)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			DeliveryService.step(acc)
			acc = 0
		end
	end)
end

return DeliveryService
