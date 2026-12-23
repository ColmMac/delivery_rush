--!strict
-- Pays out the starter goals as soon as a player's profile shows they are done.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local GoalConfig = require(Shared.GoalConfig)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)

local GoalService = {}

function GoalService.start()
	EconomyService.onProfile(function(player, profile)
		local data = DataService.get(player)
		local goal = GoalConfig.current(profile)
		if not data or not goal or data.goalsDone ~= profile.goalsDone or GoalConfig.progress(goal, profile) < goal.goal then
			return
		end
		data.goalsDone += 1 -- before paying, so a goal can never pay twice
		Analytics.goal(player, data.goalsDone, goal.text)
		Network.send(player, "Notice", { title = `Goal complete  +{Format.money(goal.cash)}`, body = goal.text, tone = "good", sound = "Purchase" })
		EconomyService.grant(player, goal.cash, 0) -- sends the profile again, which checks the next goal
	end)
end

return GoalService
