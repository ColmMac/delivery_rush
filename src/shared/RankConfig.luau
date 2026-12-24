--!strict
-- Long-term ranks: one track per job type, plus the garage and raiders.
local Shared = script.Parent
local DeliveryConfig = require(Shared.DeliveryConfig)

export type Track = { id: string, name: string, icon: string, goals: { number } }

local RankConfig = {}

RankConfig.Names = { "Bronze", "Silver", "Gold", "Platinum", "Master" }
RankConfig.Boost = { 0, 2, 3, 5, 10 } -- minutes of 2x delivery cash for reaching each rank
RankConfig.Cash = { 250, 400, 600, 900, 1500 }
RankConfig.StarXP = 6000 -- a courier star for every this much XP beyond the top level, about one an hour
RankConfig.StarBoost = 3

local JOB_GOALS = { 10, 40, 100, 200, 400 }

RankConfig.Tracks = {} :: { Track }
for _, id in DeliveryConfig.Order do
	local job = DeliveryConfig.Types[id]
	table.insert(RankConfig.Tracks, { id = id, name = job.name, icon = job.icon, goals = JOB_GOALS })
end
table.insert(RankConfig.Tracks, { id = "Garage", name = "Collector", icon = "car", goals = { 3, 8, 15, 22, 29 } })
table.insert(RankConfig.Tracks, { id = "Raids", name = "Untouchable", icon = "siren", goals = { 5, 25, 60, 120, 250 } })

-- `profile` is the Profile payload. Only cash cars count towards the garage, so passes give no head start.
function RankConfig.count(track: Track, profile: any): number
	if track.id == "Garage" then
		return profile.boughtCars
	elseif track.id == "Raids" then
		return profile.raidsEscaped
	end
	return profile.jobs[track.id] or 0
end

function RankConfig.rank(track: Track, count: number): number
	local rank = 0
	for i, goal in track.goals do
		if count >= goal then
			rank = i
		end
	end
	return rank
end

-- The unfinished track closest to its next rank
function RankConfig.nearest(profile: any): (Track?, number, number)
	local best, bestCount, bestGoal, bestShare = nil :: Track?, 0, 1, -1
	for _, track in RankConfig.Tracks do
		local count = RankConfig.count(track, profile)
		local goal = track.goals[RankConfig.rank(track, count) + 1]
		if goal and count / goal > bestShare then
			best, bestCount, bestGoal, bestShare = track, count, goal, count / goal
		end
	end
	return best, bestCount, bestGoal
end

return RankConfig
