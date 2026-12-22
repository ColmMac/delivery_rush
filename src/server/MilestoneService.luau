--!strict
-- Lifetime stats and the milestones built on them.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MilestoneConfig = require(Shared.MilestoneConfig)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)

local MilestoneService = {}

local function value(data: DataService.SaveData, stat: string): number
	-- these two were saved before milestones existed, so older players keep their history
	if stat == "deliveries" then
		return data.deliveries
	elseif stat == "bestStreak" then
		return data.bestStreak
	end
	return data.stats[stat] or 0
end

function MilestoneService.push(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local list = {}
	for i, milestone in MilestoneConfig.List do
		list[i] = { id = milestone.id, value = math.floor(value(data, milestone.stat)), claimed = data.milestones[milestone.id] or 0 }
	end
	Network.send(player, "Milestones", list)
end

-- Adds to a lifetime stat. Unknown stats are ignored.
function MilestoneService.record(player: Player, stat: string, amount: number)
	local data = DataService.get(player)
	if data and MilestoneConfig.Stats[stat] and amount > 0 then
		data.stats[stat] = (data.stats[stat] or 0) + amount
	end
end

-- Tells the player about tiers reached since `check` last ran, then refreshes their list
local reached: { [Player]: { [string]: number } } = {}
function MilestoneService.check(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local seen = reached[player]
	local tiers = {}
	for _, milestone in MilestoneConfig.List do
		local count = 0
		for i, tier in milestone.tiers do
			if value(data, milestone.stat) >= tier.goal then
				count = i
			end
		end
		tiers[milestone.id] = count
		if seen and count > (seen[milestone.id] or 0) then
			Network.send(player, "Notice", { title = `{milestone.icon} Milestone: {milestone.name}`, body = "Claim it in Rewards", tone = "good" })
		end
	end
	if player.Parent then
		reached[player] = tiers
	end
	MilestoneService.push(player)
end

function MilestoneService.claim(player: Player, id: unknown): (boolean, string?)
	local data = DataService.get(player)
	local milestone = if type(id) == "string" then MilestoneConfig.ById[id] else nil
	if not data or not milestone then
		return false
	end
	local nextTier = (data.milestones[milestone.id] or 0) + 1
	local tier = milestone.tiers[nextTier]
	if not tier then
		return false, "All tiers claimed"
	elseif value(data, milestone.stat) < tier.goal then
		return false, "Not there yet"
	end
	data.milestones[milestone.id] = nextTier
	EconomyService.grant(player, tier.cash, 0)
	MilestoneService.push(player)
	return true
end

function MilestoneService.removePlayer(player: Player)
	reached[player] = nil
end

function MilestoneService.start()
	Network.handle("ClaimMilestone", 0.3, MilestoneService.claim)
end

return MilestoneService
