--!strict
-- A small delivery bonus while at least one Roblox friend is in the same server.
local Players = game:GetService("Players")

local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").GameConfig)
local Network = require(script.Parent.Network)

local FriendService = {}
local friends: { [Player]: { [Player]: boolean } } = {}

local function link(a: Player, b: Player)
	if friends[a] and friends[b] and not friends[a][b] then
		friends[a][b], friends[b][a] = true, true
		for _, pair in { { a, b }, { b, a } } do
			Network.send(pair[1], "Notice", {
				title = `{pair[2].Name} is on shift too`,
				body = `+{math.floor(GameConfig.FriendBonus * 100 + 0.5)}% delivery pay while you play together`,
				tone = "good",
			})
		end
	end
end

function FriendService.addPlayer(player: Player)
	friends[player] = {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			task.spawn(function()
				local ok, yes = pcall(function()
					return player:IsFriendsWithAsync(other.UserId)
				end)
				if ok and yes and player.Parent and other.Parent then
					link(player, other)
				end
			end)
		end
	end
end

function FriendService.has(player: Player): boolean
	return friends[player] ~= nil and next(friends[player]) ~= nil
end

function FriendService.removePlayer(player: Player)
	friends[player] = nil
	for _, list in friends do
		list[player] = nil
	end
end

return FriendService
