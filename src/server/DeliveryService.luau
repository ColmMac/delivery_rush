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
local RoutePlan = require(Shared.RoutePlan)
local TutorialConfig = require(Shared.TutorialConfig)
local VehicleStats = require(Shared.VehicleStats)

local Analytics = require(script.Parent.Analytics)
local BreakdownService = require(script.Parent.BreakdownService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local FriendService = require(script.Parent.FriendService)
local JobGenerator = require(script.Parent.JobGenerator)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local RaidService = require(script.Parent.RaidService)
local Treat = require(script.Parent.Treat)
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
	lastAt: Vector3?,
	hitAt: number, -- when the parcel last took a knock
	pausedAt: number?, -- the clock is waiting while the player helps somebody, or is in a race
	heldAt: Vector3?, -- where the race took them from
	stranded: boolean?, -- somebody was still waiting for help when it did
	raid: string?, -- "escaped"
}
type Session = { offers: { JobGenerator.Job }, refreshAt: number, active: Active? }

local DeliveryService = {}
DeliveryService.forceNext = nil :: string? -- set by DevTools and the tests: "raid", "rush", "breakdown" or "none"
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
				pausedAt = active.pausedAt,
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

-- One more offer, of a chosen kind (DevTools and the tests)
function DeliveryService.offer(player: Player, kind: string)
	local session, p = sessions[player], position(player)
	if session and not session.active then
		table.insert(session.offers, 1, JobGenerator.create(rng, p.X, p.Z, EconomyService.level(player), 1, kind, {}, {}))
		pushOffers(player, session)
	end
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
	if Moments.racing(player) then
		return false, "Finish the race first"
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
				hitAt = 0,
				raid = nil,
			}
			local data = DataService.get(player)
			if data and data.deliveries == 0 then
				job.timeLimit *= TutorialConfig.FirstJobTime
			end
			session.offers = {} -- each offer can be used once
			pushOffers(player, session)
			pushActive(player, session)
			Analytics.accepted(player, job.type)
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
	BreakdownService.stop(player)
	Moments.finish(player, "Rush")
	VehicleService.setCargo(player, nil)
	EconomyService.breakStreak(player)
	Analytics.lost(player, "Cancelled a job")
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
		RaidService.stop(player, "escaped") -- made it to the door with raiders still chasing; that counts
	end
	BreakdownService.stop(player)
	Moments.finish(player, "Rush")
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
	if Treat.active() then -- a player's own boost waits meanwhile (QuestService.tick), so it is never wasted
		table.insert(multipliers, { label = "Town treat", factor = 2 })
	elseif data.boostLeft > 0 then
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
		payBonus = EconomyService.payBonus(player, vehicle.stats.id),
		timeLeft = timeLeft,
		streak = data.streak,
		raid = active.raid,
		mapPay = job.mapPay,
		mapName = MapConfig.at(RoadNetwork.LocationById[job.pickup].x).name,
		multipliers = multipliers,
		integrity = if fragile then active.integrity else nil,
	})
	local xp = if payout.onTime then job.xp else job.xp // 2
	local best = data.bestDelivery > 0 and payout.total > data.bestDelivery
	data.bestDelivery = math.max(data.bestDelivery, payout.total)
	EconomyService.rewardDelivery(player, payout.total, xp, payout.onTime)
	Analytics.delivered(player, payout.onTime, job.rush == true)
	VehicleService.setCargo(player, nil)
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

-- The parcel is gone, stolen or broken: no pay, and the streak goes with it. Nothing else is taken. Returns the streak there was.
local function lose(player: Player, session: Session, why: string): number
	local data = DataService.get(player)
	local streak = if data then data.streak else 0
	session.active = nil
	VehicleService.setCargo(player, nil)
	EconomyService.breakStreak(player)
	Analytics.lost(player, why)
	pushActive(player, session)
	newOffers(player, session)
	return streak
end

