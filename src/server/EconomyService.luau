--!strict
-- The only module that changes cash, XP or ownership.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MonetizationConfig = require(Shared.MonetizationConfig)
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

-- Session-only state: gamepasses are re-checked with Roblox every join, never saved. (Gifted ones are: data.shop.gifted.)
-- kept: the passes that are really theirs, not on a free trial
type Session = { passes: { [string]: boolean }, kept: { [string]: boolean }, passVehicles: { [string]: boolean }, lostStreak: number }
local sessions: { [Player]: Session } = {}

local function session(player: Player): Session
	local s = sessions[player]
	if not s then
		s = { passes = {}, kept = {}, passVehicles = {}, lostStreak = 0 }
		sessions[player] = s
	end
	return s
end

function EconomyService.removePlayer(player: Player)
	sessions[player] = nil
end

function EconomyService.setPass(player: Player, key: string, vehicle: string?, trial: boolean?)
	local s = session(player)
	local item = MonetizationConfig.ByKey[key]
	local keys = if item and item.gives then table.clone(item.gives) else {}
	table.insert(keys, key)
	for _, each in keys do
		s.passes[each] = true
		if not trial then
			s.kept[each] = true
		end
	end
	if vehicle then
		session(player).passVehicles[vehicle] = true
	end
end

function EconomyService.hasPass(player: Player, key: string): boolean
	return session(player).passes[key] == true
end

-- Theirs for good, so there is no point in giving it to them
function EconomyService.keeps(player: Player, key: string): boolean
	local kept, item = session(player).kept, MonetizationConfig.ByKey[key]
	if kept[key] then
		return true
	end
	for _, inside in if item and item.gives then item.gives else {} do
		if not kept[inside] then
			return false
		end
	end
	return item ~= nil and item.gives ~= nil
end

-- A subscription that has run out
function EconomyService.clearPass(player: Player, key: string)
	session(player).passes[key], session(player).kept[key] = nil, nil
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
		looks = data.looks,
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
		maps = data.maps,
		map = data.map,
		plate = data.shop.plate,
		horn = data.shop.horn,
		track = data.shop.track,
		bestPay = EconomyService.bestPay(player),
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

-- How well the best car bought pays. Gamepass cars are left out, so buying one never raises free rewards.
function EconomyService.bestPay(player: Player): number
	local data, best = DataService.get(player), 1
	for id in if data then data.owned else {} do
		best = math.max(best, VehicleConfig.ById[id].payBonus)
	end
	return best
end

-- What a car adds to the pay. One bought with Robux keeps up with the best car bought with cash, so it never falls behind.
function EconomyService.payBonus(player: Player, id: string): number
	local stats = VehicleConfig.ById[id]
	return if stats.pass then math.max(stats.payBonus, EconomyService.bestPay(player)) else stats.payBonus
end

-- Pays level-up cash and tells the client when the level changed
local function checkLevel(player: Player, data: DataService.SaveData, before: number)
	local after = Progression.fromXP(data.xp)
	if after > before then
		local bonus = 0
		for level = before + 1, after do
			bonus += RewardConfig.levelUp(level, EconomyService.bestPay(player))
		end
		data.cash += bonus
		Network.send(player, "LevelUp", { level = after, cash = bonus })
	end
end

-- Free cash that keeps its worth as the player's income grows
function EconomyService.scale(player: Player, cash: number?): number
	return math.floor(RewardConfig.scale(cash or 0, EconomyService.level(player), EconomyService.bestPay(player)) / 5 + 0.5) * 5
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

-- False, and nothing is taken, if there is not enough. The caller sends the profile.
function EconomyService.spend(player: Player, cash: number): boolean
	local data = DataService.get(player)
	if not data or data.cash < cash then
		return false
	end
	data.cash -= cash
	return true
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
	if data.cash < stats.price then
		return false, "Not enough cash yet"
	end
	-- no yields between the check above and these writes, so double-clicks cannot double-spend
	data.cash -= stats.price
	data.owned[stats.id] = true
	data.equipped = stats.id
	Analytics.bought(player, "Car", stats.id, stats.price)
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
		return false, "That part is already the best there is"
	end
	local cost = VehicleStats.upgradeCost(id, level + 1)
	if data.cash < cost then
		return false, "Not enough cash yet"
	end
	data.cash -= cost
	levels[part] = level + 1
	data.upgrades[id] = levels
	Analytics.bought(player, "Part", `{part} {level + 1}`, cost)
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
		local pass = StyleConfig.passFor(key, good)
		if pass and not EconomyService.hasPass(player, pass) and current[key] ~= good then
			return false, "That one is in the shop"
		end
		wanted[key] = if good == "" then nil else good
	end
	local cost, changed = StyleConfig.price(current, wanted, data.looks)
	if #changed == 0 then
		return false, "Nothing to change"
	end
	if data.cash < cost then
		return false, "Not enough cash yet"
	end
	data.cash -= cost
	data.styles[id] = wanted
	StyleConfig.keep(data.looks, wanted)
	if cost > 0 then -- going back to one that was paid for is free
		Analytics.bought(player, "Look", changed[1], cost)
	end
	EconomyService.pushProfile(player)
	return true
end

Network.handle("BuyUpgrade", 0.15, EconomyService.upgrade)

return EconomyService
