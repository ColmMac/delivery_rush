--!strict
--[[
	Shows where players drop off (Creator Hub > Analytics > Funnels and Custom events).

	* Onboarding funnel: a new player's path from joining to buying a car. Logged once per player.
	* Delivery funnel: every job, accepted -> collected -> delivered. DeliveryLost says why one ended early.
	* Race funnel: every speedway race, invited -> joined -> on the grid -> green light -> lap 2 -> last lap -> finished ->
	  on the podium.
	* Garage funnel: every visit, opened -> could afford something -> bought.
	* Starter goals funnel: how far along the opening goals each player gets.
	* Returned event: days away, for anyone back after at least one day.
	* ShiftDone, RankUp, Star, BookMilestone, SeasonTier, BigOrder: use of the long-term features.
	* Learned event: the first time a player drives, steers, uses nitro or drifts, with their deliveries by then.
	* Race, Raid, Takedown, Breakdown events: how each of those went.
	* LeftGame event: minutes played, with how far they got and what they were doing when they left.

	Roblox only records events from published servers. In Studio, set the workspace attribute
	FunnelLog to true to print them instead.
]]
local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TutorialConfig = require(Shared.TutorialConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local DataService = require(script.Parent.DataService)
local Network = require(script.Parent.Network)

local Analytics = {}

-- Order matters: append new steps at the end, because saves remember the number reached.
local STEPS = {
	"Joined",
	"Finished intro",
	"Got in the car",
	"Opened the phone",
	"Accepted a job",
	"Collected a parcel",
	"First delivery",
	"Second delivery",
	"Third delivery",
	"Bought a car",
}
local INDEX: { [string]: number } = {}
for i, name in STEPS do
	INDEX[name] = i
end
local DELIVERY_STEPS = { "Accepted", "Collected", "Delivered" }
local GARAGE_STEPS = { "Opened", "Could afford a car", "Bought" }
local RACE_STEPS = { "Invited", "Joined", "On the grid", "Green light", "Lap 2", "Last lap", "Finished", "On the podium" }
-- the only steps a client may report; everything else is seen by the server
local CLIENT_STEPS = { Intro = "Finished intro", Phone = "Opened the phone" }

type Session = { joined: number, doing: string, delivery: string?, garage: string?, race: { id: string, step: number }? }
local sessions: { [Player]: Session } = {}

local function fields(a: string?, b: string?, c: string?): { [string]: string }
	local K = Enum.AnalyticsCustomFieldKeys
	local out = {}
	for i, value in { a or "", b or "", c or "" } do
		if value ~= "" then
			out[({ K.CustomField01, K.CustomField02, K.CustomField03 })[i].Name] = value
		end
	end
	return out
end

-- Analytics must never break the game, so every call is contained
local function log(describe: string, send: () -> ())
	if RunService:IsStudio() then
		if Workspace:GetAttribute("FunnelLog") then
			print("[Funnel]", describe)
		end
		return
	end
	task.spawn(function()
		local ok, message = pcall(send)
		if not ok then
			warn("[Analytics]", message)
		end
	end)
end

--[[
	Onboarding: each step counts once per player, ever. Roblox fills in any step that is skipped over, which
	would hide the very drop-off we are looking for, so a step is only reported once all earlier ones are done.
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

local function funnel(player: Player, name: string, id: string, step: number, label: string, detail: string?)
	log(`{player.Name} {name} {step} {label} {detail or ""}`, function()
		AnalyticsService:LogFunnelStepEvent(player, name, id, step, label, fields(detail))
	end)
end

function Analytics.drove(player: Player)
	local session = sessions[player]
	if session and session.doing == "On foot" then
		session.doing = "Driving without a job"
	end
	Analytics.reached(player, "Finished intro") -- in case the client's message was lost
	Analytics.reached(player, "Got in the car")
end

-- step: 1 accepted, 2 collected, 3 delivered
function Analytics.delivery(player: Player, step: number, jobType: string)
	local session = sessions[player]
	if not session then
		return
	end
	if step == 1 then
		session.delivery = HttpService:GenerateGUID(false)
	end
	local id = session.delivery
	if id then
		funnel(player, "Delivery", id, step, DELIVERY_STEPS[step], `Job - {jobType}`)
	end
	if step == 1 then
		session.doing = "Heading to pickup"
		Analytics.reached(player, "Opened the phone") -- or used the next-job button instead
		Analytics.reached(player, "Accepted a job")
	elseif step == 2 then
		session.doing = "Delivering"
		Analytics.reached(player, "Collected a parcel")
	else
		session.delivery = nil
		session.doing = "Between jobs"
		local data = DataService.get(player)
		local name = data and ({ "First delivery", "Second delivery", "Third delivery" })[data.deliveries]
		if name then
			Analytics.reached(player, name)
		end
	end
end

-- Given up, stolen or smashed: `reason`
function Analytics.cancelled(player: Player, reason: string)
	local session = sessions[player]
	if session then
		Analytics.custom(player, "DeliveryLost", if session.doing == "Delivering" then 2 else 1, `Reason - {reason}`)
		session.delivery = nil
		session.doing = "Cancelled a job"
	end
end

-- One funnel for every invitation. A step is only sent once, and never one from before.
function Analytics.race(player: Player, name: string, detail: string?)
	local session, step = sessions[player], table.find(RACE_STEPS, name)
	if not session or not step then
		return
	end
	local race = session.race
	if step == 1 or not race then
		race = { id = HttpService:GenerateGUID(false), step = 0 }
		session.race = race
	end
	if race and step > race.step then
		race.step = step
		funnel(player, "Race", race.id, step, name, detail)
	end
end

function Analytics.garageOpened(player: Player)
	local session, data = sessions[player], DataService.get(player)
	if not session or not data then
		return
	end
	local id = HttpService:GenerateGUID(false)
	session.garage = id
	funnel(player, "Garage", id, 1, GARAGE_STEPS[1])
	for _, stats in VehicleConfig.List do
		if not stats.pass and not data.owned[stats.id] and data.cash >= stats.price then
			funnel(player, "Garage", id, 2, GARAGE_STEPS[2])
			break
		end
	end
end

function Analytics.bought(player: Player, vehicleId: string)
	local session = sessions[player]
	if session and session.garage then
		funnel(player, "Garage", session.garage, 3, GARAGE_STEPS[3], `Vehicle - {vehicleId}`)
		session.garage = nil
	end
	Analytics.reached(player, "Bought a car")
end

-- The starter goals are always done in order, so one funnel per player shows where they stall
function Analytics.goal(player: Player, step: number, text: string)
	funnel(player, "Starter goals", `goals-{player.UserId}`, step, text)
end

-- One-off events for the long-term features. Keep them rare: Roblox limits requests per minute.
function Analytics.custom(player: Player, name: string, value: number, detail: string?)
	log(`{player.Name} {name} {value} {detail or ""}`, function()
		AnalyticsService:LogCustomEvent(player, name, value, fields(detail))
	end)
end

-- How long people stay away before they come back
local function returned(player: Player)
	local data, today = DataService.get(player), os.time() // 86400
	if not data or today <= data.lastDay then
		return
	end
	local away = today - data.lastDay
	if data.lastDay > 0 then
		local days = data.daysPlayed
		Analytics.custom(player, "Returned", away, `Days played - {if days <= 1 then "1" elseif days <= 3 then "2-3" elseif days <= 7 then "4-7" else "8+"}`)
	end
	data.lastDay = today
	data.daysPlayed += 1
end

function Analytics.addPlayer(player: Player)
	sessions[player] = { joined = os.clock(), doing = "On foot", delivery = nil, garage = nil, race = nil }
	Analytics.reached(player, "Joined")
	returned(player)
end

-- Call before the save is released
function Analytics.removePlayer(player: Player)
	local session, data = sessions[player], DataService.get(player)
	sessions[player] = nil
	if not session or not data then
		return
	end
	local minutes = math.floor((os.clock() - session.joined) / 6) / 10
	local reached = STEPS[math.clamp(data.funnel, 1, #STEPS)]
	local played = if data.deliveries >= 25
		then "25+"
		elseif data.deliveries >= 10 then "10-24"
		elseif data.deliveries >= 3 then "3-9"
		else tostring(data.deliveries)
	log(`{player.Name} LeftGame after {minutes} min, reached "{reached}", {session.doing}`, function()
		AnalyticsService:LogCustomEvent(player, "LeftGame", minutes, fields(`Reached - {reached}`, `Doing - {session.doing}`, `Deliveries - {played}`))
	end)
end

function Analytics.start()
	Network.handle("Milestone", 0.1, function(player, key)
		local data = DataService.get(player)
		if type(key) == "string" and TutorialConfig.IsSkill[key] then
			if data and not data.learned[key] then
				data.learned[key] = true
				Analytics.custom(player, "Learned", data.deliveries, `Skill - {key}`)
			end
			return data ~= nil
		end
		if key == "Garage" then
			Analytics.garageOpened(player)
			return true
		end
		local name = if type(key) == "string" then CLIENT_STEPS[key] else nil
		if not name then
			return false
		end
		Analytics.reached(player, name)
		return true
	end)
end

return Analytics