-- Sends the parcel somewhere else, about `goal` seconds away for this player's car, to `most` doors at most. Further away pays more.
local function reroute(player: Player, active: Active, vehicle: VehicleService.Vehicle, goal: number, most: number?): number?
	local data, job = DataService.get(player), active.job
	local stats = VehicleStats.effective(vehicle.stats.id, data and data.upgrades[vehicle.stats.id])
	local plan = RoutePlan.find(rng, job.pickup, stats, goal, most)
	if not plan then
		return nil
	end
	local further = math.max(0, plan.distance - job.distance)
	local bonus = 1 + DeliveryConfig.LevelPayBonus * (EconomyService.level(player) - 1)
	job.dropoffs, job.distance = plan.stops, math.floor(plan.distance)
	job.payment += math.floor(further * DeliveryConfig.Types[job.type].payPerStud * bonus / 5 + 0.5) * 5
	return plan.seconds
end

-- Raiders are on their way. The drop-off moves across town, so there is a chase worth the name.
-- A player's first chase is about a single parcel: with several on the roof it waits for another delivery.
local function startRaid(player: Player, session: Session, active: Active, vehicle: VehicleService.Vehicle): boolean
	if #active.job.dropoffs > 1 and RaidService.isFirst(player) then
		return false
	end
	local data = DataService.get(player)
	local first = RaidService.send(player, function(outcome, grabbed)
		if session.active ~= active then
			return
		elseif outcome == "stolen" then
			Network.send(player, "Stolen", { grabbed = grabbed == true, streak = lose(player, session, "Parcel stolen") }) -- UI/Stolen
			return
		end
		active.raid = outcome
		if data then
			data.raidsEscaped += 1
		end
		QuestService.progress(player, "raidsEscaped", 1)
		EconomyService.pushProfile(player)
		pushActive(player, session)
	end)
	local config, job = EventConfig.Raid, active.job
	local stats = VehicleStats.effective(vehicle.stats.id, data and data.upgrades[vehicle.stats.id])
	local goal = if first then config.FirstDrive else config.Drive
	local seconds = RoutePlan.trip(job.pickup, job.dropoffs, stats)
	if seconds < goal * 0.85 then
		seconds = reroute(player, active, vehicle, goal, if first then 1 else nil) or seconds
		Network.send(
			player,
			"Notice",
			{ icon = "raider", title = "Raiders know the address!", body = "New drop-off across town. Shake them off!", tone = "warn" }
		)
	end
	job.timeLimit = math.max(job.timeLimit, math.ceil(seconds * config.TimeSlack + config.TimeExtra))
	return true
end

