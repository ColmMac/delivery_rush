--!strict
--[[
	Delivery state machine, fully server-side:

		Offers -> ToPickup -> ToDropoff -> (reward) -> Offers

	The client only ever says "accept offer <id>", "cancel" or "refresh". Loading and unloading are
	detected here from the vehicle's replicated position, so there is no "complete" remote to abuse.
]]
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CareerConfig = require(Shared.CareerConfig)
local CityData = require(Shared.CityData)
local DeliveryConfig = require(Shared.DeliveryConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)
local RoadNetwork = require(Shared.RoadNetwork)

local CareerService = require(script.Parent.CareerService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local FriendsService = require(script.Parent.FriendsService)
local JobGenerator = require(script.Parent.JobGenerator)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local RaidService = require(script.Parent.RaidService)
local TutorialService = require(script.Parent.TutorialService)
local VehicleService = require(script.Parent.VehicleService)

type Active = {
	job: JobGenerator.Job,
	stage: "ToPickup" | "ToDropoff",
	legStart: number,
	legFrom: Vector3,
	deadline: number?,
	dwell: number,
	stop: number, -- index into job.dropoffs
	integrity: number, -- fragile cargo condition
	lastSpeed: number,
	raid: string?, -- "escaped" | "stolen"
	drift: number, -- seconds of sliding with the parcel on board
	bullseye: boolean, -- stopped in the middle of the last ring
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
	return if root then root.Position else Vector3.new(CityData.Points.player.x, 0, CityData.Points.player.z) -- about to spawn
end

local function targetId(active: Active): string
	return if active.stage == "ToPickup" then active.job.pickup else active.job.dropoffs[active.stop]
end

local function pushOffers(player: Player, session: Session)
	Network.send(player, "Offers", { jobs = session.offers, refreshAt = session.refreshAt })
end

local function pushActive(player: Player, session: Session)
	local active = session.active
	Network.send(player, "Delivery", if active
		then {
			job = active.job, stage = active.stage, deadline = active.deadline, loading = active.dwell > 0,
			target = targetId(active), stop = active.stop, integrity = active.integrity, raid = active.raid,
		}
		else false)
end

local function newOffers(player: Player, session: Session)
	local p = position(player)
	if TutorialService.practising(player) then
		session.offers = { JobGenerator.practice(rng, p.X, p.Z) }
		pushOffers(player, session)
		return
	end
	local tier = EconomyService.garageStats(player)
	session.offers = JobGenerator.offers(rng, p.X, p.Z, EconomyService.level(player), tier,
		DeliveryConfig.OfferCount + (if EconomyService.hasPass(player, "PriorityDispatch") then 1 else 0))
	session.refreshAt = now() + (if EconomyService.hasPass(player, "PriorityDispatch") then 1 else DeliveryConfig.RefreshCooldown)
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
				stop = 1, integrity = 1, lastSpeed = 0, raid = nil, drift = 0, bullseye = false,
			}
			session.offers = {} -- each offer can be used once
			pushOffers(player, session)
			pushActive(player, session)
			Moments.fire("Accepted", player, { job = job })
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
	Moments.fire("Cancelled", player, { job = session.active.job })
	session.active = nil
	RaidService.stop(player)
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
	if RaidService.isActive(player) then
		RaidService.stop(player, "escaped") -- made it to the door with raiders still chasing
	end
	session.active = nil -- cleared before paying: a job can never be rewarded twice
	local data = DataService.get(player)
	if not data then
		return
	end
	local job = active.job
	local timeLeft = (active.deadline or 0) - now()
	local multipliers = EventService.multipliers(RoadNetwork.LocationById[job.pickup].kind)
	if EconomyService.hasPass(player, "CourierPlus") then
		table.insert(multipliers, { label = "Courier+", factor = 1 + MonetizationConfig.CourierPlusBonus })
	end
	if FriendsService.withFriend(player) then
		table.insert(multipliers, { label = "Playing with friends", factor = 1 + CareerConfig.FriendPay })
	end
	if data.boostLeft > 0 then
		table.insert(multipliers, { label = "2x cash boost", factor = 2 })
	end
	local fragile = DeliveryConfig.Types[job.type].fragile
	local payout = JobGenerator.payout(job, {
		vehicle = vehicle.stats, timeLeft = timeLeft, streak = data.streak, raid = active.raid, multipliers = multipliers,
		drift = active.drift, bullseye = active.bullseye, extras = CareerService.extras(player, vehicle.stats.id, job.pickup),
		integrity = if fragile then active.integrity else nil,
	})
	local xp = if payout.onTime then job.xp else job.xp // 2
	EconomyService.rewardDelivery(player, payout.total, xp, payout.onTime)
	VehicleService.setCargo(player, false)
	Network.send(player, "Completed", { job = job, payout = payout, xp = xp, streak = data.streak, timeLeft = timeLeft, bullseye = active.bullseye and payout.onTime })

	local stats: { [string]: number } = { deliveries = 1, cash = payout.total, distance = job.distance, [job.type] = 1 }
	if payout.onTime then
		stats.onTime = 1
	end
	if fragile and active.integrity >= 1 then
		stats.perfectFragile = 1
	end
	if active.bullseye then
		stats.bullseye = 1
	end
	if active.drift >= 1 then
		stats.drift = active.drift
	end
	for stat, amount in stats do
		QuestService.progress(player, stat, amount)
	end
	pushActive(player, session)
	-- before the new offers: finishing the practice job is what opens the full board
	Moments.fire("Delivered", player, { job = job, payout = payout, integrity = active.integrity, raid = active.raid, vehicle = vehicle.stats.id, drift = active.drift, bullseye = active.bullseye })
	newOffers(player, session)
end

local function startRaid(player: Player, session: Session, active: Active)
	RaidService.maybeStart(player, active.job.type, function(outcome)
		if session.active ~= active then
			return
		end
		active.raid = outcome
		if outcome == "escaped" then
			QuestService.progress(player, "raidsEscaped", 1)
		end
		pushActive(player, session)
	end)
end

-- Sudden stops that the brakes cannot explain are crashes
local function checkDamage(player: Player, session: Session, active: Active, vehicle: VehicleService.Vehicle, speed: number, dt: number)
	if vehicle.chassis.Anchored then
		active.lastSpeed = 0
		return
	end
	local lost = active.lastSpeed - speed - vehicle.stats.brake * 1.6 * dt
	active.lastSpeed = speed
	if lost > DeliveryConfig.CrashThreshold and active.integrity > 0 then
		local damage = math.min(DeliveryConfig.MaxDamagePerHit, lost * DeliveryConfig.DamagePerStud)
		active.integrity = math.max(0, active.integrity - damage)
		pushActive(player, session)
		Network.send(player, "Notice", { title = "Careful!", body = `Parcel condition {math.floor(active.integrity * 100)}%`, tone = "warn" })
	end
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
			local location = RoadNetwork.LocationById[targetId(active)]
			local target = Vector3.new(location.x, 0, location.z)
			local p, v = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity
			local away = (Vector2.new(p.X, p.Z) - Vector2.new(target.X, target.Z)).Magnitude
			local inside = away <= DeliveryConfig.ZoneRadius
				and math.abs(p.Y) < 25
				and v.Magnitude <= DeliveryConfig.StopSpeed
				and vehicle.seat.Occupant ~= nil
				and plausible(player, active, target)

			if active.stage == "ToDropoff" and DeliveryConfig.Types[active.job.type].fragile then
				checkDamage(player, session, active, vehicle, v.Magnitude, dt)
			end
			local Style = DeliveryConfig.Style
			if active.stage == "ToDropoff" and not vehicle.chassis.Anchored then
				local cf = vehicle.chassis.CFrame
				if math.abs(v:Dot(cf.RightVector)) > Style.MinSide and v:Dot(cf.LookVector) > Style.MinSpeed then
					active.drift += dt
				end
			end
			active.bullseye = inside and away <= Style.Bullseye
			local before = active.dwell
			active.dwell = if inside then active.dwell + dt else 0
			if active.dwell >= DeliveryConfig.DwellTime then
				if active.stage == "ToPickup" then
					active.stage = "ToDropoff"
					active.legStart, active.legFrom, active.dwell = now(), target, 0
					active.deadline = now() + active.job.timeLimit
					VehicleService.setCargo(player, true)
					pushActive(player, session)
					Moments.fire("Collected", player, { job = active.job })
					startRaid(player, session, active)
				elseif active.stop < #active.job.dropoffs then
					active.stop += 1
					active.legStart, active.legFrom, active.dwell = now(), target, 0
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
	Moments.on("SkippedTutorial", function(player)
		local session = sessions[player]
		if session and not session.active then
			newOffers(player, session)
		end
	end)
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
