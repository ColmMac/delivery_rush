--!strict
-- The only module that changes cash, XP or ownership.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CityData = require(Shared.CityData)
local GameConfig = require(Shared.GameConfig)
local Progression = require(Shared.Progression)
local VehicleConfig = require(Shared.VehicleConfig)

local DataService = require(script.Parent.DataService)
local Network = require(script.Parent.Network)

local EconomyService = {}

function EconomyService.createLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, name in { "Cash", "Deliveries" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = folder
	end
	folder.Parent = player
end

function EconomyService.pushProfile(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats:FindFirstChild("Cash") :: IntValue).Value = data.cash;
		(stats:FindFirstChild("Deliveries") :: IntValue).Value = data.deliveries
	end
	local level, into, needed = Progression.fromXP(data.xp)
	Network.send(player, "Profile", {
		cash = data.cash,
		level = level,
		xpInto = into,
		xpNeeded = needed,
		deliveries = data.deliveries,
		onTime = data.onTime,
		earned = data.earned,
		streak = data.streak,
		bestStreak = data.bestStreak,
		owned = data.owned,
		equipped = data.equipped,
	})
end

function EconomyService.level(player: Player): number
	local data = DataService.get(player)
	return if data then (Progression.fromXP(data.xp)) else 1
end

-- Highest vehicle tier and fastest top speed the player owns
function EconomyService.garageStats(player: Player): (number, number)
	local tier, top = 1, 0
	local data = DataService.get(player)
	if data then
		for id in data.owned do
			local stats = VehicleConfig.ById[id]
			tier = math.max(tier, stats.tier)
			top = math.max(top, stats.topSpeed)
		end
	end
	return tier, top
end

-- Called by DeliveryService once per validated completion.
function EconomyService.rewardDelivery(player: Player, cash: number, xp: number, onTime: boolean): (number, number)
	local data = DataService.get(player)
	if not data then
		return 1, 1
	end
	assert(cash >= 0 and cash < 1e7 and cash == cash, "bad reward")
	local before = Progression.fromXP(data.xp)
	data.cash += math.floor(cash)
	data.earned += math.floor(cash)
	data.xp += math.floor(xp)
	data.deliveries += 1
	if onTime then
		data.onTime += 1
		data.streak += 1
		data.bestStreak = math.max(data.bestStreak, data.streak)
	else
		data.streak = 0
	end
	EconomyService.pushProfile(player)
	return before, (Progression.fromXP(data.xp))
end

function EconomyService.breakStreak(player: Player)
	local data = DataService.get(player)
	if data and data.streak > 0 then
		data.streak = 0
		EconomyService.pushProfile(player)
	end
end

local function nearDealership(player: Player): boolean
	local character = player.Character
	local root = character and character.PrimaryPart
	if not root then
		return false
	end
	local dealer = CityData.Points.dealer
	local offset = Vector2.new(root.Position.X - dealer.x, root.Position.Z - dealer.z)
	return offset.Magnitude <= GameConfig.Dealership.BuyRadius
end

function EconomyService.buy(player: Player, id: unknown): (boolean, string?)
	local stats = if type(id) == "string" then VehicleConfig.ById[id] else nil
	local data = DataService.get(player)
	if not stats or not data then
		return false, "Unknown vehicle"
	end
	if data.owned[stats.id] then
		return false, "You already own this"
	end
	if not nearDealership(player) then
		return false, "Visit Rush Motors to buy vehicles"
	end
	if data.cash < stats.price then
		return false, "Not enough cash yet"
	end
	-- no yields between the check above and these writes, so double-clicks cannot double-spend
	data.cash -= stats.price
	data.owned[stats.id] = true
	data.equipped = stats.id
	EconomyService.pushProfile(player)
	task.spawn(DataService.save, player)
	return true, stats.name
end

Network.handle("BuyVehicle", 0.5, EconomyService.buy)

return EconomyService
