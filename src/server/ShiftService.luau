--!strict
--[[
	Rush Shift: an optional timed challenge. Drop off as many parcels on time as possible before the
	clock runs out and earn the best medal reached. Counting and timing happen only here.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RewardConfig = require(Shared.RewardConfig)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MilestoneService = require(script.Parent.MilestoneService)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)

local Config = RewardConfig.Shift

type Shift = { endsAt: number, drops: number }

local ShiftService = {}
local active: { [Player]: Shift } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

-- 0 when no medal was reached, otherwise an index into Config.Medals
local function medalFor(drops: number): number
	local best = 0
	for i, medal in Config.Medals do
		if drops >= medal.drops then
			best = i
		end
	end
	return best
end

function ShiftService.push(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local shift = active[player]
	local medals = {}
	for i, medal in Config.Medals do
		medals[i] = QuestService.scale(player, medal.cash)
	end
	Network.send(player, "Shift", {
		active = shift ~= nil,
		endsAt = if shift then shift.endsAt else 0,
		drops = if shift then shift.drops else 0,
		readyAt = data.shiftReady,
		best = data.shiftBest,
		medals = medals,
	})
end

function ShiftService.begin(player: Player): (boolean, string?)
	local data = DataService.get(player)
	if not data then
		return false, "Your save is still loading"
	end
	if EconomyService.level(player) < Config.MinLevel then
		return false, `Rush Shift opens at level {Config.MinLevel}`
	end
	if active[player] then
		return false, "Your shift is already running"
	end
	if now() < data.shiftReady then
		return false, "Take a breather first"
	end
	-- saved from the start, so leaving halfway does not skip the wait
	data.shiftReady = now() + Config.Duration + Config.Cooldown
	active[player] = { endsAt = now() + Config.Duration, drops = 0 }
	ShiftService.push(player)
	return true
end

local function finish(player: Player, shift: Shift)
	active[player] = nil
	local data = DataService.get(player)
	if not data then
		return
	end
	data.shiftReady = now() + Config.Cooldown
	local index = medalFor(shift.drops)
	local medal = Config.Medals[index]
	local record = shift.drops > data.shiftBest
	data.shiftBest = math.max(data.shiftBest, shift.drops)
	local cash = if medal then QuestService.scale(player, medal.cash) else 0
	if medal then
		EconomyService.grant(player, cash, medal.xp)
		QuestService.progress(player, "medals", 1)
		if index == #Config.Medals then
			QuestService.progress(player, "goldMedals", 1)
		end
	end
	MilestoneService.check(player)
	Network.send(player, "ShiftResult", { drops = shift.drops, medal = index, cash = cash, record = record })
	ShiftService.push(player)
end

-- DeliveryService calls this for every parcel handed over on time
function ShiftService.drop(player: Player)
	local shift = active[player]
	if shift and now() < shift.endsAt then
		local before = medalFor(shift.drops)
		shift.drops += 1
		local after = medalFor(shift.drops)
		if after > before then
			local medal = Config.Medals[after]
			Network.send(player, "Notice", { title = `{medal.icon} {medal.name} secured!`, body = "Keep going while the clock runs", tone = "good" })
		end
		ShiftService.push(player)
	end
end

function ShiftService.step()
	for player, shift in active do
		if now() >= shift.endsAt then
			finish(player, shift)
		end
	end
end

function ShiftService.removePlayer(player: Player)
	active[player] = nil
end

function ShiftService.start()
	Network.handle("StartShift", 1, ShiftService.begin)
	task.spawn(function()
		while true do
			task.wait(0.5)
			ShiftService.step()
		end
	end)
end

return ShiftService
