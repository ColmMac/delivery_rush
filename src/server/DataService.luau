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
local DepotConfig = require(Shared.DepotConfig)
local GameConfig = require(Shared.GameConfig)
local CosmeticConfig = require(Shared.CosmeticConfig)
local MilestoneConfig = require(Shared.MilestoneConfig)
local PaintConfig = require(Shared.PaintConfig)
local SightConfig = require(Shared.SightConfig)
local SprintConfig = require(Shared.SprintConfig)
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
	weekly: { week: number, earned: number }, -- leaderboard score
	shiftBest: number, -- most drops in one Rush Shift
	sprint: { week: number, best: number, medal: number }, -- City Sprint this week; best is in hundredths of a second
	muted: number, -- 1 when the player switched sound off
	shiftReady: number, -- server time when the next Rush Shift may start
	stats: { [string]: number }, -- lifetime totals used by milestones
	milestones: { [string]: number }, -- tiers claimed
	glows: { [string]: number }, -- underglow by vehicle
	sights: { [string]: boolean }, -- landmarks found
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
		weekly = { week = 0, earned = 0 },
		shiftBest = 0,
		muted = 0,
		shiftReady = 0,
		sprint = { week = 0, best = 0, medal = 0 },
		stats = {},
		milestones = {},
		glows = {},
		sights = {},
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
	for id, index in if type(raw.glows) == "table" then raw.glows else {} do
		if VehicleConfig.ById[id] then
			data.glows[id] = whole(index, #CosmeticConfig.Glows)
		end
	end
	for stat, amount in if type(raw.stats) == "table" then raw.stats else {} do
		if MilestoneConfig.Stats[stat] then
			data.stats[stat] = whole(amount, 1e12)
		end
	end
	for id, tier in if type(raw.milestones) == "table" then raw.milestones else {} do
		local milestone = MilestoneConfig.ById[id]
		if milestone then
			data.milestones[id] = whole(tier, #milestone.tiers)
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
			couriers = whole(raw.depot.couriers, DepotConfig.MaxCouriers),
			banked = whole(raw.depot.banked, 1e6),
			seen = whole(raw.depot.seen, 1e11),
		}
	end
	for id, found in if type(raw.sights) == "table" then raw.sights else {} do
		if SightConfig.ById[id] and found == true then
			data.sights[id] = true
		end
	end
	if type(raw.sprint) == "table" then
		data.sprint = { week = whole(raw.sprint.week, 1e6), best = whole(raw.sprint.best, 1e6), medal = whole(raw.sprint.medal, #SprintConfig.Medals) }
	end
	if type(raw.weekly) == "table" then
		data.weekly = { week = whole(raw.weekly.week, 1e6), earned = whole(raw.weekly.earned, 1e12) }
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

-- True only when the data really reached the store. A save with no lock, or somebody else's, is not ours to write.
function DataService.write(player: Player, data: SaveData, release: boolean): boolean
	if not store then
		return false
	end
	for attempt = 1, 3 do
		local owned = false
		local ok, err = pcall(function()
			(store :: any):UpdateAsync(key(player), function(old)
				owned = type(old) == "table" and old.lock ~= nil and old.lock.id == SESSION
				if not owned then
					return nil
				end
				return { data = data, lock = if release then nil else { id = SESSION, time = os.time() } }
			end)
		end)
		if ok then
			if not owned then
				warn(`[Data] {player.Name}'s save is no longer held by this server, so it was left alone`)
			end
			return owned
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

function DataService.persistent(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.persistent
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
			task.wait(0.25) -- spread the requests out
		end
	end
end)

return DataService
