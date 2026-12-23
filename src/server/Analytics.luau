--!strict
--[[
	Turns moments into Roblox analytics: one onboarding funnel, eight others, the cash economy and custom events.
	Roblox only records these from a published game. In Studio, run  workspace:SetAttribute("Dev", "funnel")
	to print what would have been sent.
]]
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.AnalyticsConfig)
local Progression = require(Shared.Progression)

local DataService = require(script.Parent.DataService)
local Moments = require(script.Parent.Moments)

local Analytics = {}
Analytics.recent = {} :: { string } -- newest last, for the Dev command and tests

type Session = { platform: string, runs: { [string]: { id: string, step: number } }, joined: number, deliveries: number }
local sessions: { [Player]: Session } = {}
local serial = 0

-- Roblox drops calls past 120 + 20 per player each minute; stay well inside and lose the least useful first
local spent, minute = 0, 0
local function send(important: boolean, note: string, call: () -> ())
	local now = os.clock() // 60
	if now ~= minute then
		spent, minute = 0, now
	end
	local budget = 100 + 18 * #Players:GetPlayers()
	if spent >= (if important then budget else budget * 0.7) then
		return
	end
	spent += 1
	table.insert(Analytics.recent, note)
	if #Analytics.recent > 80 then
		table.remove(Analytics.recent, 1)
	end
	local ok, err = pcall(call)
	if not ok then
		warn("[Analytics]", err)
	end
end

local function fields(player: Player, extra: string?): { [string]: string }
	local data, session = DataService.get(player), sessions[player]
	local level = if data then (Progression.fromXP(data.xp)) else 1
	return {
		CustomField01 = if session then session.platform else "Unknown",
		CustomField02 = if level < 3
			then "Level 1-2"
			elseif level < 6 then "Level 3-5"
			elseif level < 11 then "Level 6-10"
			elseif level < 21 then "Level 11-20"
			else "Level 21+",
		CustomField03 = extra or "None",
	}
end

-- Onboarding steps are saved, so each is sent once per player even across visits
function Analytics.onboard(player: Player, step: string)
	local data, index = DataService.get(player), table.find(Config.Onboarding, step)
	assert(index, step)
	if data and index > data.onboarding then
		data.onboarding = index
		send(true, `{player.Name} onboarding {index} {step}`, function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, index, step, fields(player))
		end)
	end
end

local function log(player: Player, funnel: string, id: string, step: number, name: string, extra: string?)
	send(true, `{player.Name} {funnel} {step} {name}`, function()
		AnalyticsService:LogFunnelStepEvent(player, funnel, id, step, name, fields(player, extra))
	end)
end

-- Step 1 starts a new run. Later steps are ignored without one, or when that run already got further.
function Analytics.step(player: Player, funnel: string, name: string, extra: string?)
	local session = sessions[player]
	local index = table.find((Config.Funnels :: any)[funnel], name)
	assert(index, `{funnel}: {name}`)
	if not session then
		return
	end
	local run = session.runs[funnel]
	if index == 1 then
		serial += 1
		run = { id = `{player.UserId}-{os.time()}-{serial}`, step = 0 }
		session.runs[funnel] = run
	end
	if run and index > run.step then
		run.step = index
		log(player, funnel, run.id, index, name, extra)
	end
end

function Analytics.event(player: Player, name: string, value: number?, extra: string?)
	send(false, `{player.Name} event {name} {value or 1} {extra or ""}`, function()
		AnalyticsService:LogCustomEvent(player, name, value or 1, fields(player, extra))
	end)
end

