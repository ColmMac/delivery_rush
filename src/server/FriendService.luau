--!strict
-- Knows which Roblox friends share this server. Friends in town earn each other a small bonus.
local Players = game:GetService("Players")

local EventConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").EventConfig)
local Network = require(script.Parent.Network)

local FriendService = {}

local RECHECK = 180 -- seconds; people make friends while playing
local friends: { [Player]: { [Player]: boolean } } = {}

function FriendService.push(player: Player)
	local names = {}
	for other in friends[player] or {} do
		table.insert(names, other.DisplayName)
	end
	Network.send(player, "Friends", { names = names, bonus = EventConfig.FriendBonus })
end

local function link(a: Player, b: Player, on: boolean)
	local listA, listB = friends[a], friends[b]
	if not listA or not listB or (listA[b] == true) == on then
		return -- one of them left while we were asking, or nothing changed
	end
	listA[b] = if on then true else nil
	listB[a] = if on then true else nil
	FriendService.push(a)
	FriendService.push(b)
end

local function compare(a: Player, b: Player)
	local ok, are = pcall(function()
		return a:IsFriendsWithAsync(b.UserId)
	end)
	if ok then -- a failed request keeps the last answer
		link(a, b, are == true)
	end
end

function FriendService.any(player: Player): boolean
	return next(friends[player] or {}) ~= nil
end

function FriendService.addPlayer(player: Player)
	friends[player] = {}
	FriendService.push(player)
	for other in friends do
		if other ~= player then
			task.spawn(compare, player, other)
		end
	end
end

function FriendService.removePlayer(player: Player)
	local list = friends[player]
	friends[player] = nil
	for other in list or {} do
		if friends[other] then
			friends[other][player] = nil
			FriendService.push(other)
		end
	end
end

function FriendService.start()
	task.spawn(function()
		while true do
			task.wait(RECHECK)
			local list = Players:GetPlayers()
			for i, a in list do
				for j = i + 1, #list do
					if friends[a] and friends[list[j]] then
						compare(a, list[j]) -- one at a time, so this never bursts
					end
				end
			end
		end
	end)
end

return FriendService