-- The customer calls: this one has to be there within the minute
local function startRush(player: Player, _session: Session, active: Active, vehicle: VehicleService.Vehicle): boolean
	local config, job = EventConfig.NextMinute, active.job
	if not reroute(player, active, vehicle, config.Drive) then
		return false
	end
	job.rush, job.timeLimit = true, config.Time
	Moments.begin(player, "Rush")
	Network.send(player, "Moment", {
		title = "Next minute delivery!",
		body = `{if #job.dropoffs > 1 then (if #job.dropoffs == 2 then "Reach both doors" else `Reach all {#job.dropoffs} doors`) else "Get there"} in {config.Time} seconds for {config.Pay}x pay`,
		icon = "express",
		endsAt = now() + config.Time,
	})
	return true
end

-- Somebody is stranded beside the way; the delivery clock waits while the player helps
-- `from`: where the player is, if that is not the pickup. `near`: just ahead of there (test commands)
local function startBreakdown(player: Player, session: Session, active: Active, _vehicle: VehicleService.Vehicle?, from: Vector3?, near: boolean?): boolean
	local start = if from then { x = from.X, z = from.Z } else RoadNetwork.LocationById[active.job.pickup]
	return BreakdownService.begin(player, start, active.job.dropoffs[active.stop], function(at)
		if session.active ~= active then
			return
		end
		if at then
			active.pausedAt = at
		elseif active.pausedAt then
			local waited = math.min(now() - active.pausedAt, EventConfig.Breakdown.MostPaused)
			active.deadline = (active.deadline or now()) + waited
			active.pausedAt = nil
		end
		pushActive(player, session)
	end, near, EventConfig.Breakdown.Always[active.job.type])
end

type Start = (Player, Session, Active, VehicleService.Vehicle) -> boolean
local STARTS: { [string]: Start } = { raid = startRaid, rush = startRush, breakdown = startBreakdown }

-- What is due, by weight, followed by the others in case there is no room for it on this trip
function DeliveryService.drawEvents(): { string }
	local weights = table.clone(EventConfig.Personal.Weights) :: { [string]: number }
	local order: { string } = {}
	while next(weights) do
		local total = 0
		for _, weight in weights do
			total += weight
		end
		local roll, pick = rng:NextNumber() * total, nil :: string?
		for kind, weight in weights do
			pick = kind
			roll -= weight
			if roll <= 0 then
				break
			end
		end
		table.insert(order, pick :: string)
		weights[pick :: string] = nil
	end
	return order
end

--[[
	What happens on the way, decided when the parcel is loaded. Something does every few deliveries (EventConfig.Personal),
	whatever kind they are. Secure cargo is always chased, and that counts as the one. A long haul always meets somebody
	who has broken down, which comes on top: what was due waits for the next delivery. So it does behind a regular's own
	order, which goes to their own door in peace, and a fragile parcel, which is exciting enough.
]]
local function surprise(player: Player, session: Session, active: Active, vehicle: VehicleService.Vehicle)
	local job, data = active.job, DataService.get(player)
	local forced = DeliveryService.forceNext
	DeliveryService.forceNext = nil
	if not data then
		return
	end
	data.eventIn = math.max(0, data.eventIn - 1)
	local kinds: { string } = {}
	if forced then
		kinds = { forced }
	elseif EventConfig.Breakdown.Always[job.type] then
		startBreakdown(player, session, active, vehicle)
		return
	elseif job.regularDay or DeliveryConfig.Types[job.type].fragile then
		return
	elseif EventConfig.Raid.Always[job.type] or RaidService.firstDue(player) then
		kinds = { "raid" }
	elseif data.eventIn == 0 then
		kinds = DeliveryService.drawEvents()
	end
	for _, kind in kinds do
		local start = STARTS[kind]
		if start and start(player, session, active, vehicle) then
			data.eventIn = rng:NextInteger(EventConfig.Personal.Every[1], EventConfig.Personal.Every[2])
			return
		end
	end
end

-- A crash: the first breaks half of the parcel, the second the rest
local function crack(player: Player, session: Session, active: Active)
	active.hitAt = now()
	active.integrity -= DeliveryConfig.CrashDamage
	if active.integrity < 0.01 then
		local streak = lose(player, session, "Parcel smashed")
		Network.send(player, "Notice", {
			icon = "fragile",
			title = "Smashed! Delivery lost",
			body = if streak > 1 then `No pay, and your streak of {streak} is gone` else "No pay for this one. Pick another job",
			tone = "bad",
			sound = "Late",
		})
		return
	end
	pushActive(player, session)
	Network.send(player, "Notice", {
		icon = "fragile",
		title = `Crack! -{math.floor(DeliveryConfig.CrashDamage * 100 + 0.5)}% pay`,
		body = "One more crash and you lose it, and your streak",
		tone = "bad",
		sound = "Late",
	})
end

--[[
	The player ran into traffic or a parked car. Only their own client has those cars (World/Impacts), so it has to say so;
	lying about it can only cost them their parcel.
]]
local function cargoHit(player: Player, closing: unknown): (boolean, string?)
	local session, vehicle = sessions[player], VehicleService.get(player)
	local active = session and session.active
	if type(closing) ~= "number" or not (closing > DeliveryConfig.CarCrash) or not session or not active or not vehicle then
		return false
	elseif
		active.stage ~= "ToDropoff"
		or not DeliveryConfig.Types[active.job.type].fragile
		or vehicle.chassis.Anchored
		or Moments.held(player)
		or Moments.racing(player)
		or now() - active.hitAt < DeliveryConfig.CrashPause
	then
		return false
	end
	crack(player, session, active)
	return true
end

-- Sudden stops that the brakes cannot explain are crashes into something solid
local function checkCrash(player: Player, session: Session, active: Active, vehicle: VehicleService.Vehicle, speed: number, dt: number)
	local at = vehicle.chassis.Position
	local moved = (at - (active.lastAt or at)).Magnitude > active.lastSpeed * dt * 3 + 20 -- put back on the road, not crashed
	active.lastAt = at
	if vehicle.chassis.Anchored or moved or Moments.held(player) then
		active.lastSpeed = 0
		return
	end
	local lost = active.lastSpeed - speed - vehicle.stats.brake * 1.6 * dt
	active.lastSpeed = speed
	if lost <= DeliveryConfig.CrashThreshold or now() - active.hitAt < DeliveryConfig.CrashPause then
		return
	end
	crack(player, session, active)
end

-- Has enough time passed for this leg to be physically possible?
local function plausible(player: Player, active: Active, target: Vector3): boolean
	local _, top = EconomyService.garageStats(player)
	local straight = (Vector3.new(target.X, 0, target.Z) - Vector3.new(active.legFrom.X, 0, active.legFrom.Z)).Magnitude
	local minimum = math.max(0, straight - DeliveryConfig.ZoneRadius * 2) / (top * DeliveryConfig.MaxSpeedTolerance)
	return now() - active.legStart >= minimum
end

local function turn(player: Player, session: Session, dt: number)
	local active = session.active
	local vehicle = active and VehicleService.get(player)
	if active and vehicle and not Moments.racing(player) then
		local location = RoadNetwork.LocationById[targetId(active)]
		local target = Vector3.new(location.x, 0, location.z)
		local p, v = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity
		local inside = (Vector2.new(p.X, p.Z) - Vector2.new(target.X, target.Z)).Magnitude <= DeliveryConfig.ZoneRadius
			and math.abs(p.Y) < 25
			and Vector3.new(v.X, 0, v.Z).Magnitude <= DeliveryConfig.RollSpeed
			and vehicle.seat.Occupant ~= nil
			and plausible(player, active, target)

		if active.stage == "ToDropoff" and DeliveryConfig.Types[active.job.type].fragile then
			checkCrash(player, session, active, vehicle, v.Magnitude, dt)
			if session.active ~= active then
				return
			end
		end
		if BreakdownService.isHelping(player) then
			return
		end
		local before = active.dwell
		active.dwell = if inside then active.dwell + dt else math.max(0, active.dwell - dt * DeliveryConfig.DwellDrain)
		if active.dwell >= DeliveryConfig.DwellTime then
			if active.stage == "ToPickup" then
				active.stage = "ToDropoff"
				active.legStart, active.legFrom, active.dwell = now(), target, 0
				surprise(player, session, active, vehicle) -- may change where it goes and how long there is
				active.deadline = now() + active.job.timeLimit
				VehicleService.setCargo(player, active.job.type, #active.job.dropoffs)
				Analytics.collected(player)
				pushActive(player, session)
			elseif active.stop < #active.job.dropoffs then
				active.stop += 1
				VehicleService.setCargo(player, active.job.type, #active.job.dropoffs - active.stop + 1)
				active.legStart, active.legFrom, active.dwell = now(), target, 0
				pushActive(player, session)
			else
				complete(player, session, active, vehicle)
			end
		elseif (before > 0) ~= (active.dwell > 0) then
			pushActive(player, session) -- start / stop the loading ring on the client
			if active.dwell > 0 and (active.stage == "ToPickup" or active.stop == #active.job.dropoffs) then
				Analytics.stopped(player, active.stage == "ToPickup")
			end
		end
	end
end

-- Each player takes a turn of their own, so an error in one is reported and never holds up the rest
function DeliveryService.step(dt: number)
	for player, session in sessions do
		task.spawn(turn, player, session, dt)
	end
end

-- For DevTools: straight onto the road with a parcel already loaded, and with `breakdown` somebody stranded just ahead
function DeliveryService.test(player: Player, kind: string, breakdown: boolean): boolean
	local session = sessions[player]
	if not session or not VehicleService.get(player) or Moments.racing(player) then
		return false
	end
	if session.active then
		DeliveryService.cancel(player)
	end
	for _ = 1, 20 do -- a trip may have no straight piece of road to break down on
		local p = position(player)
		local job = JobGenerator.create(rng, p.X, p.Z, EconomyService.level(player), 1, kind, {}, {})
		local active: Active = {
			job = job,
			stage = "ToDropoff",
			legStart = now(),
			legFrom = p,
			deadline = now() + job.timeLimit,
			dwell = 0,
			stop = 1,
			integrity = 1,
			lastSpeed = 0,
			hitAt = 0,
			raid = nil,
		}
		session.active = active
		if not breakdown or startBreakdown(player, session, active, nil, p, true) then
			session.offers = {}
			VehicleService.setCargo(player, kind, #job.dropoffs)
			pushOffers(player, session)
			pushActive(player, session)
			return true
		end
	end
	session.active = nil
	newOffers(player, session)
	pushActive(player, session)
	return false
end

function DeliveryService.isBusy(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.active ~= nil
end

function DeliveryService.carriesFragile(player: Player): boolean
	local session = sessions[player]
	local active = session and session.active
	return active ~= nil and active.stage == "ToDropoff" and DeliveryConfig.Types[active.job.type].fragile == true
end

-- Gives back time that was not the player's to lose
function DeliveryService.forgive(player: Player, seconds: number)
	local session = sessions[player]
	local active = session and session.active
	if active and active.deadline then
		active.deadline += seconds
		pushActive(player, session)
	end
end

--[[
	The clock waits while the player is away at the speedway (RaceService). Back again they get that time back, and what a
	longer way from where they are now costs them. If somebody was waiting for help on the way (`stranded`), somebody is again.
]]
function DeliveryService.hold(player: Player, on: boolean, stranded: boolean?)
	local session = sessions[player]
	local active = session and session.active
	if not session or not active then
		return
	end
	if on then
		active.pausedAt, active.heldAt, active.stranded = active.pausedAt or now(), position(player), stranded
	elseif active.pausedAt then
		if active.deadline then
			local p, goal = position(player), RoadNetwork.LocationById[targetId(active)]
			local from = active.heldAt or p
			local further = RoadNetwork.distance(p.X, p.Z, goal.x, goal.z) - RoadNetwork.distance(from.X, from.Z, goal.x, goal.z)
			local vehicle = VehicleService.get(player)
			local pace = (if vehicle then vehicle.stats.topSpeed else 80) * 0.5
			active.deadline += now() - active.pausedAt + 4 + math.max(0, further) / pace
		end
		active.pausedAt, active.heldAt, active.lastAt, active.lastSpeed, active.dwell = nil, nil, nil, 0, 0
		if active.stranded then
			active.stranded = nil
			startBreakdown(player, session, active, nil, position(player))
		end
	end
	pushActive(player, session)
end

-- How a delivery was going when the player left the game
local function clock(player: Player): string?
	local session = sessions[player]
	local active = session and session.active
	if not active or not active.deadline then
		return nil
	end
	local left = active.deadline - now()
	return if left < 0 then "Already late" elseif left < 30 then "Under 30 seconds left" else "Plenty of time"
end

function DeliveryService.start()
	for _, doing in { "Delivering", "On a next minute delivery", "Near a breakdown" } do
		Analytics.describe(doing, clock)
	end
	Network.handle("AcceptJob", 0.3, DeliveryService.accept)
	Network.handle("CargoHit", 0.3, cargoHit)
	Network.handle("CancelJob", 1, DeliveryService.cancel)
	Network.handle("RefreshJobs", 1, DeliveryService.refresh)
	VehicleService.onSpawned(function(player)
		local session = sessions[player]
		local active = session and session.active
		if active and active.stage == "ToDropoff" then
			VehicleService.setCargo(player, active.job.type, #active.job.dropoffs - active.stop + 1)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			local passed = acc
			acc = 0
			DeliveryService.step(passed)
		end
	end)
end

return DeliveryService