function Analytics.start()
	local on = Moments.on
	on("Joined", function(player)
		sessions[player] = { platform = "Unknown", runs = {}, joined = os.clock(), deliveries = 0 }
		Analytics.onboard(player, "Joined")
	end)
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			-- where people stop matters as much as how long they stayed
			local last = if session.runs.Delivery and session.runs.Delivery.step < 3 then "Mid-delivery" else "Between jobs"
			Analytics.event(player, "SessionMinutes", math.floor((os.clock() - session.joined) / 6) / 10, last)
			Analytics.event(player, "SessionDeliveries", session.deliveries, last)
		end
		sessions[player] = nil
	end)

	on("Report", function(player, info)
		local session = sessions[player]
		if not session then
			return
		elseif info.what == "Ready" then
			session.platform = info.detail
			Analytics.onboard(player, "Game loaded")
		elseif info.what == "Phone" then
			Analytics.onboard(player, "Opened the phone")
			if info.detail == "Garage" then
				Analytics.step(player, "Upgrades", "Opened garage")
			elseif info.detail == "Rewards" then
				Analytics.step(player, "Rewards", "Opened rewards")
			elseif info.detail == "Shop" then
				Analytics.step(player, "RobuxShop", "Saw an item")
			end
		elseif info.what == "Tune" then
			Analytics.step(player, "Upgrades", "Opened tuning", info.detail)
		elseif info.what == "Dealer" then
			if info.detail then
				Analytics.step(player, "Dealership", "Looked at a car", info.detail)
			else
				Analytics.step(player, "Dealership", "Opened")
			end
		elseif info.what == "Prompt" then
			if not session.runs.RobuxShop then
				Analytics.step(player, "RobuxShop", "Saw an item", info.detail) -- offered outside the shop
			end
			Analytics.step(player, "RobuxShop", "Pressed buy", info.detail)
		elseif info.what == "Map" then
			Analytics.event(player, "OpenedMap")
		end
	end)

	on("EnteredCar", function(player)
		Analytics.onboard(player, "Got in the car")
	end)
	on("Drove", function(player, info)
		if info.studs > 15 then
			Analytics.onboard(player, "Started driving")
		end
	end)
	on("Accepted", function(player, info)
		Analytics.onboard(player, "Accepted a job")
		Analytics.step(player, "Delivery", "Accepted", info.job.type)
	end)
	on("Collected", function(player, info)
		Analytics.onboard(player, "Collected a parcel")
		Analytics.step(player, "Delivery", "Collected", info.job.type)
	end)
	on("Delivered", function(player, info)
		local data, session = DataService.get(player), sessions[player]
		if not data or not session then
			return
		end
		session.deliveries += 1
		Analytics.step(player, "Delivery", "Delivered", info.job.type)
		if info.payout.onTime then
			Analytics.step(player, "Delivery", "On time", info.job.type)
		end
		Analytics.onboard(player, "First delivery")
		if data.deliveries >= 2 then
			Analytics.onboard(player, "Second delivery")
		end
		local rung = table.find(Config.Career, data.deliveries)
		if rung then
			log(player, "Career", tostring(player.UserId), rung, `{data.deliveries} deliveries`)
		end
	end)
	on("Cancelled", function(player, info)
		Analytics.event(player, "CancelledJob", 1, info.job.type)
	end)
	on("RaidOver", function(player, info)
		Analytics.event(player, "RaidEscaped", if info.outcome == "escaped" then 1 else 0)
	end)
	on("BoughtUpgrade", function(player, info)
		Analytics.onboard(player, "First upgrade")
		Analytics.step(player, "Upgrades", "Bought upgrade", info.part)
	end)
	on("BoughtCar", function(player, info)
		Analytics.step(player, "Dealership", "Bought a car", info.id)
		if info.count <= Config.CarLadder then
			log(player, "CarLadder", tostring(player.UserId), info.count, `Car {info.count}`, info.id)
		end
	end)
	on("LevelUp", function(player, info)
		send(false, `{player.Name} level {info.level}`, function()
			AnalyticsService:LogProgressionCompleteEvent(player, "Courier level", info.level, `Level {info.level}`, fields(player))
		end)
	end)
	on("Badge", function(player, info)
		Analytics.event(player, "BadgeEarned", info.tier, info.id)
	end)
	on("EventBegan", function(player, info)
		Analytics.step(player, "TownEvent", "Event started", info.kind)
	end)
	on("EventJoined", function(player, info)
		Analytics.step(player, "TownEvent", "Took part", info.kind)
	end)
	on("EventWon", function(player, info)
		Analytics.step(player, "TownEvent", "Won", info.kind)
	end)
	on("Claimed", function(player, info)
		Analytics.step(player, "Rewards", "Claimed something", info.kind)
	end)
	on("RobuxBought", function(player, info)
		Analytics.step(player, "RobuxShop", "Purchased", info.key)
	end)

	on("Cash", function(player, info)
		if info.amount == 0 then
			return
		end
		send(false, `{player.Name} cash {info.amount} {info.kind} {info.sku or ""}`, function()
			local purchase = info.kind == "Robux"
			AnalyticsService:LogEconomyEvent(
				player,
				if info.amount > 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink,
				"Cash",
				math.abs(info.amount),
				info.balance,
				if purchase then "IAP" elseif info.amount > 0 then "Gameplay" else "Shop",
				if info.sku then `{info.kind}: {info.sku}` else info.kind,
				fields(player)
			)
		end)
	end)
end

return Analytics
