--!strict
--[[
	Test shortcuts, active only inside Roblox Studio. In the *server* command bar while playing:

		workspace:SetAttribute("Dev", "cash 100000")

	check (self-test; results in Output) | fresh (new-player checklist again) | time N (up to 24 is an hour, so 22 is night; more jumps the clock N seconds, and a day is 1200) |
	cash N | xp N | raid N | event RushHour|Surge|Rain|CrateDrop | car <VehicleId>
	(An attribute works where require() does not: the command bar gets its own copy of every module.)
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DataService = require(script.Parent.DataService)
local DayCycle = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").DayCycle)
local EconomyService = require(script.Parent.EconomyService)
local EventConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").EventConfig)
local EventService = require(script.Parent.EventService)
local RaidService = require(script.Parent.RaidService)
local SelfTest = require(script.Parent.SelfTest)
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
	elseif command == "check" then
		task.spawn(SelfTest.run)
	elseif command == "fresh" then
		data.deliveries = 0
		EconomyService.pushProfile(player)
	elseif command == "time" and n and n >= 0 and n <= 24 then
		Workspace:SetAttribute("ClockOffset", (DayCycle.secondsAt(n % 24) - Workspace:GetServerTimeNow()) % DayCycle.Length)
	elseif command == "time" and n then
		Workspace:SetAttribute("ClockOffset", (Workspace:GetAttribute("ClockOffset") or 0) + n)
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
