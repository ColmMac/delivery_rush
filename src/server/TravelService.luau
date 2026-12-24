--!strict
--[[
	Unlocking other maps and moving players between them. Which map you are on is saved, so you come back to it after
	leaving the game or respawning. The client only names a map; level, cash and what you are doing are checked here.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MapConfig = require(Shared.MapConfig)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local DeliveryService = require(script.Parent.DeliveryService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local Network = require(script.Parent.Network)
local SpeedwayService = require(script.Parent.SpeedwayService)
local VehicleService = require(script.Parent.VehicleService)

local TravelService = {}
local moving = VehicleService.moving -- a reset has to wait until they arrive
local knownLevel: { [Player]: number } = {}

local function unlocked(data: DataService.SaveData, map: MapConfig.Map): boolean
	return map.price == 0 or data.maps[map.id] == true
end

function TravelService.unlock(player: Player, id: unknown): (boolean, string?)
	local data = DataService.get(player)
	local map = if type(id) == "string" then MapConfig.ById[id] else nil
	if not data or not map then
		return false, "Unknown map"
	elseif unlocked(data, map) then
		return false, "Already unlocked"
	elseif EconomyService.level(player) < map.level then
		return false, `Reach level {map.level} first`
	elseif not EconomyService.spend(player, map.price) then
		return false, "Not enough cash"
	end
	data.maps[map.id] = true
	Analytics.custom(player, "MapUnlocked", EconomyService.level(player), map.id)
	EconomyService.pushProfile(player)
	return true
end

-- Puts the character at the arrival point of the map in their save
local function place(player: Player, map: MapConfig.Map): boolean
	pcall(function()
		player:RequestStreamAroundAsync(Vector3.new(map.arrive.x, 4, map.arrive.z), 5)
	end)
	local character = player.Character
	if not player.Parent or not character or not character.PrimaryPart then
		return false
	end
	character:PivotTo(CFrame.new(map.arrive.x, 4, map.arrive.z))
	return true
end

function TravelService.travel(player: Player, id: unknown): (boolean, string?)
	local data = DataService.get(player)
	local map = if type(id) == "string" then MapConfig.ById[id] else nil
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not map or moving[player] then
		return false, "Try again in a moment"
	elseif not unlocked(data, map) then
		return false, "Unlock this map first"
	elseif data.map == map.id then
		return false, "You are already here"
	elseif DeliveryService.isBusy(player) then
		return false, "Finish your delivery first"
	elseif SpeedwayService.isRunning(player) then
		return false, "Finish your time trial first"
	elseif not humanoid or humanoid.Health <= 0 then
		return false, "Respawn first"
	end
	moving[player] = true
	VehicleService.remove(player)
	task.wait(0.15) -- the player's own computer has to let go of the seat before the character can be moved
	local before = data.map
	data.map = map.id
	local ok, placed = pcall(place, player, map)
	if ok and placed then
		VehicleService.callEquipped(player, true)
	else
		data.map = before
	end
	moving[player] = nil
	if not player.Parent then
		return false, "Left the game"
	end
	EconomyService.pushProfile(player)
	DeliveryService.arrived(player)
	EventService.arrived(player)
	if not (ok and placed) then
		VehicleService.callEquipped(player, true)
		return false, "Respawn first"
	end
	Analytics.custom(player, "Travelled", 1, map.id)
	return true
end

-- Characters always appear in Pinebrook. Someone who was working elsewhere is taken back there.
function TravelService.spawned(player: Player)
	local data = DataService.get(player)
	local root = player.Character and player.Character.PrimaryPart
	if data and root and MapConfig.at(root.Position.X).id ~= data.map then
		place(player, MapConfig.ById[data.map])
	end
end

function TravelService.removePlayer(player: Player)
	moving[player], knownLevel[player] = nil, nil
end

function TravelService.start()
	Network.handle("UnlockMap", 1, TravelService.unlock)
	Network.handle("Travel", 2, TravelService.travel)
	-- say so once, on the level that opens a map
	EconomyService.onProfile(function(player, profile)
		local before = knownLevel[player]
		knownLevel[player] = profile.level
		for _, map in MapConfig.List do
			if before and before < map.level and profile.level >= map.level and not profile.maps[map.id] then
				Network.send(player, "Notice", { icon = "pin", title = `You can now unlock {map.name}`, body = "Open the map to go there", tone = "good" })
			end
		end
	end)
end

return TravelService
