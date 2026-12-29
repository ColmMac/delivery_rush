--!strict
--[[
	Starter goals: a short trail through the first ten minutes, shown one at a time on the HUD and paid
	automatically. Progress is worked out from the player's profile, so there is nothing extra to track.
	Append new goals at the end: saves remember how many are done.
]]
local VehicleConfig = require(script.Parent.VehicleConfig)

export type Goal = { id: string, text: string, cash: number, goal: number }

local GoalConfig = {}

GoalConfig.List = {
	{ id = "first", text = "Deliver your first parcel", cash = 100, goal = 1 },
	{ id = "upgrade", text = "Upgrade your car", cash = 100, goal = 1 },
	{ id = "daily", text = "Claim today's free cash", cash = 50, goal = 1 },
	{ id = "three", text = "Deliver 3 parcels", cash = 150, goal = 3 },
	{ id = "raid", text = "Shake off the raiders", cash = 250, goal = 1 }, -- guaranteed after a few deliveries, see EventConfig.Raid
	{ id = "car", text = "Buy your next car", cash = 300, goal = 2 },
} :: { Goal }

-- `profile` is the Profile payload that EconomyService sends
function GoalConfig.current(profile: any): Goal?
	return GoalConfig.List[profile.goalsDone + 1]
end

-- Whether they have ever fitted a part to any car
function GoalConfig.upgraded(profile: any): boolean
	for _, levels in profile.upgrades do
		for _, level in levels do
			if level > 0 then
				return true
			end
		end
	end
	return false
end

function GoalConfig.progress(goal: Goal, profile: any): number
	local value = 0
	if goal.id == "first" or goal.id == "three" then
		value = profile.deliveries
	elseif goal.id == "upgrade" then
		value = if GoalConfig.upgraded(profile) then 1 else 0
	elseif goal.id == "daily" then
		value = if profile.dailyClaimed then 1 else 0
	elseif goal.id == "raid" then
		value = profile.raidsEscaped
	elseif goal.id == "car" then
		for _ in profile.owned do
			value += 1
		end
	end
	return math.min(value, goal.goal)
end

-- The next step up from the best car they have, else any they skipped, or nil once they have them all. The second answer is
-- true for a step up. With money for more than one of those it is the dearest they can afford, not the first. A gamepass car
-- counts as the place it stands at, but is never what is next.
function GoalConfig.nextCar(profile: any): (any, boolean)
	local skipped, nextUp = nil, nil
	for _, stats in VehicleConfig.List do -- cheapest first
		if profile.owned[stats.id] then
			nextUp = nil
		elseif not stats.pass then
			skipped = skipped or stats
			nextUp = nextUp or stats
		end
	end
	local best, better = nextUp or skipped, nextUp ~= nil
	if best then
		for _, stats in VehicleConfig.List do
			if not stats.pass and not profile.owned[stats.id] and stats.price > best.price and stats.price <= (profile.cash or 0) then
				best = stats
			end
		end
	end
	return best, better
end

return GoalConfig
