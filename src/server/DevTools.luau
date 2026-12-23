--!strict
--[[
	Test shortcuts, active only inside Roblox Studio. In the *server* command bar while playing:

		workspace:SetAttribute("Dev", "cash 100000")

	cash N | xp N | raid N | event RushHour|Surge|Rain|NightShift|CrateDrop|Dash|DriftFever|TownGoal | car <VehicleId>
	funnel  prints the analytics recorded so far
	(An attribute works where require() does not: the command bar gets its own copy of every module.)
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EventConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").EventConfig)
local EventService = require(script.Parent.EventService)
local RaidService = require(script.Parent.RaidService)
local VehicleConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").VehicleConfig)

local DevTools = {}

local function run(player: Player, command: string, argument: string): boolean
	local data, n = DataService.get(player), tonumber(argument)
	if not data then
		return false
	elseif command == "cash" and n then
		EconomyService.grant(player, n, 0, "Dev")
	elseif command == "xp" and n then
		EconomyService.grant(player, 0, n, "Dev")
	elseif command == "raid" then
		RaidService.begin(player, math.clamp(n or 1, 1, 3), function(outcome)
			print("[Dev] raid:", outcome)
		end)
	elseif command == "event" and EventConfig.Town[argument] then
		EventService.finish()
		EventService.begin(argument)
	elseif command == "car" and VehicleConfig.ById[argument] then
		data.owned[argument] = true
		EconomyService.pushProfile(player)
	elseif command == "funnel" then
		print("[Dev] analytics this session (only sent from a published game):\n" .. table.concat(Analytics.recent, "\n"))
	else
		return false
	end
	return true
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
		local command, argument = text:match("^(%a+)%s*(%S*)$")
		for _, player in Players:GetPlayers() do
			if not command or not run(player, command, argument or "") then
				warn(`[Dev] could not run "{text}"`)
			end
		end
	end)
end

return DevTools
