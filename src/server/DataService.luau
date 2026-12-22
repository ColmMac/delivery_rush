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

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local VehicleConfig = require(Shared.VehicleConfig)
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
	}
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
	return data
end

local function key(player: Player): string
	return `Player_{player.UserId}`
end

local function tryLoad(player: Player): (string, SaveData?)
	assert(store)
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
