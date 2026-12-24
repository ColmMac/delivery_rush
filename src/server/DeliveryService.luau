--!strict
--[[
	Delivery state machine, fully server-side:

		Offers -> ToPickup -> ToDropoff -> (reward) -> Offers

	The client only ever says "accept offer <id>", "cancel" or "refresh". Loading and unloading are
	detected here from the vehicle's replicated position, so there is no "complete" remote to abuse.
]]
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BookConfig = require(Shared.BookConfig)
local DeliveryConfig = require(Shared.DeliveryConfig)
local EventConfig = require(Shared.EventConfig)
local MapConfig = require(Shared.MapConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local TutorialConfig = require(Shared.TutorialConfig)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local FriendService = require(script.Parent.FriendService)
local JobGenerator = require(script.Parent.JobGenerator)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local RaidService = require(script.Parent.RaidService)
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
	stolen: number?, -- share of the pay the raiders took
}
type Session = { offers: { JobGenerator.Job }, refreshAt: number, active: Active? }

local DeliveryService = {}
local sessions: { [Player]: Session } = {}
local rng = Random.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

local function position(player: Player): Vector3
	local data, vehicle = DataService.get(player), VehicleService.get(player)
	local root = player.Character and player.Character.PrimaryPart
	local map = MapConfig.ById[if data then data.map else MapConfig.Home.id]
	local at = if vehicle then vehicle.chassis.Position elseif root then root.Position else nil
	-- still spawning, or not yet on the map they work in: they are about to appear here
	return if at and MapConfig.at(at.X) == map then at else Vector3.new(map.arrive.x, 0, map.arrive.z)
end

local function targetId(active: Active): string
	return if active.stage == "ToPickup" then active.job.pickup else active.job.dropoffs[active.stop]
end

local function pushOffers(player: Player, session: Session)
	Network.send(player, "Offers", { jobs = session.offers, refreshAt = session.refreshAt })
end

local function pushActive(player: Player, session: Session)
	local active = session.active
	Network.send(
		player,
		"Delivery",
		if active
			then {
				job = active.job,
				stage = active.stage,
				deadline = active.deadline,
				loading = active.dwell > 0,
				target = targetId(active),
				stop = active.stop,
				integrity = active.integrity,
				raid = active.raid,
			}
			else false
	)
end

-- Told about every paid delivery, after it is paid. One faulty listener must not hold up the next job.
export type Completed = { job: JobGenerator.Job, payout: JobGenerator.Payout, xp: number }
local completedListeners: { (Player, Completed) -> () } = {}
function DeliveryService.onCompleted(callback: (Player, Completed) -> ())
	table.insert(completedListeners, callback)
end

-- What the town book adds to the offers: new doors more often, and today's regular until they are served
local function bookExtras(data: DataService.SaveData, at: Vector3): JobGenerator.Extras
	local fresh: { [string]: boolean } = {}
	for _, door in BookConfig.Doors do
		if not data.book.visits[door.id] then
			fresh[door.id] = true
		end
	end
	local extras: JobGenerator.Extras = { fresh = fresh, freshWeight = BookConfig.FreshWeight }
	local today = QuestService.today()
	local door = BookConfig.regular(today)
	local near = (Vector2.new(door.x, door.z) - Vector2.new(at.X, at.Z)).Magnitude < DeliveryConfig.ZoneRadius * 3
	if data.map == MapConfig.Home.id and data.deliveries >= BookConfig.RegularFrom and data.book.regular < today and not near then
		extras.regular, extras.regularDay = door.id, today
	end
	return extras
end

local function newOffers(player: Player, session: Session)
	local p = position(player)
	local tier = EconomyService.garageStats(player)
	local data = DataService.get(player)
	session.offers = JobGenerator.offers(
		rng,
		p.X,
		p.Z,
		EconomyService.level(player),
		tier,
		DeliveryConfig.OfferCount + (if EconomyService.hasPass(player, "PriorityDispatch") then 1 else 0),
		data ~= nil and data.deliveries < DeliveryConfig.Newcomer.deliveries,
		if data then bookExtras(data, p) else nil
	)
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

