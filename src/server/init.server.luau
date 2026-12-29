--!strict
-- Server entry point: wires the services together in dependency order.
local Players = game:GetService("Players")

local Analytics = require(script.Analytics)
local BookService = require(script.BookService)
local BreakdownService = require(script.BreakdownService)
local CarMeshes = require(script.CarMeshes)
local DataService = require(script.DataService)
local DeliveryService = require(script.DeliveryService)
local DepotService = require(script.DepotService)
local DevTools = require(script.DevTools)
local EconomyService = require(script.EconomyService)
local EventService = require(script.EventService)
local FilmService = require(script.FilmService)
local Fences = require(script.Fences)
local FriendService = require(script.FriendService)
local GiftService = require(script.GiftService)
local GoalService = require(script.GoalService)
local MeshOverrides = require(script.MeshOverrides)
local Moments = require(script.Moments)
local MonetizationService = require(script.MonetizationService)
local Network = require(script.Network)
local ParkedCars = require(script.ParkedCars)
local Personal = require(script.Personal)
local PartMeshes = require(script.PartMeshes)
local QuestService = require(script.QuestService)
local RaceService = require(script.RaceService)
local RaidService = require(script.RaidService)
local RankService = require(script.RankService)
local Scenery = require(script.Scenery)
local SeasonService = require(script.SeasonService)
local SettingsService = require(script.SettingsService)
local SpeedwayService = require(script.SpeedwayService)
local TakedownService = require(script.TakedownService)
local TitleService = require(script.TitleService)
local TravelService = require(script.TravelService)
local Treat = require(script.Treat)
local UfoService = require(script.UfoService)
local VehicleService = require(script.VehicleService)
local Winter = require(script.Winter)

Winter.start()
CarMeshes.start()
PartMeshes.start()
Scenery.start()
Fences.start()
MeshOverrides.apply()
VehicleService.start()
ParkedCars.start()
QuestService.start()
GoalService.start()
MonetizationService.start()
Personal.start()
RaidService.start()
EventService.start()
DeliveryService.start()
BreakdownService.start()
UfoService.start()
DepotService.start()
DeliveryService.onCompleted(EventService.delivered)
RankService.start()
BookService.start()
SeasonService.start()
FriendService.start()
SpeedwayService.start()
TitleService.start()
SettingsService.start()
TravelService.start()
RaceService.start()
TakedownService.start()
DevTools.start()
Analytics.start()

Network.handle("GetSnapshot", 0.5, function(player)
	if not DataService.waitForProfile(player, 45) then
		return false, "Your save is still loading"
	end
	Analytics.reached(player, "Game loaded")
	SettingsService.push(player)
	EconomyService.pushProfile(player)
	DeliveryService.pushAll(player)
	QuestService.push(player)
	EventService.push(player)
	Treat.push(player)
	DepotService.push(player)
	BookService.push(player)
	SeasonService.push(player)
	SpeedwayService.push(player)
	RaceService.push(player)
	FriendService.push(player)
	return true
end)

-- Everybody starts in their car. The first time, that waits for the opening scene: the client says when it is over.
local started: { [Player]: boolean } = {}
Network.handle("StartShift", 2, function(player)
	started[player] = true
	local deadline = os.clock() + 30 -- the cars take a while to build just after a server starts
	while player.Parent and os.clock() < deadline do
		if VehicleService.seat(player) then
			return true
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
	Analytics.arriving(player)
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
	Personal.addPlayer(player)
	task.spawn(GiftService.collect, player)

	-- every new character goes straight into the car
	local function onCharacter(character: Model)
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.5)
		TitleService.show(player)
		TravelService.spawned(player)
		local vehicle = VehicleService.get(player)
		local root = character.PrimaryPart
		-- after a respawn the old car may be on the other side of town
		if player.Parent and root and (not vehicle or (vehicle.chassis.Position - root.Position).Magnitude > 120) then
			VehicleService.callEquipped(player, false)
		end
		if started[player] or profile.data.deliveries > 0 then
			VehicleService.seat(player)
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

-- in this order
local LEAVING: { { removePlayer: (Player) -> () } } = {
	FilmService,
	RaceService,
	DeliveryService,
	VehicleService,
	SpeedwayService,
	TravelService,
	RaidService,
	EventService,
	BreakdownService,
	TakedownService,
	UfoService,
	Moments,
	FriendService,
	DepotService,
	EconomyService,
	Personal,
}
Players.PlayerRemoving:Connect(function(player, reason)
	local counted, trouble = pcall(Analytics.removePlayer, player, reason) -- first: it asks the others what was going on
	if not counted then
		warn(`[Server] {player.Name} leaving: {trouble}`)
	end
	for _, service in LEAVING do
		local ok, problem = pcall(service.removePlayer, player)
		if not ok then -- never at the cost of their last save
			warn(`[Server] {player.Name} leaving: {problem}`)
		end
	end
	Network.forget(player)
	started[player] = nil
	DataService.release(player)
end)

game:BindToClose(function()
	Analytics.closing = true
	DataService.releaseAll()
end)
