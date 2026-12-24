--!strict
-- 28-day seasons (SeasonConfig). They run from the date alone, and every step of both tracks pays the moment it is reached.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local SeasonConfig = require(Shared.SeasonConfig)
local UnlockConfig = require(Shared.UnlockConfig)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local DeliveryService = require(script.Parent.DeliveryService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)

local SeasonService = {}
-- minutes of 2x cash in place of something already unlocked in an earlier season, on the free and on the paid track
local REPEAT_BOOST, REPEAT_PASS_BOOST = 5, 10

local function roll(data: DataService.SaveData)
	local today = QuestService.today()
	local id = SeasonConfig.at(today)
	if id > data.season.id then -- only ever forwards, whatever the clock does
		local spare = data.season.spare
		data.season = {
			id = id,
			points = 0,
			tier = 0,
			day = today,
			today = 0,
			pass = spare > 0,
			passTier = 0,
			spare = math.max(0, spare - 1),
		}
	elseif today > data.season.day then
		data.season.day, data.season.today = today, 0
	end
end

-- What the client shows. A prize they already own from an earlier season is shown as what they will get instead.
local function describe(player: Player, data: DataService.SaveData, tiers: { SeasonConfig.Tier }, reached: number, instead: number): { any }
	local out = {}
	for i, tier in tiers do
		local owned = i > reached and tier.unlock ~= nil and data.unlocks[tier.unlock] == true
		out[i] = {
			points = tier.points,
			cash = EconomyService.scale(player, tier.cash),
			boost = if owned then instead else tier.boost or 0,
			unlock = if owned then nil else tier.unlock,
		}
	end
	return out
end

function SeasonService.push(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	roll(data)
	local season = data.season
	local _, left, double = SeasonConfig.at(QuestService.today())
	Network.send(player, "Season", {
		id = season.id,
		name = SeasonConfig.theme(season.id).name,
		points = season.points,
		tier = season.tier,
		tiers = describe(player, data, SeasonConfig.tiers(season.id), season.tier, REPEAT_BOOST),
		pass = season.pass,
		passTier = season.passTier,
		paid = describe(player, data, SeasonConfig.paid(season.id), season.passTier, REPEAT_PASS_BOOST),
		daysLeft = left,
		double = double,
		deliveriesLeft = math.max(0, SeasonConfig.DeliveriesPerDay - season.today),
	})
end

-- Pays every step that is due on both tracks. Each is marked as paid first, so it can never pay twice.
function SeasonService.settle(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	roll(data)
	local season = data.season
	local cash, boost = 0, 0
	local notices: { { title: string, body: string } } = {}
	local wins: { string } = {} -- the names of new looks and titles
	local function pay(tier: SeasonConfig.Tier, instead: number, title: string)
		local body
		if tier.unlock and EconomyService.unlock(player, tier.unlock) then
			local unlock = UnlockConfig.ById[tier.unlock]
			table.insert(wins, unlock.name)
			body = if unlock.kind == "title" then `New title: {unlock.name}` else `{unlock.name} unlocked in the garage`
		elseif tier.cash then
			local amount = EconomyService.scale(player, tier.cash)
			cash += amount
			body = `+{Format.money(amount)}`
		else
			local minutes = tier.boost or instead
			boost += minutes
			body = `{minutes} minutes of 2x cash`
		end
		table.insert(notices, { title = title, body = body })
	end
	local tiers, paid = SeasonConfig.tiers(season.id), SeasonConfig.paid(season.id)
	while tiers[season.tier + 1] and season.points >= tiers[season.tier + 1].points do
		season.tier += 1
		pay(tiers[season.tier], REPEAT_BOOST, `Season step {season.tier} of {#tiers}!`)
		Analytics.custom(player, "SeasonTier", season.tier, `Theme - {SeasonConfig.theme(season.id).name}`)
	end
	while season.pass and season.passTier < season.tier do
		season.passTier += 1
		pay(paid[season.passTier], REPEAT_PASS_BOOST, `Season Pass, step {season.passTier}!`)
	end
	if #notices > 2 then -- a pass bought late: one notice for the lot instead of a long queue
		if cash > 0 then
			table.insert(wins, Format.money(cash))
		end
		if boost > 0 then
			table.insert(wins, `{boost} min of 2x cash`)
		end
		notices = { { title = `{#notices} season prizes!`, body = table.concat(wins, ", ") } }
	end
	for _, notice in notices do
		Network.send(player, "Notice", { icon = "trophy", title = notice.title, body = notice.body, tone = "good", sound = "Purchase" })
	end
	SeasonService.push(player)
	if boost > 0 then
		QuestService.boost(player, boost)
	end
	EconomyService.grant(player, cash, 0) -- also sends any new unlock
end

function SeasonService.add(player: Player, points: number)
	local data = DataService.get(player)
	if not data or points <= 0 then
		return
	end
	roll(data)
	local _, _, double = SeasonConfig.at(QuestService.today())
	data.season.points += if double then points * 2 else points
	SeasonService.settle(player)
end

-- A Season Pass was paid for. One bought while they already have it is kept for the next season, never lost.
-- Only marks the save, so the receipt can be stored with it; `settle` then pays the steps already reached.
function SeasonService.addPass(data: DataService.SaveData)
	roll(data)
	if data.season.pass then
		data.season.spare += 1
	else
		data.season.pass = true
	end
end

function SeasonService.start()
	QuestService.onDone(function(player, kind)
		SeasonService.add(player, SeasonConfig.Points[kind] or 0)
	end)
	DeliveryService.onCompleted(function(player)
		local data = DataService.get(player)
		if data then
			roll(data)
			if data.season.today < SeasonConfig.DeliveriesPerDay then
				data.season.today += 1
				SeasonService.add(player, SeasonConfig.Points.delivery)
			end
		end
	end)
end

return SeasonService
