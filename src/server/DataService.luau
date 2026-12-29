--!strict
--[[
	Player saves with session locking.

	* UpdateAsync everywhere, so two servers can never interleave writes.
	* A lock (job id + timestamp) stops a new server loading data the old one has not finished saving.
	* Every save names its player, so that Roblox can find what to delete when somebody asks to be forgotten.
	* If loading fails the player can still play, but on a throwaway profile that is NEVER written back,
	  so an outage cannot wipe anyone's progress.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BookConfig = require(Shared.BookConfig)
local DeliveryConfig = require(Shared.DeliveryConfig)
local DepotConfig = require(Shared.DepotConfig)
local EventConfig = require(Shared.EventConfig)
local GameConfig = require(Shared.GameConfig)
local HornConfig = require(Shared.HornConfig)
local MapConfig = require(Shared.MapConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)
local NumberPlates = require(Shared.NumberPlates)
local RankConfig = require(Shared.RankConfig)
local RewardConfig = require(Shared.RewardConfig)
local SettingsConfig = require(Shared.SettingsConfig)
local StyleConfig = require(Shared.StyleConfig)
local TutorialConfig = require(Shared.TutorialConfig)
local UnlockConfig = require(Shared.UnlockConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleStats = require(Shared.VehicleStats)
local Config = GameConfig.Data

export type Shop = {
	starter: boolean, -- the Starter Pack has paid out
	gifted: { [string]: boolean }, -- gamepasses that came as a gift: Roblox knows nothing of those
	got: { string }, -- the last gifts taken in, so none is ever handed over twice
	giving: { [string]: { to: number, name: string, note: number } }, -- who the next gift of each kind is for
	events: { string }, -- town events paid for that have not started yet
	plate: string, -- words on the number plates, "" for the car's own
	horn: string, -- HornConfig key
	adDay: number, -- UTC day of the last ad, and how many that day
	ads: number,
	clubDay: number, -- UTC day of the last Courier Club pay packet
	track: number, -- steps of the cash track taken
}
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
	styles: { [string]: { [string]: string | number } }, -- per car, see StyleConfig
	looks: { [string]: boolean }, -- every look ever bought, by StyleConfig.lookId
	boostLeft: number, -- seconds of 2x cash, only spent while playing
	daily: { day: number, index: number }, -- UTC day last claimed, calendar slot last claimed
	playtime: { day: number, seconds: number, claimed: { boolean } },
	bestDelivery: number, -- most cash one delivery has paid
	quests: { day: number, week: number, swapped: number, list: { { id: string, progress: number, claimed: boolean, goal: number? } } }, -- swapped: UTC day of the last swap; goal: fixed when given, if it scales
	depot: { couriers: number, banked: number, seen: number },
	funnel: number, -- onboarding steps reported so far (Analytics)
	funnelSeen: number, -- bit per onboarding step the player has done, in any order
	goalsDone: number, -- starter goals paid out (GoalConfig)
	learned: { [string]: boolean }, -- driving skills done at least once (TutorialConfig)
	raidsEscaped: number,
	eventIn: number, -- deliveries until something happens on the way (EventConfig.Personal)
	shift: { week: number, stamps: number, day: number }, -- weekly card, UTC day of the last stamp
	unlocks: { [string]: boolean }, -- UnlockConfig ids
	title: string, -- unlock id shown over the player's head, or ""
	jobs: { [string]: number }, -- deliveries by type
	ranks: { [string]: number }, -- rank already paid, per RankConfig track
	stars: number, -- courier stars already paid
	book: { visits: { [string]: number }, paid: { [string]: boolean }, regular: number }, -- regular: UTC day last served
	-- today: deliveries counted that day. pass: has the paid track, paid out up to passTier. spare: passes kept for later seasons
	season: { id: number, points: number, tier: number, day: number, today: number, pass: boolean, passTier: number, spare: number },
	speedway: { week: number, best: number, medal: number }, -- best lap in hundredths of a second, this week's medal
	maps: { [string]: boolean }, -- MapConfig ids that were bought
	map: string, -- the one the player is working in
	lastDay: number, -- UTC day last seen, and how many different days they have played
	daysPlayed: number,
	settings: { [string]: any }, -- see SettingsConfig
	shop: Shop,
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
		version = 2,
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
		styles = {},
		looks = {},
		boostLeft = 0,
		daily = { day = 0, index = 0 },
		playtime = { day = 0, seconds = 0, claimed = {} },
		bestDelivery = 0,
		quests = { day = 0, week = 0, swapped = 0, list = {} },
		depot = { couriers = 0, banked = 0, seen = 0 },
		funnel = 0,
		funnelSeen = 0,
		goalsDone = 0,
		learned = {},
		raidsEscaped = 0,
		eventIn = EventConfig.Personal.Every[1],
		shift = { week = 0, stamps = 0, day = 0 },
		unlocks = {},
		title = "",
		jobs = {},
		ranks = {},
		stars = 0,
		book = { visits = {}, paid = {}, regular = 0 },
		season = { id = 0, points = 0, tier = 0, day = 0, today = 0, pass = false, passTier = 0, spare = 0 },
		speedway = { week = 0, best = 0, medal = 0 },
		maps = {},
		map = MapConfig.Home.id,
		lastDay = 0,
		daysPlayed = 0,
		settings = SettingsConfig.clean(nil),
		shop = {
			starter = false,
			gifted = {},
			got = {},
			giving = {},
			events = {},
			plate = "",
			horn = HornConfig.List[1].key,
			adDay = 0,
			ads = 0,
			clubDay = 0,
			track = 0,
		},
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
	local equipped = if type(raw.equipped) == "string" then VehicleConfig.ById[raw.equipped] else nil
	if equipped and (data.owned[raw.equipped] or equipped.pass) then -- a pass is checked again before the car is used
		data.equipped = raw.equipped
	end
	data.settings = SettingsConfig.clean(raw.settings)
	local version = if type(raw.version) == "number" then raw.version else 1
	data.version = default().version
	for id, levels in if type(raw.upgrades) == "table" then raw.upgrades else {} do
		if VehicleConfig.ById[id] and type(levels) == "table" then
			data.upgrades[id] = {}
			for _, part in VehicleStats.UpgradeOrder do
				local level = whole(levels[part], 5)
				-- version 1 counted five small levels; parts now come in three stages
				data.upgrades[id][part] = if version < 2 then VehicleStats.fromLevels(level) else math.min(level, VehicleStats.MaxUpgrade)
			end
		end
	end
	-- saves from before customisation only hold a paint number per car
	for id, index in if type(raw.paints) == "table" then raw.paints else {} do
		local paint = StyleConfig.fromPaintIndex(index)
		if VehicleConfig.ById[id] and paint then
			data.styles[id] = { paint = paint }
		end
	end
	for id, style in if type(raw.styles) == "table" then raw.styles else {} do
		if VehicleConfig.ById[id] then
			data.styles[id] = StyleConfig.cleanAll(style)
		end
	end
	for look in if type(raw.looks) == "table" then raw.looks else {} do
		local key, value = tostring(look):match("^(%a+):(%w+)$")
		local slot = key and StyleConfig.ByKey[key]
		if slot then
			local good = StyleConfig.clean(key, if slot.kind == "color" then value else tonumber(value))
			if good then
				StyleConfig.keep(data.looks, { [key] = good })
			end
		end
	end
	for _, style in data.styles do -- what a car wears was paid for
		StyleConfig.keep(data.looks, style)
	end
	if type(raw.daily) == "table" then
		data.daily = { day = whole(raw.daily.day, 1e6), index = whole(raw.daily.index, #RewardConfig.Daily) }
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
		data.quests.swapped = whole(raw.quests.swapped, 1e6)
		for _, quest in raw.quests.list do
			if type(quest) == "table" and type(quest.id) == "string" then
				table.insert(data.quests.list, {
					id = quest.id,
					progress = whole(quest.progress, 1e9),
					claimed = quest.claimed == true,
					goal = if quest.goal then math.max(1, whole(quest.goal, 1e9)) else nil,
				})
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
	local function group(value: any): any
		return if type(value) == "table" then value else {}
	end
	local shift, book, season = group(raw.shift), group(raw.book), group(raw.season)
	data.shift = { week = whole(shift.week, 1e6), stamps = whole(shift.stamps, 7), day = whole(shift.day, 1e6) }
	data.season = {
		id = whole(season.id, 1e5),
		points = whole(season.points, 1e6),
		tier = whole(season.tier, 100),
		day = whole(season.day, 1e6),
		today = whole(season.today, 1e6),
		pass = season.pass == true,
		passTier = whole(season.passTier, 100),
		spare = whole(season.spare, 100),
	}
	local speedway = group(raw.speedway)
	data.speedway = { week = whole(speedway.week, 1e6), best = whole(speedway.best, 1e6), medal = whole(speedway.medal, 3) }
	data.book.regular = whole(book.regular, 1e6)
	for id, visits in group(book.visits) do
		if BookConfig.IsDoor[id] then
			data.book.visits[id] = whole(visits, 9999)
		end
	end
	for _, milestone in BookConfig.Milestones do
		if group(book.paid)[milestone.id] == true then
			data.book.paid[milestone.id] = true
		end
	end
	for _, unlock in UnlockConfig.List do
		if group(raw.unlocks)[unlock.id] == true then
			data.unlocks[unlock.id] = true
		end
	end
	for _, map in MapConfig.List do
		if map.price > 0 and group(raw.maps)[map.id] == true then
			data.maps[map.id] = true
		end
	end
	if type(raw.map) == "string" and data.maps[raw.map] then
		data.map = raw.map
	end
	for _, skill in TutorialConfig.Skills do
		if group(raw.learned)[skill] == true then
			data.learned[skill] = true
		end
	end
	local worn = if type(raw.title) == "string" then UnlockConfig.ById[raw.title] else nil
	if worn and (data.unlocks[worn.id] or worn.robux) then -- a gamepass is checked again before the title is shown
		data.title = worn.id
	end
	local shop = group(raw.shop)
	data.shop.starter = shop.starter == true
	for id in group(shop.gifted) do
		if MonetizationConfig.IsPass[id] then
			data.shop.gifted[id] = true
		end
	end
	for _, id in group(shop.got) do
		if type(id) == "string" then
			table.insert(data.shop.got, id)
		end
	end
	for id, gift in group(shop.giving) do
		if MonetizationConfig.GiftFor[id] and type(gift) == "table" and type(gift.to) == "number" then
			data.shop.giving[id] = { to = gift.to, name = tostring(gift.name), note = whole(gift.note, #MonetizationConfig.GiftNotes) }
		end
	end
	for _, kind in group(shop.events) do
		if (EventConfig.Town :: any)[kind] then
			table.insert(data.shop.events, kind)
		end
	end
	data.shop.plate = if type(shop.plate) == "string" then NumberPlates.clean(shop.plate) or "" else ""
	data.shop.horn = if HornConfig.ByKey[shop.horn or ""] then shop.horn else data.shop.horn
	data.shop.adDay, data.shop.ads, data.shop.clubDay = whole(shop.adDay, 1e6), whole(shop.ads, 100), whole(shop.clubDay, 1e6)
	data.shop.track = whole(shop.track, #MonetizationConfig.Track)
	for _, id in DeliveryConfig.Order do
		data.jobs[id] = whole(group(raw.jobs)[id], 1e9)
	end
	for _, track in RankConfig.Tracks do
		data.ranks[track.id] = whole(group(raw.ranks)[track.id], #track.goals)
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

-- Loads and saves of one player run strictly in the order they were asked for, retries included. Otherwise a
-- slow autosave could land after the final save, or a quick rejoin could read a save that is still on its way.
local queues: { [number]: { thread } } = {}
local working = 0

local function inTurn<T...>(player: Player, job: () -> T...): T...
	local id = player.UserId
	local queue = queues[id]
	if queue then
		table.insert(queue, coroutine.running())
		coroutine.yield()
	else
		queues[id] = {}
	end
	working += 1
	local result = table.pack(pcall(job))
	working -= 1
	local waiting = queues[id]
	if #waiting > 0 then
		task.defer(table.remove(waiting, 1) :: thread)
	else
		queues[id] = nil
	end
	if not result[1] then
		error(result[2], 0)
	end
	return table.unpack(result, 2, result.n)
end

-- Called when another server has taken over a save, so nothing more can be stored here
DataService.onLost = nil :: ((player: Player) -> ())?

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
			return { data = data, lock = { id = SESSION, time = os.time() } }, { player.UserId }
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
			local status, result = inTurn(player, function()
				return tryLoad(player)
			end)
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

local function writeNow(player: Player, data: SaveData, release: boolean): boolean
	for attempt = 1, 3 do
		local written = false
		local ok, err = pcall(function()
			(store :: any):UpdateAsync(key(player), function(old)
				-- without our lock another server owns this save, or did and has finished with it: ours is the older one
				if type(old) ~= "table" or not old.lock or old.lock.id ~= SESSION then
					written = false
					return nil
				end
				written = true
				return { data = data, lock = if release then nil else { id = SESSION, time = os.time() } }, { player.UserId }
			end)
		end)
		if ok then
			local profile = profiles[player]
			if not written and profile and profile.data == data and profile.persistent then
				profile.persistent = false
				warn(`[Data] another server owns the save of {player.Name}`)
				if DataService.onLost then
					DataService.onLost(player)
				end
			end
			return written
		end
		warn(`[Data] save attempt {attempt} failed for {player.Name}: {err}`)
		task.wait(attempt)
	end
	return false
end

-- True only once the data is really stored
function DataService.write(player: Player, data: SaveData, release: boolean): boolean
	if not store then
		return false
	end
	return inTurn(player, function()
		return writeNow(player, data, release)
	end)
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
	-- players who left just before shutdown are no longer in `profiles`, but their saves may still be under way
	while (pending > 0 or working > 0 or next(queues) ~= nil) and os.clock() < deadline do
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
