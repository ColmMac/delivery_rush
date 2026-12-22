--!strict
-- Server entry point: wires the services together in dependency order.
local Players = game:GetService("Players")

local DataService = require(script.DataService)
local DeliveryService = require(script.DeliveryService)
local EconomyService = require(script.EconomyService)
local MeshOverrides = require(script.MeshOverrides)
local Network = require(script.Network)
local VehicleService = require(script.VehicleService)
local WorldService = require(script.WorldService)

MeshOverrides.apply()
VehicleService.start()
WorldService.start()
DeliveryService.start()

Network.handle("GetSnapshot", 0.5, function(player)
	if not DataService.waitForProfile(player, 45) then
		return false, "Your save is still loading"
	end
	EconomyService.pushProfile(player)
	DeliveryService.pushAll(player)
	return true
end)

local function onPlayer(player: Player)
	EconomyService.createLeaderstats(player)
	local profile = DataService.load(player)
	if not profile then
		return
	end
	EconomyService.pushProfile(player)
	if not profile.persistent then
		Network.send(player, "Notice", {
			title = "Progress won't be saved",
			body = "The save service is unavailable in this session.",
			tone = "warn",
		})
	end
	DeliveryService.addPlayer(player)

	-- a car is waiting at the kerb whenever you (re)spawn without one
	local function onCharacter(character: Model)
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.5)
		if player.Parent and not VehicleService.get(player) then
			VehicleService.spawn(player, profile.data.equipped, false)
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
	Network.forget(player)
	DataService.release(player)
end)

game:BindToClose(function()
	DataService.releaseAll()
end)
