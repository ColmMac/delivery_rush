--!strict
-- Quests, daily calendar and playtime milestones. All clocks are UTC days from os.time().
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local DeliveryConfig = require(Shared.DeliveryConfig)
local RewardConfig = require(Shared.RewardConfig)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local Treat = require(script.Parent.Treat)

local QuestService = {}
local rng = Random.new()

local definitions: { [string]: RewardConfig.Quest } = {}
local weekly: { [string]: boolean } = {}
for _, quest in RewardConfig.DailyQuests do
	definitions[quest.id] = quest
end
for _, quest in RewardConfig.WeeklyQuests do
	definitions[quest.id] = quest
	weekly[quest.id] = true
end

function QuestService.today(): number
	return os.time() // 86400
end

type Entry = { id: string, progress: number, claimed: boolean, goal: number? }

-- Weeks start on Monday
local function weekOf(day: number): number
	return (day + 3) // 7
end

local function goalOf(entry: Entry): number
	return entry.goal or definitions[entry.id].goal
end

local function describe(entry: Entry): string
	local def = definitions[entry.id]
	return if def.stat == "cash" then `Earn {Format.money(goalOf(entry))} from deliveries` else def.text
end

local function newEntry(player: Player, def: RewardConfig.Quest): Entry
	-- cash targets grow with income, and are fixed on the day they are given
	local goal = if def.stat == "cash" then math.floor(EconomyService.scale(player, def.goal) / 50) * 50 else nil
	return { id = def.id, progress = 0, claimed = false, goal = goal }
end

