--!strict
--[[
	Test shortcuts, active only inside Roblox Studio. In the command bar while playing (Server or Client):

		workspace:SetAttribute("Dev", "cash 100000")

	fragile (a fragile parcel on the roof, at once) | breakdown (somebody stranded 220 to 420 studs ahead on your route) |
	cash N | xp N | raid N | event RushHour|Surge|Rain|CrateDrop|BigOrder|Invasion|Race |
	race (everybody straight to the grid) | forget <skill> (shows a tip again, such as "forget takedown") |
	next raid|rush|breakdown|none (what happens at the next pickup) | offer <JobType> | car <VehicleId> | map <MapId> |
	season N (points) | pass (the Season Pass, free) | robux <key in MonetizationConfig> (as if it was bought) |
	gift <key> (as if a friend sent it) | track N (steps of the cash track already taken; "robux Track5" buys one)
	film (the trailer: the car drives itself and the camera cuts to the music) | film stop
	(An attribute works where require() does not: the command bar gets its own copy of every module.)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DataService = require(script.Parent.DataService)
local DeliveryConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").DeliveryConfig)
local DeliveryService = require(script.Parent.DeliveryService)
local EconomyService = require(script.Parent.EconomyService)
local EventConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").EventConfig)
local EventService = require(script.Parent.EventService)
local FilmService = require(script.Parent.FilmService)
local MapConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").MapConfig)
local MonetizationConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").MonetizationConfig)
local MonetizationService = require(script.Parent.MonetizationService)
local Network = require(script.Parent.Network)
local RaceService = require(script.Parent.RaceService)
local RaidService = require(script.Parent.RaidService)
local SeasonService = require(script.Parent.SeasonService)
local TravelService = require(script.Parent.TravelService)
local TutorialConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").TutorialConfig)
local VehicleConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").VehicleConfig)

local DevTools = {}

local function run(player: Player, command: string, argument: string): boolean
	local data, n = DataService.get(player), tonumber(argument)
	if not data then
		return false
	elseif command == "cash" and n then
		EconomyService.grant(player, n, 0)
	elseif command == "xp" and n then
		EconomyService.grant(player, 0, n)
	elseif command == "deliveries" and n then
		data.deliveries = n
	elseif command == "raid" then
		RaidService.begin(player, math.clamp(n or 1, 1, 3), function(outcome, grabbed)
			print("[Dev] raid:", outcome)
			if outcome == "stolen" then
				Network.send(player, "Stolen", { grabbed = grabbed == true, streak = data.streak })
			end
		end)
	elseif command == "event" and EventConfig.Town[argument] then
		if argument == "Race" and data.deliveries == 0 then -- nobody is asked before a first delivery
			data.deliveries = 1
			EconomyService.pushProfile(player)
		end
		EventService.finish()
		EventService.begin(argument)
		local event = EventService.current()
		task.spawn(function()
			while event and EventService.current() == event do -- the game itself only watches the ones it started
				task.wait(0.15)
				EventService.step()
			end
		end)
	elseif command == "fragile" then
		return DeliveryService.test(player, "Fragile", false)
	elseif command == "breakdown" then
		return DeliveryService.test(player, "LongDistance", true)
	elseif command == "film" and argument == "stop" then
		FilmService.stop(player)
	elseif command == "film" and argument == "" then
		return FilmService.start(player)
	elseif command == "forget" and TutorialConfig.IsSkill[argument] then
		data.learned[argument] = nil
		EconomyService.pushProfile(player)
	elseif command == "race" then
		RaceService.now(Players:GetPlayers())
	elseif command == "next" and (argument == "none" or argument == "raid" or argument == "rush" or argument == "breakdown") then
		DeliveryService.forceNext = argument
	elseif command == "season" and n then
		SeasonService.add(player, n)
	elseif command == "pass" then
		SeasonService.addPass(data)
		SeasonService.settle(player)
	elseif command == "robux" and MonetizationConfig.ByKey[argument] then
		MonetizationService.receive(player, MonetizationConfig.ByKey[argument], true)
	elseif command == "track" and n then
		data.shop.track = math.clamp(math.floor(n), 0, #MonetizationConfig.Track)
		EconomyService.pushProfile(player)
	elseif command == "gift" and MonetizationConfig.GiftFor[argument] then
		local _, cash = MonetizationService.receive(player, MonetizationConfig.ByKey[argument])
		Network.send(player, "Gifts", { { key = argument, from = "Studio", note = 1, cash = cash } })
	elseif command == "offer" and DeliveryConfig.Types[argument] then
		DeliveryService.offer(player, argument)
	elseif command == "map" and MapConfig.ById[argument] then
		data.maps[argument] = true
		print("[Dev] travel:", TravelService.travel(player, argument))
	elseif command == "car" and VehicleConfig.ById[argument] then
		data.owned[argument] = true
		EconomyService.pushProfile(player)
	else
		return false
	end
	return true
end

local function runFor(players: { Player }, text: string)
	local command, argument = text:match("^(%a+)%s*(%S*)$")
	for _, player in players do
		if command and run(player, command, argument or "") then
			print(`[Dev] done: {text}`)
		else
			warn(`[Dev] could not run "{text}"`)
		end
	end
end

function DevTools.start()
	if not RunService:IsStudio() then
		return
	end
	Workspace:GetAttributeChangedSignal("Dev"):Connect(function()
		local text = Workspace:GetAttribute("Dev")
		if type(text) ~= "string" then
			return
		end
		Workspace:SetAttribute("Dev", nil) -- so the same command can be sent twice
		runFor(Players:GetPlayers(), text)
	end)

	-- Typed on the client side: DevCommands passes it on
	local remote = Instance.new("RemoteEvent")
	remote.Name = "DevCommand"
	remote.OnServerEvent:Connect(function(player: Player, text: unknown)
		if type(text) == "string" then
			runFor({ player }, text)
		end
	end)
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
end

return DevTools
