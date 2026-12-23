--!strict
-- Long-term ranks and courier stars. Everything is worked out from saved counts, so nothing can be asked for.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Progression = require(Shared.Progression)
local RankConfig = require(Shared.RankConfig)
local UnlockConfig = require(Shared.UnlockConfig)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local DeliveryService = require(script.Parent.DeliveryService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)

local RankService = {}
local TOP = #RankConfig.Names

-- Pays every rank and star that is due. Each is marked as paid first, so it can never pay twice.
local function check(player: Player, profile: any)
	local data = DataService.get(player)
	if not data then
		return
	end
	local cash, boost = 0, 0
	for _, track in RankConfig.Tracks do
		local earned = RankConfig.rank(track, RankConfig.count(track, profile))
		local before = data.ranks[track.id] or 0
		if earned > before then
			data.ranks[track.id] = earned
			for rank = before + 1, earned do
				cash += EconomyService.scale(player, RankConfig.Cash[rank])
				boost += RankConfig.Boost[rank]
			end
			local body = if RankConfig.Boost[earned] > 0 then `{RankConfig.Boost[earned]} minutes of 2x cash` else "A new rank to be proud of"
			Network.send(
				player,
				"Notice",
				{ icon = track.icon, title = `{track.name}: {RankConfig.Names[earned]}!`, body = body, tone = "good", sound = "Purchase" }
			)
			Analytics.custom(player, "RankUp", earned, `Track - {track.id}`)
			if earned == TOP and EconomyService.unlock(player, "t_courier") then
				Network.send(player, "Notice", { icon = "tag", title = "New title unlocked", body = UnlockConfig.ById.t_courier.name, tone = "good" })
			end
		end
	end
	local stars = math.max(0, data.xp - Progression.TopXP) // RankConfig.StarXP
	if stars > data.stars then
		boost += (stars - data.stars) * RankConfig.StarBoost
		data.stars = stars
		Network.send(
			player,
			"Notice",
			{ icon = "star", title = `Courier star {stars}!`, body = `{RankConfig.StarBoost} minutes of 2x cash`, tone = "good", sound = "Purchase" }
		)
		Analytics.custom(player, "Star", stars)
	end
	if boost > 0 then
		QuestService.boost(player, boost)
	end
	if cash > 0 then
		EconomyService.grant(player, cash, 0)
	elseif boost > 0 then
		EconomyService.pushProfile(player) -- the client hears about the new rank; nothing is due the second time
	end
end

function RankService.start()
	EconomyService.onProfile(check)
	DeliveryService.onCompleted(function(player, info)
		local data = DataService.get(player)
		if data then
			data.jobs[info.job.type] = (data.jobs[info.job.type] or 0) + 1
			EconomyService.pushProfile(player)
		end
	end)
end

return RankService