-- A random daily quest that is not in the list yet: of the difficulty asked for, or else the nearest there is
local function pick(player: Player, list: { Entry }, tier: number): RewardConfig.Quest?
	local level, best, pool = EconomyService.level(player), math.huge, {}
	local garage = EconomyService.garageStats(player)
	for _, quest in RewardConfig.DailyQuests do
		local used = false
		for _, entry in list do
			used = used or entry.id == quest.id
		end
		local job = DeliveryConfig.Types[quest.stat]
		used = used or (job ~= nil and garage < job.minTier) -- nobody offers them that kind yet
		local gap = math.abs(quest.tier - tier)
		if level >= quest.minLevel and not used and gap <= best then
			if gap < best then
				best, pool = gap, {}
			end
			table.insert(pool, quest)
		end
	end
	return pool[if #pool > 1 then rng:NextInteger(1, #pool) else 1]
end

-- Rolls over daily and weekly state when the date changes. Anything finished but not collected is paid, never lost.
local function roll(player: Player, data: DataService.SaveData)
	local today = QuestService.today()
	local cash, xp, boost = 0, 0, 0
	if data.playtime.day ~= today then
		for i, reward in RewardConfig.Playtime do
			if data.playtime.day > 0 and data.playtime.seconds >= reward.minutes * 60 and not data.playtime.claimed[i] then
				cash += EconomyService.scale(player, reward.cash)
				boost += reward.boost or 0
			end
		end
		data.playtime = { day = today, seconds = 0, claimed = {} }
		for i in RewardConfig.Playtime do
			data.playtime.claimed[i] = false
		end
	end
	local quests = data.quests
	local function clearOut(isWeekly: boolean)
		for i = #quests.list, 1, -1 do
			local entry = quests.list[i]
			local def = definitions[entry.id]
			if not def then
				table.remove(quests.list, i)
			elseif (weekly[entry.id] == true) == isWeekly then
				if entry.progress >= goalOf(entry) and not entry.claimed then
					cash += EconomyService.scale(player, def.cash)
					xp += def.xp
				end
				table.remove(quests.list, i)
			end
		end
	end
	local week = weekOf(today)
	if quests.week ~= week then
		quests.week = week
		clearOut(true)
		table.insert(quests.list, newEntry(player, RewardConfig.WeeklyQuests[rng:NextInteger(1, #RewardConfig.WeeklyQuests)]))
	end
	if quests.day ~= today then
		quests.day = today
		clearOut(false)
		for tier = 1, RewardConfig.DailyQuestCount do
			local quest = pick(player, quests.list, tier)
			if quest then
				table.insert(quests.list, tier, newEntry(player, quest))
			end
		end
	end
	if data.shift.week ~= week then
		data.shift.week, data.shift.stamps = week, 0
	end
	-- last, with the new lists in place: paying tells other services, which may come straight back here
	if cash > 0 or xp > 0 or boost > 0 then
		data.boostLeft += boost * 60
		Network.send(player, "Notice", { title = "Yesterday's rewards collected", body = `You earned them: +{Format.money(cash)}`, tone = "good" })
		EconomyService.grant(player, cash, xp)
	end
end

-- Told about every finished quest ("quest" or "weekly") and shift stamp ("shift")
local doneListeners: { (Player, string) -> () } = {}
function QuestService.onDone(callback: (Player, string) -> ())
	table.insert(doneListeners, callback)
end

local function announce(player: Player, kind: string)
	for _, listener in doneListeners do
		listener(player, kind)
	end
end

-- Next calendar slot and whether it can be claimed now
local function dailyState(data: DataService.SaveData): (number, boolean)
	return data.daily.index % #RewardConfig.Daily + 1, QuestService.today() > data.daily.day
end

-- A car reward someone already has turns into extra cash
local function dailyCash(data: DataService.SaveData, reward: RewardConfig.Reward): number
	return (reward.cash or 0) + (if reward.car and data.owned[reward.car] then reward.orCash or 0 else 0)
end

function QuestService.push(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	roll(player, data)
	local slot, claimable = dailyState(data)
	local daily, playtime, quests = {}, {}, {}
	for i, reward in RewardConfig.Daily do
		daily[i] = {
			name = reward.name,
			icon = reward.icon,
			big = reward.big == true,
			cash = EconomyService.scale(player, dailyCash(data, reward)),
			boost = reward.boost or 0,
			car = if reward.car and not data.owned[reward.car] then reward.car else nil,
			claimed = i < slot,
		}
	end
	for i, reward in RewardConfig.Playtime do
		playtime[i] = {
			minutes = reward.minutes,
			cash = EconomyService.scale(player, reward.cash),
			boost = reward.boost or 0,
			claimed = data.playtime.claimed[i] == true,
		}
	end
	for i, quest in data.quests.list do
		local def = definitions[quest.id]
		if def then
			table.insert(quests, {
				index = i,
				text = describe(quest),
				goal = goalOf(quest),
				progress = math.min(quest.progress, goalOf(quest)),
				cash = EconomyService.scale(player, def.cash),
				xp = def.xp,
				claimed = quest.claimed,
				weekly = weekly[quest.id] == true,
				icon = def.icon,
				tier = def.tier,
			})
		end
	end
	local milestones = {}
	for i, m in RewardConfig.Shift do
		milestones[i] = { stamps = m.stamps, boost = m.boost }
	end
	local after = RewardConfig.Daily[if claimable then slot % #RewardConfig.Daily + 1 else slot]
	Network.send(player, "Rewards", {
		shift = { stamps = data.shift.stamps, today = data.shift.day == QuestService.today(), milestones = milestones },
		tomorrow = { name = after.name, cash = EconomyService.scale(player, dailyCash(data, after)), boost = after.boost or 0 },
		daily = daily,
		dailySlot = slot,
		dailyClaimable = claimable,
		playtime = playtime,
		playSeconds = data.playtime.seconds,
		playStamp = workspace:GetServerTimeNow(),
		quests = quests,
		canSwap = data.quests.swapped < QuestService.today(),
		questsEnd = (QuestService.today() + 1) * 86400,
		boostLeft = data.boostLeft,
	})
end

function QuestService.progress(player: Player, stat: string, amount: number)
	local data = DataService.get(player)
	if not data then
		return
	end
	roll(player, data)
	local changed = false
	local finished: { string } = {}
	for _, quest in data.quests.list do
		local def = definitions[quest.id]
		if def and def.stat == stat and quest.progress < goalOf(quest) then
			quest.progress += amount
			changed = true
			if quest.progress >= goalOf(quest) then
				Network.send(player, "Notice", { title = "Quest complete!", body = describe(quest), tone = "good" })
				table.insert(finished, if weekly[quest.id] then "weekly" else "quest")
			end
		end
	end
	if table.find(finished, "quest") and data.shift.day ~= QuestService.today() then
		local all = true
		for _, quest in data.quests.list do
			all = all and (weekly[quest.id] == true or not definitions[quest.id] or quest.progress >= goalOf(quest))
		end
		if all then
			local shift = data.shift
			shift.day = QuestService.today()
			shift.stamps += 1
			table.insert(finished, "shift")
			local body = `{shift.stamps} this week`
			for _, m in RewardConfig.Shift do
				if m.stamps == shift.stamps then
					data.boostLeft += m.boost * 60
					body = `{m.boost} minutes of 2x cash`
				end
			end
			Network.send(player, "Notice", { title = "Shift complete! Card stamped", body = body, tone = "good", sound = "Purchase" })
			Analytics.custom(player, "ShiftDone", shift.stamps)
		end
	end
	if changed then
		QuestService.push(player)
	end
	for _, kind in finished do
		announce(player, kind)
	end
end

-- Extra minutes of 2x cash, for the services that hand out prizes
function QuestService.boost(player: Player, minutes: number)
	local data = DataService.get(player)
	if data and minutes > 0 then
		data.boostLeft += minutes * 60
		QuestService.push(player)
	end
end

local function grant(player: Player, data: DataService.SaveData, cash: number, boostMinutes: number, xp: number)
	data.boostLeft += boostMinutes * 60
	EconomyService.grant(player, cash, xp)
	QuestService.push(player)
end

function QuestService.claimDaily(player: Player): (boolean, string?)
	local data = DataService.get(player)
	if not data then
		return false
	end
	local slot, claimable = dailyState(data)
	if not claimable then
		return false, "Come back tomorrow"
	end
	data.daily = { day = QuestService.today(), index = slot }
	local reward = RewardConfig.Daily[slot]
	local cash = EconomyService.scale(player, dailyCash(data, reward))
	if reward.car then
		data.owned[reward.car] = true
	end
	grant(player, data, cash, reward.boost or 0, 0)
	return true
end

function QuestService.claimPlaytime(player: Player, index: unknown): (boolean, string?)
	local data = DataService.get(player)
	local reward = if type(index) == "number" then RewardConfig.Playtime[index] else nil
	if not data or not reward then
		return false
	end
	roll(player, data)
	if data.playtime.claimed[index :: number] then
		return false, "Already claimed"
	elseif data.playtime.seconds < reward.minutes * 60 then
		return false, "Keep driving a little longer"
	end
	data.playtime.claimed[index :: number] = true
	grant(player, data, EconomyService.scale(player, reward.cash), reward.boost or 0, 0)
	return true
end

function QuestService.claimQuest(player: Player, index: unknown): (boolean, string?)
	local data = DataService.get(player)
	local quest = if data and type(index) == "number" then data.quests.list[index] else nil
	local def = quest and definitions[quest.id]
	if not data or not quest or not def then
		return false
	end
	if quest.claimed then
		return false, "Already claimed"
	elseif quest.progress < goalOf(quest) then
		return false, "Not finished yet"
	end
	quest.claimed = true
	grant(player, data, EconomyService.scale(player, def.cash), 0, def.xp)
	return true
end

-- Once a day, the daily quests that are not finished can be swapped for others
function QuestService.swap(player: Player): (boolean, string?)
	local data = DataService.get(player)
	if not data then
		return false
	end
	roll(player, data)
	if data.quests.swapped >= QuestService.today() then
		return false, "You can swap challenges once a day"
	end
	local list, swapped = data.quests.list, 0
	local avoid = table.clone(list) -- neither today's old ones nor the new ones twice
	for i, entry in list do
		local def = definitions[entry.id]
		if def and not weekly[entry.id] and entry.progress < goalOf(entry) then
			local quest = pick(player, avoid, def.tier)
			if quest then
				list[i] = newEntry(player, quest)
				table.insert(avoid, list[i])
				swapped += 1
			end
		end
	end
	if swapped == 0 then
		return false, "Nothing left to swap today"
	end
	data.quests.swapped = QuestService.today()
	QuestService.push(player)
	return true
end

-- One tick per second of play
function QuestService.tick(player: Player, seconds: number)
	local data = DataService.get(player)
	if not data then
		return
	end
	local before = data.playtime.seconds
	if data.playtime.day ~= QuestService.today() then
		QuestService.push(player)
	end
	data.playtime.seconds += seconds
	for _, reward in RewardConfig.Playtime do
		if before < reward.minutes * 60 and data.playtime.seconds >= reward.minutes * 60 then
			QuestService.push(player)
		end
	end
	if data.boostLeft > 0 and not Treat.active() then
		data.boostLeft = math.max(0, data.boostLeft - seconds)
		if data.boostLeft == 0 then
			QuestService.push(player)
		end
	end
end

function QuestService.start()
	Network.handle("ClaimDaily", 0.5, QuestService.claimDaily)
	Network.handle("ClaimPlaytime", 0.3, QuestService.claimPlaytime)
	Network.handle("ClaimQuest", 0.3, QuestService.claimQuest)
	Network.handle("SwapQuests", 1, QuestService.swap)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in game:GetService("Players"):GetPlayers() do
				task.spawn(QuestService.tick, player, 1) -- an error for one player must not stop the clock for all
			end
		end
	end)
end

return QuestService
