--!strict
-- The only module that changes cash, XP or ownership.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CityData = require(Shared.CityData)
local GameConfig = require(Shared.GameConfig)
local Progression = require(Shared.Progression)
local RankConfig = require(Shared.RankConfig)
local RewardConfig = require(Shared.RewardConfig)
local StyleConfig = require(Shared.StyleConfig)
local UnlockConfig = require(Shared.UnlockConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleStats = require(Shared.VehicleStats)

local Analytics = require(script.Parent.Analytics)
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
		sessions[player] = s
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

-- Called with every profile that is sent, after it has been sent
local profileListeners: { (Player, any) -> () } = {}
function EconomyService.onProfile(callback: (Player, any) -> ())
	table.insert(profileListeners, callback)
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
	if level >= GameConfig.Progression.MaxLevel then
		into, needed = into % RankConfig.StarXP, RankConfig.StarXP -- the bar now fills towards a star
	end
	local boughtCars = 0
	for _ in data.owned do
		boughtCars += 1
	end
	local profile = {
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
		styles = data.styles,
		passes = session(player).passes,
		lostStreak = session(player).lostStreak,
		introSeen = Analytics.hasReached(player, "Finished intro"),
		goalsDone = data.goalsDone,
		raidsEscaped = data.raidsEscaped,
		dailyClaimed = data.daily.day > 0,
		unlocks = data.unlocks,
		title = data.title,
		jobs = data.jobs,
		ranks = data.ranks,
		stars = data.stars,
		boughtCars = boughtCars,
		learned = data.learned,
	}
	Network.send(player, "Profile", profile)
	for _, listener in profileListeners do
		listener(player, profile)
	end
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

-- How well the best car bought pays. Gamepass cars are left out, so buying one never raises free rewards.
function EconomyService.bestPay(player: Player): number
	local data, best = DataService.get(player), 1
	for id in if data then data.owned else {} do
		best = math.max(best, VehicleConfig.ById[id].payBonus)
	end
	return best
end

-- Free cash that keeps its worth as the player's income grows
function EconomyService.scale(player: Player, cash: number?): number
	local factor = (1 + RewardConfig.LevelScale * (EconomyService.level(player) - 1)) * EconomyService.bestPay(player)
	return math.floor((cash or 0) * factor / 5 + 0.5) * 5
end

-- False if it was already theirs
function EconomyService.unlock(player: Player, id: string): boolean
	local data = DataService.get(player)
	if not data or data.unlocks[id] or not UnlockConfig.ById[id] then
		return false
	end
	data.unlocks[id] = true
	return true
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

-- False if there was nothing to bring back
function EconomyService.restoreStreak(player: Player): boolean
	local data = DataService.get(player)
	local s = session(player)
	if data and s.lostStreak > 0 then
		data.streak = math.max(data.streak, s.lostStreak)
		s.lostStreak = 0
		return true
	end
	return false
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
	elseif data.streak > 0 then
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
	Analytics.bought(player, stats.id)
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

-- `changes` maps slot keys to new values ("" takes the slot back to factory). All or nothing, one price.
function EconomyService.restyle(player: Player, id: unknown, changes: unknown): (boolean, string?)
	local data = DataService.get(player)
	if not data or type(id) ~= "string" or type(changes) ~= "table" or not EconomyService.owns(player, id) then
		return false, "You don't own that vehicle"
	end
	local current = data.styles[id] or {}
	local wanted = table.clone(current)
	local count = 0
	for key, value in changes :: any do
		count += 1
		local good = StyleConfig.clean(key, value)
		if not good or count > #StyleConfig.Slots or not StyleConfig.has(id, key) then
			return false, "That can't be fitted"
		end
		local lock = UnlockConfig.needed(key, good)
		if lock and not data.unlocks[lock.id] and current[key] ~= good then
			return false, "You haven't earned that one yet"
		end
		wanted[key] = if good == "" then nil else good
	end
	local cost, changed = StyleConfig.price(current, wanted)
	if #changed == 0 then
		return false, "Nothing to change"
	end
	if data.cash < cost then
		return false, "Not enough cash yet"
	end
	data.cash -= cost
	data.styles[id] = wanted
	EconomyService.pushProfile(player)
	return true
end

Network.handle("BuyVehicle", 0.5, EconomyService.buy)
Network.handle("BuyUpgrade", 0.15, EconomyService.upgrade)

return EconomyService
