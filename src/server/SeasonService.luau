--!strict
-- Free 28-day seasons. They run from the date alone, and every step pays the moment it is reached.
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
local REPEAT_BOOST = 5 -- minutes of 2x cash in place of something already unlocked in an earlier season

local function roll(data: DataService.SaveData)
	local today = QuestService.today()
	local id = SeasonConfig.at(today)
	if id > data.season.id then -- only ever forwards, whatever the clock does
		data.season = { id = id, points = 0, tier = 0, day = today, today = 0 }
	elseif today > data.season.day then
		data.season.day, data.season.today = today, 0
	end
end

function SeasonService.push(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	roll(data)
	local season = data.season
	local _, left, double = SeasonConfig.at(QuestService.today())
	local tiers = {}
	for i, tier in SeasonConfig.tiers(season.id) do
		tiers[i] = { points = tier.points, cash = EconomyService.scale(player, tier.cash), boost = tier.boost or 0, unlock = tier.unlock }
	end
	Network.send(player, "Season", {
		id = season.id,
		name = SeasonConfig.theme(season.id).name,
		points = season.points,
		tier = season.tier,
		tiers = tiers,
		daysLeft = left,
		double = double,
		deliveriesLeft = math.max(0, SeasonConfig.DeliveriesPerDay - season.today),
	})
end

function SeasonService.add(player: Player, points: number)
	local data = DataService.get(player)
	if not data or points <= 0 then
		return
	end
	roll(data)
	local season = data.season
	local _, _, double = SeasonConfig.at(QuestService.today())
	season.points += if double then points * 2 else points
	local cash, boost = 0, 0
	local tiers = SeasonConfig.tiers(season.id)
	while tiers[season.tier + 1] and season.points >= tiers[season.tier + 1].points do
		season.tier += 1
		local tier = tiers[season.tier]
		local body
		if tier.unlock and EconomyService.unlock(player, tier.unlock) then
			local unlock = UnlockConfig.ById[tier.unlock]
			body = if unlock.kind == "title" then `New title: {unlock.name}` else `{unlock.name} unlocked in the garage`
		elseif tier.cash then
			local amount = EconomyService.scale(player, tier.cash)
			cash += amount
			body = `+{Format.money(amount)}`
		else
			local minutes = tier.boost or REPEAT_BOOST
			boost += minutes
			body = `{minutes} minutes of 2x cash`
		end
		Network.send(player, "Notice", { icon = "trophy", title = `Season step {season.tier} of {#tiers}!`, body = body, tone = "good", sound = "Purchase" })
		Analytics.custom(player, "SeasonTier", season.tier, `Theme - {SeasonConfig.theme(season.id).name}`)
	end
	SeasonService.push(player)
	if boost > 0 then
		QuestService.boost(player, boost)
	end
	EconomyService.grant(player, cash, 0) -- also sends any new unlock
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
