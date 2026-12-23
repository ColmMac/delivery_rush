--!strict
-- Quests, daily calendar and playtime milestones. All clocks are UTC days from os.time().
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RewardConfig = require(Shared.RewardConfig)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)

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

-- Rolls over daily and weekly state when the date changes
local function roll(player: Player, data: DataService.SaveData)
	local today = QuestService.today()
	if data.playtime.day ~= today then
		data.playtime = { day = today, seconds = 0, claimed = {} }
		for i in RewardConfig.Playtime do
			data.playtime.claimed[i] = false
		end
	end
	local quests = data.quests
	local week = today // 7
	if quests.week ~= week then
		quests.week = week
		for i = #quests.list, 1, -1 do
			if weekly[quests.list[i].id] then
				table.remove(quests.list, i)
			end
		end
		local pick = RewardConfig.WeeklyQuests[rng:NextInteger(1, #RewardConfig.WeeklyQuests)]
		table.insert(quests.list, { id = pick.id, progress = 0, claimed = false })
	end
	if quests.day ~= today then
		quests.day = today
		for i = #quests.list, 1, -1 do
			if not weekly[quests.list[i].id] then
				table.remove(quests.list, i)
			end
		end
		local level = EconomyService.level(player)
		local pool = {}
		for _, quest in RewardConfig.DailyQuests do
			if level >= quest.minLevel then
				table.insert(pool, quest)
			end
		end
		for i = 1, math.min(RewardConfig.DailyQuestCount, #pool) do
			local quest = table.remove(pool, rng:NextInteger(1, #pool)) :: RewardConfig.Quest
			table.insert(quests.list, i, { id = quest.id, progress = 0, claimed = false })
		end
	end
end

local function scale(player: Player, cash: number?): number
	local factor = 1 + RewardConfig.LevelScale * (EconomyService.level(player) - 1)
	return math.floor((cash or 0) * factor / 5 + 0.5) * 5
end

-- Next calendar slot (1-7) and whether it can be claimed now
local function dailyState(data: DataService.SaveData): (number, boolean)
	local missed = QuestService.today() - data.daily.day
	if data.daily.index == 0 or missed > RewardConfig.DailyGraceDays + 1 then
		return 1, missed ~= 0
	end
	return data.daily.index % #RewardConfig.Daily + 1, missed > 0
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
		daily[i] = { cash = scale(player, reward.cash), boost = reward.boost or 0, claimed = i < slot }
	end
	for i, reward in RewardConfig.Playtime do
		playtime[i] = { minutes = reward.minutes, cash = scale(player, reward.cash), boost = reward.boost or 0, claimed = data.playtime.claimed[i] == true }
	end
	for i, quest in data.quests.list do
		local def = definitions[quest.id]
		if def then
			table.insert(quests, {
				index = i, text = def.text, goal = def.goal, progress = math.min(quest.progress, def.goal),
				cash = scale(player, def.cash), xp = def.xp, claimed = quest.claimed, weekly = weekly[quest.id] == true,
			})
		end
	end
	Network.send(player, "Rewards", {
		daily = daily, dailySlot = slot, dailyClaimable = claimable,
		playtime = playtime, playSeconds = data.playtime.seconds, playStamp = workspace:GetServerTimeNow(),
		quests = quests, boostLeft = data.boostLeft,
	})
end

function QuestService.progress(player: Player, stat: string, amount: number)
	local data = DataService.get(player)
	if not data then
		return
	end
	Moments.fire("Stat", player, { stat = stat, amount = amount }) -- lifetime totals, for badges
	roll(player, data)
	local changed = false
	for _, quest in data.quests.list do
		local def = definitions[quest.id]
		if def and def.stat == stat and quest.progress < def.goal then
			quest.progress += amount
			changed = true
			if quest.progress >= def.goal then
				Network.send(player, "Notice", { title = "Quest complete!", body = def.text, tone = "good" })
			end
		end
	end
	if changed then
		QuestService.push(player)
	end
end

local function grant(player: Player, data: DataService.SaveData, kind: string, cash: number, boostMinutes: number, xp: number)
	data.boostLeft += boostMinutes * 60
	EconomyService.grant(player, cash, xp, kind)
	QuestService.push(player)
	Moments.fire("Claimed", player, { kind = kind })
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
	grant(player, data, "Daily", scale(player, reward.cash), reward.boost or 0, 0)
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
	grant(player, data, "Playtime", scale(player, reward.cash), reward.boost or 0, 0)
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
	elseif quest.progress < def.goal then
		return false, "Not finished yet"
	end
	quest.claimed = true
	grant(player, data, "Quest", scale(player, def.cash), 0, def.xp)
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
	if data.boostLeft > 0 then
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
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in game:GetService("Players"):GetPlayers() do
				QuestService.tick(player, 1)
			end
		end
	end)
end

return QuestService
