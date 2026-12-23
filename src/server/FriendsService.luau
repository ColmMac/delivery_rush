--!strict
-- Friends in the same server earn a little more, and a weekly table shows who earned the most.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CareerConfig = require(Shared.CareerConfig)

local DataService = require(script.Parent.DataService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)

local FriendsService = {}
local friends: { [Player]: { [Player]: boolean } } = {}
local REFRESH, SHOWN = 120, 25

local function pushFriends(player: Player)
	local names = {}
	for friend in friends[player] or {} do
		table.insert(names, friend.DisplayName)
	end
	Network.send(player, "Friends", { names = names, bonus = CareerConfig.FriendPay })
end

function FriendsService.withFriend(player: Player): boolean
	return friends[player] ~= nil and next(friends[player]) ~= nil
end

local function meet(player: Player)
	friends[player] = friends[player] or {}
	for _, other in Players:GetPlayers() do
		if other ~= player and friends[other] then
			task.spawn(function()
				local ok, yes = pcall(function()
					return player:IsFriendsWithAsync(other.UserId)
				end)
				if ok and yes and friends[player] and friends[other] then
					friends[player][other], friends[other][player] = true, true
					pushFriends(player)
					pushFriends(other)
					for me, them in { [player] = other, [other] = player } do
						Network.send(
							me,
							"Notice",
							{ title = `{them.DisplayName} is here!`, body = `+{CareerConfig.FriendPay * 100}% pay while you play together`, tone = "good" }
						)
					end
				end
			end)
		end
	end
end

-- weekly table -----------------------------------------------------------------------------------
local function thisWeek(): number
	return os.time() // 86400 // 7
end

local dirty: { [number]: number } = {} -- userId -> earned this week, waiting to be written
local board: { { id: number, name: string, cash: number } } = {}
local names: { [number]: string } = {}
local opened: { [number]: OrderedDataStore } = {}

local function store(week: number): OrderedDataStore?
	if not opened[week] then
		local ok, result = pcall(function()
			return DataStoreService:GetOrderedDataStore(`DeliveryRush_Week_{week}`)
		end)
		if ok then
			opened[week] = result
		end
	end
	return opened[week]
end

local function nameOf(id: number): string
	if not names[id] then
		local here = Players:GetPlayerByUserId(id)
		if here then
			names[id] = here.DisplayName
		else
			local ok, name = pcall(function()
				return Players:GetNameFromUserIdAsync(id)
			end)
			if not ok then
				return "Driver"
			end
			names[id] = name
		end
	end
	return names[id]
end

function FriendsService.push(player: Player)
	local data = DataService.get(player)
	if data then
		local mine = if data.week.id == thisWeek() then data.week.cash else 0
		Network.send(player, "Board", { rows = board, mine = mine, me = player.UserId, endsAt = (thisWeek() + 1) * 7 * 86400 })
		pushFriends(player)
	end
end

local function write(id: number)
	local cash, s = dirty[id], store(thisWeek())
	if cash and s then
		dirty[id] = nil
		local ok = pcall(function()
			s:SetAsync(tostring(id), cash)
		end)
		if not ok then
			dirty[id] = dirty[id] or cash -- try again next time
		end
	end
end

function FriendsService.refresh()
	for id in table.clone(dirty) do
		write(id)
	end
	local s = store(thisWeek())
	if not s then
		return
	end
	local ok, page = pcall(function()
		return (s:GetSortedAsync(false, SHOWN) :: any):GetCurrentPage()
	end)
	if ok then
		local rows = {}
		for _, entry in page do
			local id = tonumber(entry.key)
			if id then
				table.insert(rows, { id = id, name = nameOf(id), cash = entry.value })
			end
		end
		board = rows
		for _, player in Players:GetPlayers() do
			FriendsService.push(player)
		end
	end
end

function FriendsService.start()
	Moments.on("Joined", meet)
	Players.PlayerRemoving:Connect(function(player)
		friends[player] = nil
		for other, list in friends do
			if list[player] then
				list[player] = nil
				pushFriends(other)
			end
		end
		write(player.UserId)
	end)
	Moments.on("Delivered", function(player, info)
		local data = DataService.get(player)
		if data then
			if data.week.id ~= thisWeek() then
				data.week = { id = thisWeek(), cash = 0 }
			end
			data.week.cash += info.payout.total
			dirty[player.UserId] = data.week.cash
		end
	end)
	task.spawn(function()
		while true do
			FriendsService.refresh()
			task.wait(REFRESH)
		end
	end)
end

return FriendsService
