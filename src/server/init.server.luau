--!strict
-- Server entry point: wires the services together in dependency order.
local Players = game:GetService("Players")

local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").GameConfig)
local Analytics = require(script.Analytics)
local CareerService = require(script.CareerService)
local DataService = require(script.DataService)
local DeliveryService = require(script.DeliveryService)
local DepotService = require(script.DepotService)
local DevTools = require(script.DevTools)
local EconomyService = require(script.EconomyService)
local EventService = require(script.EventService)
local FriendsService = require(script.FriendsService)
local MeshOverrides = require(script.MeshOverrides)
local MonetizationService = require(script.MonetizationService)
local Moments = require(script.Moments)
local Network = require(script.Network)
local QuestService = require(script.QuestService)
local RaidService = require(script.RaidService)
local Reports = require(script.Reports)
local TutorialService = require(script.TutorialService)
local VehicleService = require(script.VehicleService)
local WorldService = require(script.WorldService)

MeshOverrides.apply()
Analytics.start()
Reports.start()
TutorialService.start()
CareerService.start()
FriendsService.start()
VehicleService.start()
WorldService.start()
QuestService.start()
MonetizationService.start()
RaidService.start()
EventService.start()
DeliveryService.start()
DepotService.start()
DevTools.start()

Network.handle("GetSnapshot", 0.5, function(player)
	if not DataService.waitForProfile(player, 45) then
		return false, "Your save is still loading"
	end
	EconomyService.pushProfile(player)
	DeliveryService.pushAll(player)
	QuestService.push(player)
	EventService.push(player)
	DepotService.push(player)
	TutorialService.push(player)
	CareerService.push(player)
	FriendsService.push(player)
	Network.send(player, "Settings", (DataService.get(player) :: DataService.SaveData).settings)
	return true
end)

Network.handle("SetSetting", 0.2, function(player, name, value)
	local data = DataService.get(player)
	if not data or type(name) ~= "string" or data.settings[name] == nil or type(value) ~= "boolean" then
		return false
	end
	data.settings[name] = value
	return true
end)

local function onPlayer(player: Player)
	EconomyService.createLeaderstats(player)
	local profile = DataService.load(player)
	if not profile then
		return
	end
	Moments.fire("Joined", player)
	EconomyService.pushProfile(player)
	if not profile.persistent then
		Network.send(player, "Notice", {
			title = "Progress won't be saved",
			body = "The save service is unavailable in this session.",
			tone = "warn",
		})
	end
	MonetizationService.addPlayer(player)
	DeliveryService.addPlayer(player)
	QuestService.push(player)
	DepotService.addPlayer(player)

	-- a car is waiting at the kerb whenever you (re)spawn without one
	local function onCharacter(character: Model)
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.5)
		local vehicle = VehicleService.get(player)
		local root = character.PrimaryPart
		-- after a respawn the old car may be on the other side of town
		if player.Parent and root and (not vehicle or (vehicle.chassis.Position - root.Position).Magnitude > 120) then
			local id = profile.data.equipped
			-- an equipped gamepass car is only available once ownership is confirmed
			VehicleService.spawn(player, if EconomyService.owns(player, id) then id else GameConfig.StarterVehicle, false)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

Players.PlayerRemoving:Connect(function(player)
	DeliveryService.removePlayer(player)
	VehicleService.removePlayer(player)
	RaidService.removePlayer(player)
	EconomyService.removePlayer(player)
	Network.forget(player)
	DataService.release(player)
end)

game:BindToClose(function()
	DataService.releaseAll()
end)
