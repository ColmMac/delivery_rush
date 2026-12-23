--!strict
-- Server entry point: wires the services together in dependency order.
local Players = game:GetService("Players")

local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").GameConfig)
local Analytics = require(script.Analytics)
local BookService = require(script.BookService)
local CarMeshes = require(script.CarMeshes)
local DataService = require(script.DataService)
local DeliveryService = require(script.DeliveryService)
local DepotService = require(script.DepotService)
local DevTools = require(script.DevTools)
local EconomyService = require(script.EconomyService)
local EventService = require(script.EventService)
local FriendService = require(script.FriendService)
local GoalService = require(script.GoalService)
local MeshOverrides = require(script.MeshOverrides)
local MonetizationService = require(script.MonetizationService)
local Network = require(script.Network)
local ParkedCars = require(script.ParkedCars)
local PartMeshes = require(script.PartMeshes)
local QuestService = require(script.QuestService)
local RaidService = require(script.RaidService)
local RankService = require(script.RankService)
local Scenery = require(script.Scenery)
local SeasonService = require(script.SeasonService)
local SpeedwayService = require(script.SpeedwayService)
local TitleService = require(script.TitleService)
local VehicleService = require(script.VehicleService)
local Winter = require(script.Winter)

Winter.start()
CarMeshes.start()
PartMeshes.start()
Scenery.start()
MeshOverrides.apply()
VehicleService.start()
ParkedCars.start()
QuestService.start()
GoalService.start()
MonetizationService.start()
RaidService.start()
EventService.start()
DeliveryService.start()
DepotService.start()
DeliveryService.onCompleted(EventService.delivered)
RankService.start()
BookService.start()
SeasonService.start()
FriendService.start()
SpeedwayService.start()
TitleService.start()
DevTools.start()
Analytics.start()

Network.handle("GetSnapshot", 0.5, function(player)
	if not DataService.waitForProfile(player, 45) then
		return false, "Your save is still loading"
	end
	EconomyService.pushProfile(player)
	DeliveryService.pushAll(player)
	QuestService.push(player)
	EventService.push(player)
	DepotService.push(player)
	BookService.push(player)
	SeasonService.push(player)
	SpeedwayService.push(player)
	FriendService.push(player)
	return true
end)

-- Someone who has never made a delivery starts the game already in their car
Network.handle("StartShift", 2, function(player)
	local deadline = os.clock() + 6
	while player.Parent and os.clock() < deadline do
		local data, vehicle = DataService.get(player), VehicleService.get(player)
		if data and data.deliveries > 0 then
			return false
		elseif data and vehicle then
			local root = player.Character and player.Character.PrimaryPart
			return root ~= nil and (vehicle.chassis.Position - root.Position).Magnitude < 150 and VehicleService.seat(player)
		end
		task.wait(0.1)
	end
	return false
end)

local function warnUnsaved(player: Player)
	Network.send(player, "Notice", {
		title = "Progress won't be saved",
		body = "The save service is unavailable in this session.",
		tone = "warn",
	})
end
DataService.onLost = warnUnsaved

local function onPlayer(player: Player)
	EconomyService.createLeaderstats(player)
	local profile = DataService.load(player)
	if not profile then
		return
	end
	Analytics.addPlayer(player)
	EconomyService.pushProfile(player)
	if not profile.persistent then
		warnUnsaved(player)
	end
	MonetizationService.addPlayer(player)
	DeliveryService.addPlayer(player)
	QuestService.push(player)
	DepotService.addPlayer(player)
	BookService.push(player)
	SeasonService.push(player)
	FriendService.addPlayer(player)

	-- a car is waiting at the kerb whenever you (re)spawn without one
	local function onCharacter(character: Model)
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.5)
		TitleService.show(player)
		local vehicle = VehicleService.get(player)
		local root = character.PrimaryPart
		-- after a respawn the old car may be on the other side of town
		if player.Parent and root and (not vehicle or (vehicle.chassis.Position - root.Position).Magnitude > 120) then
			local id = profile.data.equipped
			-- an equipped gamepass car is only available once ownership is confirmed
			local ready = EconomyService.owns(player, id)
			VehicleService.spawn(player, if ready then id else GameConfig.StarterVehicle, false, not ready)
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
	Analytics.removePlayer(player)
	DeliveryService.removePlayer(player)
	VehicleService.removePlayer(player)
	SpeedwayService.removePlayer(player)
	RaidService.removePlayer(player)
	EventService.removePlayer(player)
	FriendService.removePlayer(player)
	EconomyService.removePlayer(player)
	Network.forget(player)
	DataService.release(player)
end)

game:BindToClose(function()
	DataService.releaseAll()
end)
