--!strict
--[[
	Presents bought for somebody else.

	1. PrepareGift: before Roblox asks for the Robux, who it is for goes into the buyer's save. A receipt only says who paid.
	2. The receipt puts the gift in the other player's mailbox, a DataStore entry of its own, whether they are here or not.
	3. collect() empties the mailbox: at once if they are in this server, otherwise the next time they join.

	The purchase id is the gift's name all the way, so however often a step is repeated the gift arrives once.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)

export type Gift = { id: string, key: string, from: string, note: number }

local GiftService = {}
local REMEMBERED, TRIES = 60, 3
local busy: { [Player]: string } = {}

-- Hands over what is in a gift. Set by MonetizationService, which knows how. The number is cash given instead.
GiftService.receive = nil :: ((player: Player, item: MonetizationConfig.Item) -> (boolean, number?))?

local mailbox: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(`{GameConfig.Data.StoreName}_Gifts`)
	end)
	mailbox = if ok then result else nil
end

-- Changes a mailbox; `change` returns nil to leave it as it is. False if that failed.
local function open(userId: number, change: ({ Gift }) -> { Gift }?): boolean
	for attempt = 1, TRIES do
		local ok, err = pcall(function()
			(mailbox :: any):UpdateAsync(`Gift_{userId}`, function(old)
				local list = change(if type(old) == "table" and type(old.list) == "table" then old.list else {})
				if not list then
					return nil
				end
				return { list = list }, { userId }
			end)
		end)
		if ok then
			return true
		end
		warn(`[Gifts] mailbox of {userId}, attempt {attempt}: {err}`)
		task.wait(attempt)
	end
	return false
end

-- True once the gift is safely in the mailbox
function GiftService.post(userId: number, gift: Gift): boolean
	return open(userId, function(list)
		for _, other in list do
			if other.id == gift.id then
				return nil
			end
		end
		table.insert(list, gift)
		return list
	end)
end

local function empty(player: Player)
	local profile = DataService.waitForProfile(player, 30)
	local receive = GiftService.receive
	if not profile or not profile.persistent or not receive then
		return -- it stays in the mailbox until it can be saved
	end
	local waiting: { Gift } = {}
	if not open(player.UserId, function(list)
		waiting = list
		return nil
	end) or #waiting == 0 then
		return
	end
	local shop, news, done = profile.data.shop, {}, {}
	for _, gift in waiting do
		local item = MonetizationConfig.ByKey[gift.key]
		if table.find(shop.got, gift.id) then
			done[gift.id] = true
		elseif item and player.Parent then
			local ok, cash = receive(player, item)
			if ok then
				table.insert(shop.got, gift.id)
				done[gift.id] = true
				table.insert(news, { key = gift.key, from = gift.from, note = gift.note, cash = cash })
			end
		end
	end
	while #shop.got > REMEMBERED do
		table.remove(shop.got, 1)
	end
	if #news > 0 then
		Network.send(player, "Gifts", news)
	end
	-- only out of the mailbox once it is in the save
	if next(done) and DataService.save(player) then
		open(player.UserId, function(list)
			local left = {}
			for _, gift in list do
				if not done[gift.id] then
					table.insert(left, gift)
				end
			end
			return left
		end)
	end
end

function GiftService.collect(player: Player)
	if busy[player] then
		busy[player] = "again"
		return
	end
	repeat
		busy[player] = "now"
		local ok, err = pcall(empty, player)
		if not ok then
			warn("[Gifts]", err)
		end
	until busy[player] ~= "again"
	busy[player] = nil
end

-- Puts a paid gift on its way. False if it could not be stored, so Roblox has to ask again.
function GiftService.send(player: Player, key: string, purchaseId: string): (boolean, string?)
	local data = DataService.get(player)
	local to = data and data.shop.giving[key]
	if not data or not to then
		return false
	end
	if not GiftService.post(to.to, { id = purchaseId, key = key, from = player.DisplayName, note = to.note }) then
		return false
	end
	data.shop.giving[key] = nil
	local receiver = Players:GetPlayerByUserId(to.to)
	if receiver then
		task.spawn(GiftService.collect, receiver)
	end
	return true, to.name
end

function GiftService.prepare(player: Player, key: unknown, userId: unknown, note: unknown): (boolean, string?)
	local gift = if type(key) == "string" then MonetizationConfig.GiftFor[key] else nil
	if not gift or gift.id <= 0 or type(userId) ~= "number" or type(note) ~= "number" or not MonetizationConfig.GiftNotes[note] then
		return false, "That can't be given"
	end
	local receiver = Players:GetPlayerByUserId(userId)
	local theirs, profile = receiver and DataService.get(receiver), DataService.waitForProfile(player, 5)
	if not receiver or not theirs then
		return false, "They have just left"
	elseif receiver == player then
		return false, "Pick somebody else"
	elseif EconomyService.keeps(receiver, key :: string) or (key == "SeasonPass" and theirs.season.pass) then
		return false, `{receiver.DisplayName} already has that`
	elseif not profile or not profile.persistent then
		return false, "Your save is not working right now, so gifts are off"
	end
	profile.data.shop.giving[key :: string] = { to = userId, name = receiver.DisplayName, note = note }
	if not DataService.save(player) then
		return false, "That didn't work. Try again"
	end
	return true
end

function GiftService.start()
	Network.handle("PrepareGift", 3, GiftService.prepare) -- it saves every time, and Roblox allows a server only so many saves
end

return GiftService
