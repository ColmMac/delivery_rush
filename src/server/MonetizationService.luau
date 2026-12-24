--!strict
-- Gamepasses and developer products. Grants are idempotent and only confirmed to Roblox once saved.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.MonetizationConfig)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local SeasonService = require(script.Parent.SeasonService)

local MonetizationService = {}
local MAX_RECEIPTS = 60

local function grantPass(player: Player, item: Config.Item)
	EconomyService.setPass(player, item.key, item.vehicle)
	EconomyService.pushProfile(player)
end

function MonetizationService.addPlayer(player: Player)
	for _, item in Config.Passes do
		if item.id > 0 then
			task.spawn(function()
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, item.id)
				end)
				if ok and owns and player.Parent then
					grantPass(player, item)
				end
			end)
		end
	end
end

local STREAK_FALLBACK = 8000

local function apply(player: Player, item: Config.Item): boolean
	local data = DataService.get(player)
	if not data then
		return false
	end
	if item.cash then
		data.cash += item.cash
	elseif item.season then
		SeasonService.addPass(data)
	elseif item.boostMinutes then
		data.boostLeft += item.boostMinutes * 60
	elseif item.key == "StreakSaver" then
		if not EconomyService.restoreStreak(player) then
			data.cash += STREAK_FALLBACK -- the streak was gone (say, after changing server): never take money for nothing
		end
	else
		return false
	end
	return true
end

function MonetizationService.processReceipt(info: { PlayerId: number, ProductId: number, PurchaseId: string }): Enum.ProductPurchaseDecision
	local NotYet, Granted = Enum.ProductPurchaseDecision.NotProcessedYet, Enum.ProductPurchaseDecision.PurchaseGranted
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local item = Config.ProductById[info.ProductId]
	if not player or not item then
		return NotYet
	end
	local profile = DataService.waitForProfile(player, 20)
	if not profile or not profile.persistent then
		return NotYet -- never take money for something we cannot save
	end
	local data = profile.data
	if not table.find(data.receipts, info.PurchaseId) then
		if not apply(player, item) then
			return NotYet
		end
		table.insert(data.receipts, info.PurchaseId)
		while #data.receipts > MAX_RECEIPTS do
			table.remove(data.receipts, 1)
		end
		EconomyService.pushProfile(player)
		QuestService.push(player)
		if item.season then
			SeasonService.settle(player)
		end
		Network.send(player, "Purchased", { name = item.name, text = item.text })
	end
	-- if this save fails Roblox calls again, and the receipt list stops a double grant
	return if DataService.save(player) then Granted else NotYet
end

function MonetizationService.start()
	MarketplaceService.ProcessReceipt = MonetizationService.processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local item = Config.PassById[passId]
		if purchased and item then
			grantPass(player, item)
			Network.send(player, "Purchased", { name = item.name, text = item.text })
		end
	end)
end

return MonetizationService