-- After travelling: the old offers are on another map
function DeliveryService.arrived(player: Player)
	local session = sessions[player]
	if session and not session.active then
		newOffers(player, session)
	end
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
				job = job,
				stage = "ToPickup",
				legStart = now(),
				legFrom = position(player),
				deadline = nil,
				dwell = 0,
				stop = 1,
				integrity = 1,
				lastSpeed = 0,
				raid = nil,
			}
			local data = DataService.get(player)
			if data and data.deliveries == 0 then
				job.timeLimit *= TutorialConfig.FirstJobTime
			end
			session.offers = {} -- each offer can be used once
			pushOffers(player, session)
			pushActive(player, session)
			Analytics.delivery(player, 1, job.type)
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
	RaidService.stop(player)
	VehicleService.setCargo(player, false)
	EconomyService.breakStreak(player)
	Analytics.cancelled(player)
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
		RaidService.stop(player, "escaped") -- made it to the door with raiders still chasing; they keep what they have already grabbed
	end
	session.active = nil -- cleared before paying: a job can never be rewarded twice
	local data = DataService.get(player)
	if not data then
		return
	end
	local job = active.job
	local timeLeft = (active.deadline or 0) - now()
	local multipliers = EventService.multipliers(RoadNetwork.LocationById[job.pickup].kind)
	if job.mapPay > 1 then
		table.insert(multipliers, 1, { label = `{MapConfig.at(RoadNetwork.LocationById[job.pickup].x).name} {job.mapPay}x`, factor = job.mapPay })
	end
	if EconomyService.hasPass(player, "CourierPlus") then
		table.insert(multipliers, { label = "Courier+", factor = 1 + MonetizationConfig.CourierPlusBonus })
	end
	if data.boostLeft > 0 then
		table.insert(multipliers, { label = "2x cash boost", factor = 2 })
	end
	if FriendService.any(player) then
		table.insert(multipliers, { label = "Driving with friends", factor = EventConfig.FriendBonus })
	end
	if job.regularDay and job.regularDay > data.book.regular then
		data.book.regular = job.regularDay -- before paying: one tip a day
		table.insert(multipliers, { label = "Regular's tip", factor = BookConfig.RegularTip })
	end
	local fragile = DeliveryConfig.Types[job.type].fragile
	local payout = JobGenerator.payout(job, {
		vehicle = vehicle.stats,
		timeLeft = timeLeft,
		streak = data.streak,
		raid = active.raid,
		stolen = active.stolen,
		multipliers = multipliers,
		integrity = if fragile then active.integrity else nil,
	})
	local xp = if payout.onTime then job.xp else job.xp // 2
	local best = data.bestDelivery > 0 and payout.total > data.bestDelivery
	data.bestDelivery = math.max(data.bestDelivery, payout.total)
	EconomyService.rewardDelivery(player, payout.total, xp, payout.onTime)
	Analytics.delivery(player, 3, job.type)
	VehicleService.setCargo(player, false)
	Network.send(player, "Completed", { job = job, payout = payout, xp = xp, streak = data.streak, timeLeft = timeLeft, best = best })

	local stats: { [string]: number } = { deliveries = 1, cash = payout.total, distance = job.distance, [job.type] = 1 }
	if payout.onTime then
		stats.onTime = 1
	end
	if fragile and active.integrity >= 1 then
		stats.perfectFragile = 1
	end
	for stat, amount in stats do
		QuestService.progress(player, stat, amount)
	end
	for _, listener in completedListeners do
		local ok, message = pcall(listener, player, { job = job, payout = payout, xp = xp })
		if not ok then
			warn("[Delivery] listener failed:", message)
		end
	end
	pushActive(player, session)
	newOffers(player, session)
end

local function startRaid(player: Player, session: Session, active: Active)
	RaidService.maybeStart(player, active.job.type, function(outcome, stolen)
		if session.active ~= active then
			return
		end
		active.raid, active.stolen = outcome, stolen
		local cleanedOut = stolen >= EventConfig.Raid.Bites[#EventConfig.Raid.Bites]
		if not cleanedOut then -- getting away with some of the load still counts as shaking them off
			local data = DataService.get(player)
			if data then
				data.raidsEscaped += 1
			end
			QuestService.progress(player, "raidsEscaped", 1)
			EconomyService.pushProfile(player)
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
			local inside = (Vector2.new(p.X, p.Z) - Vector2.new(target.X, target.Z)).Magnitude <= DeliveryConfig.ZoneRadius
				and math.abs(p.Y) < 25
				and Vector3.new(v.X, 0, v.Z).Magnitude <= DeliveryConfig.RollSpeed
				and vehicle.seat.Occupant ~= nil
				and plausible(player, active, target)

			if active.stage == "ToDropoff" and DeliveryConfig.Types[active.job.type].fragile then
				checkDamage(player, session, active, vehicle, v.Magnitude, dt)
			end
			local before = active.dwell
			active.dwell = if inside then active.dwell + dt else math.max(0, active.dwell - dt * DeliveryConfig.DwellDrain)
			if active.dwell >= DeliveryConfig.DwellTime then
				if active.stage == "ToPickup" then
					active.stage = "ToDropoff"
					active.legStart, active.legFrom, active.dwell = now(), target, 0
					active.deadline = now() + active.job.timeLimit
					VehicleService.setCargo(player, true)
					Analytics.delivery(player, 2, active.job.type)
					pushActive(player, session)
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

function DeliveryService.isBusy(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.active ~= nil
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
