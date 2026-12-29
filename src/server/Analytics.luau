--!strict
--[[
	Shows where players leave, and what had just happened to them. What each funnel and event means, and which question
	it answers, is in docs/vault/Project/Analytics.md. The steps are in AnalyticsConfig.

	Three kinds of thing are sent:
	* Onboarding: a new player's first ten deliveries. Each step once per player, ever.
	* Funnels: something that happens again and again, from its start until well after it (`Run`).
	* Custom events: how it turned out. Five of them are sent when somebody leaves, and all their names begin with "Left".

	The rest of the game only says what happened. A player's own device says which screen is open and how smoothly the game
	runs (client/Track): it is checked against a list, and nothing but these charts depends on it.

	Roblox only records events from published servers. In Studio, set the workspace attribute
	FunnelLog to true to print them instead.
]]
local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.AnalyticsConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)
local TutorialConfig = require(Shared.TutorialConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleStats = require(Shared.VehicleStats)
local DataService = require(script.Parent.DataService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)

type Run = { name: string, id: string, step: number } -- one time through a funnel
type Moment = { what: string, at: number }
type Session = {
	joined: number,
	seated: boolean, -- has been in the car
	job: string, -- how far they are with a delivery
	jobAt: number,
	jobType: string,
	surprise: string, -- what happened on the way of this delivery
	screen: string?,
	page: string, -- of the garage
	trial: boolean, -- on a time trial
	doing: string, -- as last seen, and since when
	since: number,
	runs: { [string]: Run }, -- the latest of each funnel
	due: { { run: Run, at: number, label: string } }, -- steps that only take time
	awaiting: { { run: Run, on: string, label: string } }, -- steps that come with the next "Accepted" or "Delivered"
	trail: { Moment }, -- the last two things that happened, the latest first
	setback: Moment?,
	setbacks: { [string]: number }, -- when each kind last happened
	offer: { item: string, from: string, run: Run }?, -- the last price they tapped
	afford: string,
	fps: number?,
	ping: number?,
	idle: number,
	said: number, -- how much their device may still say, see `heard`
	saidAt: number,
}

local Analytics = {}
Analytics.closing = false -- the server is shutting down, so nobody is leaving of their own accord
local STEPS = Config.Onboarding
local BLAME = 180 -- seconds after something went wrong in which it may be why somebody left
local IDLE = 120 -- seconds without touching anything
local SHOPS = { Shop = true, Season = true, Gifts = true, Personal = true } -- one visit, however often they go between these
local ROUTINE = { Intro = true, Jobs = true, Results = true, Repair = true } -- closing one says nothing about why somebody left
local INDEX: { [string]: number } = {}
for i, name in STEPS do
	INDEX[name] = i
end
local STEP: { [string]: { [string]: number } } = {}
for name, steps in Config.Funnels do
	STEP[name] = {}
	for i, label in steps do
		STEP[name][label] = i
	end
end

local sessions: { [Player]: Session } = {}
local arriving: { [Player]: number } = {} -- their save is still loading
local describers: { [string]: (Player) -> string? } = {}

-- Sending -------------------------------------------------------------------------------------------
local function fields(list: { string? }, count: number): { [string]: string }
	local K = Enum.AnalyticsCustomFieldKeys
	local keys = { K.CustomField01, K.CustomField02, K.CustomField03 }
	local out = {}
	for i = 1, count do
		local value = list[i]
		if value and value ~= "" then
			out[keys[i].Name] = value
		end
	end
	return out
end

-- Roblox takes 120 requests a minute from a server, and 20 more for each player on it
local minute, sent = 0, 0
local function room(share: number): boolean
	local now = os.clock() // 60
	if now ~= minute then
		minute, sent = now, 0
	end
	return sent < (120 + 20 * #Players:GetPlayers()) * share
end

-- Analytics must never break the game, so every call is contained. The last tenth of the minute is kept for `last` words.
local function log(describe: string, send: () -> (), last: boolean?)
	if RunService:IsStudio() then
		if Workspace:GetAttribute("FunnelLog") then
			print("[Funnel]", describe)
		end
		return
	end
	if not room(if last then 1 else 0.9) then
		return
	end
	sent += 1
	task.spawn(function()
		local ok, message = pcall(send)
		if not ok then
			warn("[Analytics]", message)
		end
	end)
end

local function event(player: Player, name: string, value: number, a: string?, b: string?, c: string?, last: boolean?)
	log(`{player.Name} {name} {value} | {a or ""} | {b or ""} | {c or ""}`, function()
		AnalyticsService:LogCustomEvent(player, name, value, fields({ a, b, c }, 3))
	end, last)
end

-- Bands -----------------------------------------------------------------------------------------------
local function deliveries(player: Player): string
	local data = DataService.get(player)
	local n = if data then data.deliveries else 0
	return `Deliveries - {if n >= 25 then "25+" elseif n >= 10 then "10-24" elseif n >= 3 then "3-9" else tostring(n)}`
end

-- What they could pay for as they walked into the garage
local function afford(data: DataService.SaveData): string
	for _, stats in VehicleConfig.List do
		if not stats.pass and not data.owned[stats.id] and data.cash >= stats.price then
			return "Can afford - A car"
		end
	end
	local levels = data.upgrades[data.equipped] or {}
	for _, part in VehicleStats.UpgradeOrder do
		local level = levels[part] or 0
		if level < VehicleStats.MaxUpgrade and data.cash >= VehicleStats.upgradeCost(data.equipped, level + 1) then
			return "Can afford - A part"
		end
	end
	return "Can afford - Nothing"
end

-- Funnels -----------------------------------------------------------------------------------------------
-- Only ever forwards. The details count at the first step only: that is all Roblox looks at.
local function reach(player: Player, run: Run, label: string, a: string?, b: string?, c: string?)
	local step = STEP[run.name][label]
	if step <= run.step then
		return
	end
	run.step = step
	log(`{player.Name} {run.name} {step} {label} | {a or ""} | {b or ""} | {c or ""}`, function()
		AnalyticsService:LogFunnelStepEvent(player, run.name, run.id, step, label, fields({ a, b, c }, 3))
	end)
end

local function begin(player: Player, session: Session, name: string, a: string?, b: string?, c: string?): Run
	local run: Run = { name = name, id = HttpService:GenerateGUID(false), step = 0 }
	session.runs[name] = run
	reach(player, run, Config.Funnels[name][1], a, b, c)
	return run
end

local function later(session: Session, run: Run, seconds: number, label: string)
	table.insert(session.due, { run = run, at = os.clock() + seconds, label = label })
end

local function await(session: Session, run: Run, on: string, label: string)
	if #session.awaiting >= 40 then -- hours of races without a single delivery
		table.remove(session.awaiting, 1)
	end
	table.insert(session.awaiting, { run = run, on = on, label = label })
end

local function arrived(player: Player, session: Session, on: string)
	for i = #session.awaiting, 1, -1 do
		local wait = session.awaiting[i]
		if wait.on == on then
			table.remove(session.awaiting, i)
			-- "a minute later" has to be true first, or this would fill it in for somebody who leaves in ten seconds
			local at = nil
			for _, step in session.due do
				if step.run == wait.run and STEP[wait.run.name][step.label] > wait.run.step then
					at = math.max(at or 0, step.at)
				end
			end
			if at then
				table.insert(session.due, { run = wait.run, at = at, label = wait.label })
			else
				reach(player, wait.run, wait.label)
			end
		end
	end
end

-- What happened ------------------------------------------------------------------------------------------
local function did(session: Session, what: string)
	table.insert(session.trail, 1, { what = what, at = os.clock() })
	session.trail[3] = nil
end

-- For the rest of the game: something worth knowing if they leave soon after it
function Analytics.did(player: Player, what: string)
	local session = sessions[player]
	if session then
		did(session, what)
	end
end

-- Something went wrong for the player. Do they stay?
function Analytics.setback(player: Player, what: string)
	local session = sessions[player]
	if not session then
		return
	end
	local now = os.clock()
	did(session, what)
	session.setback = { what = what, at = now }
	local before = session.setbacks[what]
	session.setbacks[what] = now
	if before and now - before < 60 then
		return -- the same again within the minute is one bad patch
	end
	local run = begin(player, session, "Setback", `What - {what}`, deliveries(player))
	later(session, run, 15, "15 seconds later")
	later(session, run, 60, "1 minute later")
	later(session, run, 180, "3 minutes later")
	await(session, run, "Delivered", "Delivered a parcel")
end

-- How it turned out. Keep them rare, and the details few: Roblox allows 100 names and 8,000 combinations.
local TELLING = { Travelled = "Went to another map", MapUnlocked = "Unlocked a map", Lap = "Finished a time trial" }
function Analytics.custom(player: Player, name: string, value: number, a: string?, b: string?, c: string?)
	event(player, name, value, a, b, c)
	if TELLING[name] then
		Analytics.did(player, TELLING[name])
	end
end

-- What a player is doing, the most telling thing first
local function doing(player: Player, session: Session): string
	local screen, moment = session.screen, Moments.current(player)
	if screen == "Intro" then
		return Config.Screens.Intro
	elseif not session.seated then
		return "Waiting for the car"
	elseif Moments.racing(player) then
		return "In a race"
	elseif screen == "Repair" then
		return Config.Screens.Repair
	elseif moment == "Raid" then
		return "Chased by raiders"
	elseif screen then
		return Config.Screens[screen]
	elseif Moments.held(player) then
		return "Lifted by a saucer"
	elseif moment == "Rush" then
		return "On a next minute delivery"
	elseif moment == "Breakdown" then
		return "Near a breakdown"
	elseif session.trial then
		return "On a time trial"
	end
	return session.job
end

-- How that was going, in a few words. Whoever knows says so: `doing` is one of the answers above.
function Analytics.describe(what: string, callback: (Player) -> string?)
	describers[what] = callback
end

local function going(player: Player, session: Session, what: string): string
	if session.screen == "Garage" and what == Config.Screens.Garage then
		return `{Config.GaragePages[session.page]}, {session.afford:gsub("Can afford %- ", "can afford "):lower()}`
	elseif what == Config.Screens.Shop then
		local run = session.runs.Shop
		return if run and run.step >= 4 then "Bought something" elseif run and run.step >= 3 then "Tapped a price" else "Only looked"
	end
	local ask = describers[what]
	local ok, answer = pcall(function()
		return if ask then ask(player) else nil
	end)
	return if ok and answer then answer else "-"
end

-- Onboarding ----------------------------------------------------------------------------------------------
--[[
	Each step counts once per player, ever. Roblox fills in any step that is skipped over, which would hide the very
	drop-off we are looking for, so a step is only reported once all earlier ones are done.
]]
function Analytics.reached(player: Player, name: string)
	local data = DataService.get(player)
	if not data then
		return
	end
	data.funnelSeen = bit32.bor(data.funnelSeen, bit32.lshift(1, INDEX[name] - 1))
	while data.funnel < #STEPS and bit32.btest(data.funnelSeen, bit32.lshift(1, data.funnel)) do
		data.funnel += 1
		local step = data.funnel
		log(`{player.Name} onboarding {step} {STEPS[step]}`, function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, step, STEPS[step])
		end)
	end
end

function Analytics.hasReached(player: Player, name: string): boolean
	local data = DataService.get(player)
	return data ~= nil and bit32.btest(data.funnelSeen, bit32.lshift(1, INDEX[name] - 1))
end

function Analytics.drove(player: Player)
	local session = sessions[player]
	if session then
		session.seated = true
	end
	Analytics.reached(player, "Finished intro") -- in case the client's message was lost
	Analytics.reached(player, "Got in the car")
end

-- Deliveries ------------------------------------------------------------------------------------------------
function Analytics.accepted(player: Player, jobType: string)
	local session, data = sessions[player], DataService.get(player)
	if not session or not data then
		return
	end
	arrived(player, session, "Accepted")
	begin(player, session, "Delivery", `Job - {jobType}`, deliveries(player), `Map - {data.map}`)
	session.job, session.jobAt, session.jobType, session.surprise = "Heading to a pickup", os.clock(), jobType, "Nothing"
	Analytics.reached(player, "Accepted a job")
	if data.deliveries == 1 then
		Analytics.reached(player, "Accepted a second job")
	end
end

-- In the ring, and slow enough to load
function Analytics.stopped(player: Player, atPickup: boolean)
	local session = sessions[player]
	local run = session and session.runs.Delivery
	if run then
		reach(player, run, if atPickup then "Stopped at the pickup" else "Stopped at the last door")
	end
end

function Analytics.collected(player: Player)
	local session, data = sessions[player], DataService.get(player)
	local run = session and session.runs.Delivery
	if not session or not data or not run then
		return
	end
	reach(player, run, "Collected the parcel")
	session.job = "Delivering"
	session.surprise = Moments.current(player) or "Nothing"
	Analytics.reached(player, "Drove off") -- in case the client's message was lost
	Analytics.reached(player, "Collected a parcel")
	if data.deliveries == 1 then
		Analytics.reached(player, "Collected a second parcel")
	end
end

local function jobOver(player: Player, session: Session, how: string)
	session.job = "Between jobs"
	event(player, "JobOver", math.floor(os.clock() - session.jobAt), `How - {how}`, `Job - {session.jobType}`, `On the way - {session.surprise}`)
end

function Analytics.delivered(player: Player, onTime: boolean, rush: boolean)
	local session, data = sessions[player], DataService.get(player)
	local run = session and session.runs.Delivery
	if not session or not data or not run then
		return
	end
	reach(player, run, "Delivered")
	await(session, run, "Accepted", "Accepted the next job")
	jobOver(player, session, if onTime then "On time" else "Late")
	arrived(player, session, "Delivered") -- before a setback of this very delivery begins to wait for the next one
	if onTime then
		did(session, "Delivered on time")
	else
		Analytics.setback(player, if rush then "Missed a next minute delivery" else "Delivered late")
	end
	local name = Config.ByDeliveries[data.deliveries]
	if name then
		Analytics.reached(player, name)
	end
end

-- No parcel, no pay: "Cancelled a job", "Parcel stolen" or "Parcel smashed"
function Analytics.lost(player: Player, why: string)
	local session = sessions[player]
	if session then
		jobOver(
			player,
			session,
			if why == "Cancelled a job" then (if session.job == "Delivering" then "Cancelled with the parcel" else "Cancelled before the pickup") else why
		)
		Analytics.setback(player, why)
	end
end

-- Raiders -----------------------------------------------------------------------------------------------------
function Analytics.raid(player: Player, first: boolean, warning: number)
	local session, data = sessions[player], DataService.get(player)
	if not session or not data then
		return
	end
	local run = begin(
		player,
		session,
		"Raid",
		if first then "Chase - The first" else "Chase - A later one",
		deliveries(player),
		`Car - Tier {VehicleConfig.ById[data.equipped].tier}`
	)
	later(session, run, warning, "Chase began")
	later(session, run, warning + 20, "20 seconds in")
	later(session, run, warning + 40, "40 seconds in")
end

-- how: "Escaped", "Blew them all up", "Shot to pieces", "Grabbed" or "Called off"
function Analytics.raidOver(player: Player, how: string, first: boolean, seconds: number)
	local session = sessions[player]
	local run = session and session.runs.Raid
	if not session or not run then
		return
	end
	reach(player, run, "Chase over")
	later(session, run, 60, "Still here a minute later")
	await(session, run, "Delivered", "Delivered a parcel")
	event(player, "RaidOver", math.floor(math.max(0, seconds)), `How - {how}`, if first then "Chase - The first" else "Chase - A later one", deliveries(player))
	if how == "Escaped" or how == "Blew them all up" then
		did(session, if how == "Escaped" then "Escaped raiders" else "Blew up all the raiders")
	end
end

-- Breakdowns ----------------------------------------------------------------------------------------------------
function Analytics.breakdown(player: Player, label: string)
	local session = sessions[player]
	if not session then
		return
	end
	if label == "Breakdown on the way" then
		begin(player, session, "Breakdown", deliveries(player))
		return
	end
	local run = session.runs.Breakdown
	if run then
		reach(player, run, label)
		if label == "All fixed" then
			await(session, run, "Delivered", "Delivered a parcel")
			did(session, "Fixed a breakdown")
		end
	end
end

-- Races -----------------------------------------------------------------------------------------------------------
function Analytics.race(player: Player, label: string)
	local session = sessions[player]
	if not session then
		return
	end
	if label == "Invited" then
		begin(player, session, "Race", deliveries(player), `Doing - {doing(player, session)}`)
		return
	end
	local run = session.runs.Race or begin(player, session, "Race", deliveries(player))
	reach(player, run, label)
	if label == "Finished" then
		did(session, "Finished a race")
		await(session, run, "Delivered", "Delivered a parcel")
	end
end

-- On a time trial or not
function Analytics.trial(player: Player, on: boolean)
	local session = sessions[player]
	if session then
		session.trial = on
	end
end

-- Buying ----------------------------------------------------------------------------------------------------------
-- With cash. kind: "Car", "Part" or "Look"
function Analytics.bought(player: Player, kind: string, item: string, price: number)
	local session, data = sessions[player], DataService.get(player)
	if not session or not data then
		return
	end
	local run = session.runs.Garage
	if run and session.screen == "Garage" then
		reach(player, run, "Bought something")
		session.afford = afford(data)
	end
	event(player, "Bought", price, `Kind - {kind}`, `Item - {item}`, `From - {session.screen or "Elsewhere"}`)
	did(session, `Bought a {kind:lower()}`)
end

-- A Roblox purchase window has closed. `key` is in MonetizationConfig.
function Analytics.robux(player: Player, key: string, robux: number, paid: boolean)
	local session = sessions[player]
	if not session then
		return
	end
	local offer = session.offer
	local from = "Elsewhere"
	if offer and offer.item == key then
		from = offer.from
		if paid then
			reach(player, offer.run, "Bought it")
		end
		session.offer = nil
	end
	event(player, "RobuxOffer", robux, `Item - {key}`, if paid then "How - Bought" else "How - Closed", `From - {from}`)
	did(session, if paid then "Bought something for Robux" else "Closed a Robux offer")
end

-- The starter goals are always done in order, so one funnel per player shows where they stall
function Analytics.goal(player: Player, step: number, text: string)
	log(`{player.Name} Starter goals {step} {text}`, function()
		AnalyticsService:LogFunnelStepEvent(player, "Starter goals", `goals-{player.UserId}`, step, text, {})
	end)
end

-- What the player's own device says ----------------------------------------------------------------------------------
local function look(player: Player, session: Session, screen: string?, page: string)
	local before, data = session.screen, DataService.get(player)
	session.page = page
	if screen ~= before then
		session.screen = screen
		if before then
			local run = session.runs.Screens
			if run and not ROUTINE[before] then
				did(session, `Closed: {before}`)
			end
			if run then
				reach(player, run, "Closed it")
				later(session, run, 30, "Still here 30 seconds later")
				session.runs.Screens = nil
			end
		end
		-- the busiest funnel: with too little room it is left out whole, for half of one looks like somebody leaving
		if screen and screen ~= "Intro" and screen ~= "Repair" and room(0.6) then
			local run = begin(player, session, "Screens", `Screen - {screen}`, deliveries(player))
			later(session, run, 10, "10 seconds in")
			later(session, run, 30, "30 seconds in")
		end
		if screen == "Garage" and data then
			session.afford = afford(data)
			begin(player, session, "Garage", session.afford, deliveries(player))
		end
		if screen and SHOPS[screen] then
			if (screen == "Shop" or screen == "Season") and not session.runs.Shop then
				local run = begin(player, session, "Shop", `From - {screen}`, deliveries(player))
				later(session, run, 5, "Looked for 5 seconds")
			end
		else
			local run = session.runs.Shop
			session.runs.Shop = nil
			for i = #session.due, 1, -1 do -- they did not look for 5 seconds
				if session.due[i].run == run then
					table.remove(session.due, i)
				end
			end
		end
	end
	local garage = session.runs.Garage
	if screen == "Garage" and garage and page ~= "Home" then
		reach(player, garage, "Opened a section")
	end
end

local function tapped(player: Player, session: Session, key: string)
	local run = session.runs.Shop
	local from = session.screen or "Driving"
	if not run then -- offers are in other places too
		run = begin(player, session, "Shop", `From - {from}`, deliveries(player))
		session.runs.Shop = nil
	end
	reach(player, run :: Run, "Tapped a price")
	session.offer = { item = key, from = from, run = run :: Run }
end

local function number(value: unknown, most: number): number?
	return if type(value) == "number" and value >= 0 and value <= most then value else nil -- turns down NaN as well
end

local HEAR: { [string]: (Player, Session, unknown, unknown) -> () } = {
	Screen = function(player, session, screen, page)
		if screen == false then
			look(player, session, nil, "Home")
		elseif type(screen) == "string" and Config.Screens[screen] then
			look(player, session, screen, if type(page) == "string" and Config.GaragePages[page] then page else "Home")
		end
	end,
	Tried = function(player, session)
		if session.screen == "Garage" and session.runs.Garage then
			reach(player, session.runs.Garage, "Tried something")
		end
	end,
	Offer = function(player, session, key)
		if
			type(key) == "string" and (MonetizationConfig.ByKey[key] or MonetizationConfig.GiftFor[key:gsub("^Gift", "")] or key == MonetizationConfig.Club.key)
		then
			tapped(player, session, key)
		end
	end,
	Repaired = function(player)
		if Moments.current(player) == "Breakdown" then
			Analytics.breakdown(player, "First job done")
		end
	end,
	Pulse = function(player, session, fps, idle)
		session.fps, session.idle = number(fps, 1000) or session.fps, number(idle, 1e6) or 0
		session.ping = player:GetNetworkPing() * 1000
	end,
}

-- Five messages a second and no more than twenty at once: far beyond what an honest device sends
local function heard(player: Player, kind: unknown, a: unknown, b: unknown)
	local session = sessions[player]
	local hear = if type(kind) == "string" then HEAR[kind] else nil
	if not session or not hear then
		return
	end
	local now = os.clock()
	session.said = math.min(20, session.said + (now - session.saidAt) * 5)
	session.saidAt = now
	if session.said >= 1 then
		session.said -= 1
		hear(player, session, a, b)
	end
end

-- Coming and going ----------------------------------------------------------------------------------------------------
-- How long people stay away before they come back
local function returned(player: Player)
	local data, today = DataService.get(player), os.time() // 86400
	if not data or today <= data.lastDay then
		return
	end
	local away = today - data.lastDay
	if data.lastDay > 0 then
		local days = data.daysPlayed
		event(player, "Returned", away, `Days played - {if days <= 1 then "1" elseif days <= 3 then "2-3" elseif days <= 7 then "4-7" else "8+"}`)
	end
	data.lastDay = today
	data.daysPlayed += 1
end

-- Before their save has loaded
function Analytics.arriving(player: Player)
	arriving[player] = os.clock()
end

function Analytics.addPlayer(player: Player)
	local now = os.clock()
	arriving[player] = nil
	sessions[player] = {
		joined = now,
		seated = false,
		job = "No job yet",
		jobAt = now,
		jobType = "",
		surprise = "Nothing",
		screen = nil,
		page = "Home",
		trial = false,
		doing = "",
		since = now,
		runs = {},
		due = {},
		awaiting = {},
		trail = {},
		setback = nil,
		setbacks = {},
		offer = nil,
		afford = "Can afford - Nothing",
		fps = nil,
		ping = nil,
		idle = 0,
		said = 20,
		saidAt = now,
	}
	Analytics.reached(player, "Joined")
	returned(player)
end

local function band(value: number?, steps: { number }, unit: string): string
	if not value then
		return "Unknown"
	end
	local low = 0
	for _, step in steps do
		if value < step then
			return `{low}-{step}{unit}`
		end
		low = step
	end
	return `{low}+{unit}`
end

-- Call before the save is released and before the other services forget the player. `reason` is why, according to Roblox.
function Analytics.removePlayer(player: Player, reason: Enum.PlayerExitReason?)
	local session, now, waited = sessions[player], os.clock(), arriving[player]
	sessions[player], arriving[player] = nil, nil
	if waited then
		event(player, "LeftLoading", math.floor(now - waited), nil, nil, nil, true)
	end
	if not session or not DataService.get(player) then
		return
	end
	local what, stage = doing(player, session), deliveries(player)
	local setback, last, before = session.setback, session.trail[1], session.trail[2]
	local blame = if setback and now - setback.at < BLAME then setback.what else "Nothing"
	event(player, "LeftGame", math.floor((now - session.joined) / 6) / 10, `Doing - {what}`, stage, `Went wrong - {blame}`, true)
	event(
		player,
		"LeftDuring",
		if what == session.doing then math.floor(now - session.since) else 0,
		`Doing - {what}`,
		`Going - {going(player, session, what)}`,
		`Job - {session.job}`,
		true
	)
	event(
		player,
		"LeftAfter",
		math.floor(now - (if last then last.at else session.joined)),
		`Last - {if last then last.what else "Nothing yet"}`,
		`Before - {if before then before.what else "Nothing yet"}`,
		nil,
		true
	)
	local ending = if Analytics.closing
		then "Server closed"
		elseif reason and reason ~= Enum.PlayerExitReason.Unknown then "Kicked"
		elseif session.idle >= IDLE then "Idle"
		else "Left"
	event(
		player,
		"LeftQuality",
		math.floor(session.fps or 0),
		`FPS - {band(session.fps, { 15, 25, 40, 55 }, "")}`,
		`Ping - {band(session.ping, { 100, 200, 400 }, " ms")}`,
		`Ending - {ending}`,
		true
	)
end

local function tick(player: Player, session: Session, now: number)
	local what = doing(player, session)
	if what ~= session.doing then
		session.doing, session.since = what, now
	end
	local i = 1
	while i <= #session.due do -- in the order they were asked for
		local step = session.due[i]
		if now >= step.at then
			table.remove(session.due, i)
			reach(player, step.run, step.label)
		else
			i += 1
		end
	end
end

function Analytics.start()
	Network.handle("Milestone", 0.1, function(player, key)
		local data = DataService.get(player)
		if type(key) == "string" and TutorialConfig.IsSkill[key] then
			if data and not data.learned[key] then
				data.learned[key] = true
				event(player, "Learned", data.deliveries, `Skill - {key}`)
			end
			if key == "drive" then
				Analytics.reached(player, "Drove off")
			end
			return data ~= nil
		end
		if key ~= "Intro" then
			return false
		end
		Analytics.reached(player, "Finished intro")
		return true
	end)
	local remotes = ReplicatedStorage:WaitForChild("Remotes");
	(remotes:WaitForChild("Track") :: RemoteEvent).OnServerEvent:Connect(heard)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.5 then
			acc = 0
			local now = os.clock()
			for player, session in sessions do
				tick(player, session, now)
			end
		end
	end)
end

return Analytics
