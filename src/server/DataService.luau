--!strict
--[[
	Player saves with session locking.

	* UpdateAsync everywhere, so two servers can never interleave writes.
	* A lock (job id + timestamp) stops a new server loading data the old one has not finished saving.
	* If loading fails the player can still play, but on a throwaway profile that is NEVER written back,
	  so an outage cannot wipe anyone's progress.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CareerConfig = require(Shared.CareerConfig)
local DepotConfig = require(Shared.DepotConfig)
local GameConfig = require(Shared.GameConfig)
local PaintConfig = require(Shared.PaintConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local StyleConfig = require(Shared.StyleConfig)
local TutorialConfig = require(Shared.TutorialConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleStats = require(Shared.VehicleStats)
local Config = GameConfig.Data

export type SaveData = {
	version: number,
	cash: number,
	xp: number,
	deliveries: number,
	onTime: number,
	earned: number,
	streak: number,
	bestStreak: number,
	owned: { [string]: boolean },
	equipped: string,
	upgrades: { [string]: { [string]: number } },
	paints: { [string]: number },
	boostLeft: number, -- seconds of 2x cash, only spent while playing
	daily: { day: number, index: number }, -- UTC day last claimed, calendar slot last claimed
	playtime: { day: number, seconds: number, claimed: { boolean } },
	quests: { day: number, week: number, list: { { id: string, progress: number, claimed: boolean } } },
	depot: { couriers: number, banked: number, seen: number },
	tutorial: number, -- current step in TutorialConfig; Done when finished or skipped
	onboarding: number, -- furthest onboarding step already sent to analytics
	stats: { [string]: number }, -- lifetime totals behind the badges
	badges: { [string]: number }, -- tier already paid out, 1-3
	title: string, -- badge worn as a title, or ""
	mastery: { [string]: number }, -- deliveries with each car
	regulars: { [string]: number }, -- pickups from each business
	cosmetics: { [string]: boolean },
	style: { [string]: string }, -- what is worn in each slot, "" for nothing
	week: { id: number, cash: number },
	settings: { [string]: boolean },
	receipts: { string }, -- recent PurchaseIds, so a purchase is granted exactly once
}
export type Profile = { data: SaveData, persistent: boolean }

local DataService = {}
local profiles: { [Player]: Profile } = {}
local SESSION = if game.JobId ~= "" then game.JobId else `studio-{math.random(1, 1e9)}`

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.StoreName)
	end)
	if ok then
		store = result
	else
		warn("[Data] DataStore unavailable, progress will not be saved:", result)
	end
end

local function default(): SaveData
	return {
		version = 1,
		cash = GameConfig.StartingCash,
		xp = 0,
		deliveries = 0,
		onTime = 0,
		earned = 0,
		streak = 0,
		bestStreak = 0,
		owned = { [GameConfig.StarterVehicle] = true },
		equipped = GameConfig.StarterVehicle,
		upgrades = {},
		paints = {},
		boostLeft = 0,
		daily = { day = 0, index = 0 },
		playtime = { day = 0, seconds = 0, claimed = {} },
		quests = { day = 0, week = 0, list = {} },
		depot = { couriers = 0, banked = 0, seen = 0 },
		tutorial = 1,
		onboarding = 0,
		stats = {},
		badges = {},
		title = "",
		mastery = {},
		regulars = {},
		cosmetics = {},
		style = { Glow = "", Trail = "", Horn = "" },
		week = { id = 0, cash = 0 },
		settings = { music = true },
		receipts = {},
	}
end

local function whole(value: any, max: number): number
	return if type(value) == "number" and value == value then math.clamp(math.floor(value), 0, max) else 0
end

-- Never trust stored data blindly: fill gaps, drop unknown vehicles, repair bad numbers.
function DataService.reconcile(raw: any): SaveData
	local data = default()
	if type(raw) ~= "table" then
		return data
	end
	for key, fallback in data :: any do
		local value = raw[key]
		if type(fallback) == "number" and type(value) == "number" and value == value and math.abs(value) < 1e15 then
			(data :: any)[key] = math.max(0, math.floor(value))
		end
	end
	if raw.tutorial == nil and data.deliveries > 0 then
		data.tutorial = TutorialConfig.Done -- played before the tutorial existed
	end
	data.tutorial = math.clamp(data.tutorial, 1, TutorialConfig.Done)
	if type(raw.owned) == "table" then
		for id, has in raw.owned do
			if has and VehicleConfig.ById[id] then
				data.owned[id] = true
			end
		end
	end
	if type(raw.equipped) == "string" and data.owned[raw.equipped] then
		data.equipped = raw.equipped
	end
	for id, levels in if type(raw.upgrades) == "table" then raw.upgrades else {} do
		if VehicleConfig.ById[id] and type(levels) == "table" then
			data.upgrades[id] = {}
			for _, part in VehicleStats.UpgradeOrder do
				data.upgrades[id][part] = whole(levels[part], VehicleStats.MaxUpgrade)
			end
		end
	end
	for id, index in if type(raw.paints) == "table" then raw.paints else {} do
		if VehicleConfig.ById[id] then
			data.paints[id] = whole(index, #PaintConfig)
		end
	end
	if type(raw.daily) == "table" then
		data.daily = { day = whole(raw.daily.day, 1e6), index = whole(raw.daily.index, 7) }
	end
	if type(raw.playtime) == "table" then
		data.playtime.day = whole(raw.playtime.day, 1e6)
		data.playtime.seconds = whole(raw.playtime.seconds, 86400)
		for i = 1, 12 do
			-- dense booleans: DataStores mangle sparse arrays
			data.playtime.claimed[i] = type(raw.playtime.claimed) == "table" and raw.playtime.claimed[i] == true
		end
	end
	if type(raw.quests) == "table" and type(raw.quests.list) == "table" then
		data.quests.day, data.quests.week = whole(raw.quests.day, 1e6), whole(raw.quests.week, 1e6)
		for _, quest in raw.quests.list do
			if type(quest) == "table" and type(quest.id) == "string" then
				table.insert(data.quests.list, { id = quest.id, progress = whole(quest.progress, 1e9), claimed = quest.claimed == true })
			end
		end
	end
	if type(raw.depot) == "table" then
		data.depot = {
			couriers = whole(raw.depot.couriers, DepotConfig.MaxCouriers), banked = whole(raw.depot.banked, 1e6), seen = whole(raw.depot.seen, 1e11),
		}
	end
	local function counts(name: string, known: { [string]: any }, max: number)
		for id, value in if type(raw[name]) == "table" then raw[name] else {} do
			local n = whole(value, max)
			if known[id] and n > 0 then
				(data :: any)[name][id] = n
			end
		end
	end
	counts("badges", CareerConfig.BadgeById, 3)
	counts("mastery", VehicleConfig.ById, 1e9)
	counts("regulars", RoadNetwork.LocationById, 1e9)
	if type(raw.stats) == "table" then
		for _, badge in CareerConfig.Badges do
			local value = raw.stats[badge.stat]
			if type(value) == "number" and value == value and value > 0 and value < 1e15 then
				data.stats[badge.stat] = value
			end
		end
	else -- a save from before badges: count what it already knows
		data.stats = { deliveries = data.deliveries, onTime = data.onTime, cash = data.earned, bestStreak = data.bestStreak, cars = -1 }
		for _ in data.owned do
			data.stats.cars += 1
		end
		for _, levels in data.upgrades do
			for _, level in levels do
				data.stats.upgrades = (data.stats.upgrades or 0) + level
			end
		end
	end
	if type(raw.title) == "string" and data.badges[raw.title] then
		data.title = raw.title
	end
	for id, has in if type(raw.cosmetics) == "table" then raw.cosmetics else {} do
		if has == true and StyleConfig.ById[id] then
			data.cosmetics[id] = true
		end
	end
	for slot in data.style do
		local item = if type(raw.style) == "table" then StyleConfig.ById[raw.style[slot]] else nil
		if item and item.slot == slot and (data.cosmetics[item.id] or (item.badge and (data.badges[item.badge] or 0) >= 3)) then
			data.style[slot] = item.id
		end
	end
	if type(raw.week) == "table" then
		data.week = { id = whole(raw.week.id, 1e6), cash = whole(raw.week.cash, 1e12) }
	end
	for name in data.settings do
		if type(raw.settings) == "table" and type(raw.settings[name]) == "boolean" then
			data.settings[name] = raw.settings[name]
		end
	end
	for _, receipt in if type(raw.receipts) == "table" then raw.receipts else {} do
		if type(receipt) == "string" then
			table.insert(data.receipts, receipt)
		end
	end
	return data
end

local function key(player: Player): string
	return `Player_{player.UserId}`
end

local function tryLoad(player: Player): (string, SaveData?)
	assert(store, "DataStore unavailable")
	local status, data = "error", nil :: SaveData?
	local ok, err = pcall(function()
		(store :: any):UpdateAsync(key(player), function(old)
			old = if type(old) == "table" then old else {}
			local lock = old.lock
			if lock and lock.id ~= SESSION and os.time() - (lock.time or 0) < Config.LockTimeout then
				status = "locked"
				return nil -- abort the write
			end
			data = DataService.reconcile(old.data)
			status = "ok"
			return { data = data, lock = { id = SESSION, time = os.time() } }
		end)
	end)
	if not ok then
		warn(`[Data] load failed for {player.Name}: {err}`)
		return "error", nil
	end
	return status, data
end

function DataService.load(player: Player): Profile?
	local data: SaveData? = nil
	if store then
		for attempt = 1, Config.LockRetries do
			local status, result = tryLoad(player)
			if status == "ok" then
				data = result
				break
			end
			if not player.Parent then
				return nil
			end
			if status == "error" and RunService:IsStudio() then
				break -- API access is probably switched off; don't make every test wait for retries
			end
			if attempt < Config.LockRetries then
				task.wait(Config.LockRetryDelay)
			end
		end
	end
	if not player.Parent then
		-- left while we were loading: hand the lock straight back
		if data then
			DataService.write(player, data, true)
		end
		return nil
	end
	local profile: Profile = { data = data or default(), persistent = data ~= nil }
	profiles[player] = profile
	return profile
end

function DataService.write(player: Player, data: SaveData, release: boolean): boolean
	if not store then
		return false
	end
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			(store :: any):UpdateAsync(key(player), function(old)
				if type(old) == "table" and old.lock and old.lock.id ~= SESSION then
					return nil -- another server owns this save now
				end
				return { data = data, lock = if release then nil else { id = SESSION, time = os.time() } }
			end)
		end)
		if ok then
			return true
		end
		warn(`[Data] save attempt {attempt} failed for {player.Name}: {err}`)
		task.wait(attempt)
	end
	return false
end

function DataService.get(player: Player): SaveData?
	local profile = profiles[player]
	return profile and profile.data
end

function DataService.waitForProfile(player: Player, timeout: number): Profile?
	local deadline = os.clock() + timeout
	while not profiles[player] and player.Parent and os.clock() < deadline do
		task.wait(0.1)
	end
	return profiles[player]
end

function DataService.save(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.persistent and DataService.write(player, profile.data, false)
end

function DataService.release(player: Player)
	local profile = profiles[player]
	profiles[player] = nil
	if profile and profile.persistent then
		DataService.write(player, profile.data, true)
	end
end

function DataService.releaseAll()
	local pending = 0
	for player in profiles do
		pending += 1
		task.spawn(function()
			DataService.release(player)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end

task.spawn(function()
	while true do
		task.wait(Config.AutosaveInterval)
		for _, player in Players:GetPlayers() do
			task.spawn(DataService.save, player)
		end
	end
end)

return DataService
