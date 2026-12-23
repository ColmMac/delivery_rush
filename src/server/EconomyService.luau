--!strict
-- The only module that changes cash, XP or ownership.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CityData = require(Shared.CityData)
local GameConfig = require(Shared.GameConfig)
local CosmeticConfig = require(Shared.CosmeticConfig)
local PaintConfig = require(Shared.PaintConfig)
local Progression = require(Shared.Progression)
local RewardConfig = require(Shared.RewardConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleStats = require(Shared.VehicleStats)

local DataService = require(script.Parent.DataService)
local Network = require(script.Parent.Network)

local EconomyService = {}

-- Session-only state: gamepasses are re-checked with Roblox every join, never saved
type Session = { passes: { [string]: boolean }, passVehicles: { [string]: boolean }, lostStreak: number }
local sessions: { [Player]: Session } = {}

local function session(player: Player): Session
	local s = sessions[player]
	if not s then
		s = { passes = {}, passVehicles = {}, lostStreak = 0 }
		if player.Parent then
			sessions[player] = s -- late callbacks must not bring back a player who has left
		end
	end
	return s
end

function EconomyService.removePlayer(player: Player)
	sessions[player] = nil
end

function EconomyService.setPass(player: Player, key: string, vehicle: string?)
	session(player).passes[key] = true
	if vehicle then
		session(player).passVehicles[vehicle] = true
	end
end

function EconomyService.hasPass(player: Player, key: string): boolean
	return session(player).passes[key] == true
end

function EconomyService.owns(player: Player, id: string): boolean
	local data = DataService.get(player)
	return data ~= nil and (data.owned[id] == true or session(player).passVehicles[id] == true)
end

local function ownedSet(player: Player): { [string]: boolean }
	local data = DataService.get(player)
	local owned = if data then table.clone(data.owned) else {}
	for id in session(player).passVehicles do
		owned[id] = true
	end
	return owned
end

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
		owned = ownedSet(player),
		equipped = data.equipped,
		upgrades = data.upgrades,
		paints = data.paints,
		glows = data.glows,
		muted = data.muted == 1,
		milestones = data.milestones,
		passes = session(player).passes,
		lostStreak = session(player).lostStreak,
	})
end

function EconomyService.level(player: Player): number
	local data = DataService.get(player)
	return if data then (Progression.fromXP(data.xp)) else 1
end

-- Highest vehicle tier and fastest top speed the player owns
function EconomyService.garageStats(player: Player): (number, number)
	local tier, top = 1, 0
	for id in ownedSet(player) do
		local stats = VehicleConfig.ById[id]
		tier = math.max(tier, stats.tier)
		top = math.max(top, stats.topSpeed)
	end
	return tier, top
end

-- Pays level-up cash and tells the client when the level changed
local function checkLevel(player: Player, data: DataService.SaveData, before: number)
	local after = Progression.fromXP(data.xp)
	if after > before then
		local bonus = 0
		for level = before + 1, after do
			bonus += RewardConfig.LevelUpCash * level
		end
		data.cash += bonus
		Network.send(player, "LevelUp", { level = after, cash = bonus })
	end
end

-- Quest, calendar and crate rewards
function EconomyService.grant(player: Player, cash: number, xp: number)
	local data = DataService.get(player)
	if data then
		local before = Progression.fromXP(data.xp)
		data.cash += math.max(0, math.floor(cash))
		data.xp += math.max(0, math.floor(xp))
		checkLevel(player, data, before)
		EconomyService.pushProfile(player)
	end
end

function EconomyService.restoreStreak(player: Player)
	local data = DataService.get(player)
	local s = session(player)
	if data and s.lostStreak > 0 then
		data.streak = math.max(data.streak, s.lostStreak)
		s.lostStreak = 0
	end
end

-- Called by DeliveryService once per validated completion.
function EconomyService.rewardDelivery(player: Player, cash: number, xp: number, onTime: boolean)
	local data = DataService.get(player)
	if not data then
		return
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
		session(player).lostStreak = 0
		data.bestStreak = math.max(data.bestStreak, data.streak)
	else
		session(player).lostStreak = data.streak
		data.streak = 0
	end
	checkLevel(player, data, before)
	EconomyService.pushProfile(player)
end

function EconomyService.breakStreak(player: Player)
	local data = DataService.get(player)
	if data and data.streak > 0 then
		session(player).lostStreak = data.streak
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
	if EconomyService.owns(player, stats.id) then
		return false, "You already own this"
	end
	if stats.pass then
		return false, "This one is a gamepass exclusive"
	end
	if stats.level and EconomyService.level(player) < stats.level then
		return false, `Reach level {stats.level} to buy this`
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
	-- it is equipped when it is first driven: the old car is still the one outside
	EconomyService.pushProfile(player)
	task.spawn(DataService.save, player)
	return true, stats.name
end

function EconomyService.upgrade(player: Player, id: unknown, part: unknown): (boolean, string?)
	local data = DataService.get(player)
	if not data or type(id) ~= "string" or type(part) ~= "string" or not VehicleStats.Upgrades[part] or not EconomyService.owns(player, id) then
		return false, "You don't own that vehicle"
	end
	local levels = data.upgrades[id] or {}
	local level = levels[part] or 0
	if level >= VehicleStats.MaxUpgrade then
		return false, "Already maxed out"
	end
	local cost = VehicleStats.upgradeCost(id, level + 1)
	if data.cash < cost then
		return false, "Not enough cash yet"
	end
	data.cash -= cost
	levels[part] = level + 1
	data.upgrades[id] = levels
	EconomyService.pushProfile(player)
	return true
end

function EconomyService.paint(player: Player, id: unknown, index: unknown): (boolean, string?)
	local data = DataService.get(player)
	if not data or type(id) ~= "string" or type(index) ~= "number" or not PaintConfig[index] or not EconomyService.owns(player, id) then
		return false, "You don't own that vehicle"
	end
	if not CosmeticConfig.unlocked(PaintConfig[index], data.milestones) then
		return false, "Reach its milestone first"
	end
	if data.paints[id] == index then
		return false, "Already that colour"
	end
	if data.cash < GameConfig.ResprayCost then
		return false, "Not enough cash yet"
	end
	data.cash -= GameConfig.ResprayCost
	data.paints[id] = index
	EconomyService.pushProfile(player)
	return true
end

-- Underglow is free once its milestone is claimed; 0 switches it off
function EconomyService.glow(player: Player, id: unknown, index: unknown): (boolean, string?)
	local data = DataService.get(player)
	if not data or type(id) ~= "string" or type(index) ~= "number" or not EconomyService.owns(player, id) then
		return false, "You don't own that vehicle"
	end
	local glow = CosmeticConfig.Glows[index]
	if index ~= 0 and (not glow or not CosmeticConfig.unlocked(glow, data.milestones)) then
		return false, "Reach its milestone first"
	end
	data.glows[id] = index
	EconomyService.pushProfile(player)
	return true
end

Network.handle("SetMuted", 0.3, function(player, muted)
	local data = DataService.get(player)
	if data and type(muted) == "boolean" then
		data.muted = if muted then 1 else 0
		return true
	end
	return false
end)
Network.handle("BuyVehicle", 0.5, EconomyService.buy)
Network.handle("BuyUpgrade", 0.15, EconomyService.upgrade)

return EconomyService
