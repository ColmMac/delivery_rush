--!strict
-- Gamepasses, developer products, the monthly club and ad rewards. Grants are idempotent and only confirmed to Roblox once
-- saved. Gifts travel through GiftService.
local AdService = game:GetService("AdService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.MonetizationConfig)
local Format = require(Shared.Format)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local DepotService = require(script.Parent.DepotService)
local EconomyService = require(script.Parent.EconomyService)
local GiftService = require(script.Parent.GiftService)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local RaidService = require(script.Parent.RaidService)
local SeasonService = require(script.Parent.SeasonService)
local TitleService = require(script.Parent.TitleService)
local Treat = require(script.Parent.Treat)
local VehicleService = require(script.Parent.VehicleService)

local MonetizationService = {}
local MAX_RECEIPTS = 60
local RETRY = { 0, 2, 5, 15, 45, 120 } -- seconds between tries at asking Roblox what somebody owns
local STREAK_FALLBACK = 8000

local function today(): number
	return os.time() // 86400
end

-- The Starter Pack's cash: once ever, and only for a pass that was really bought and a save that will keep it
local function starter(player: Player, item: Config.Item)
	local profile = DataService.waitForProfile(player, 20)
	if not profile or not profile.persistent or profile.data.shop.starter then
		return
	end
	profile.data.shop.starter = true
	profile.data.cash += item.cash or 0
	profile.data.boostLeft += (item.boostMinutes or 0) * 60
	QuestService.push(player)
	task.spawn(DataService.save, player)
end

-- `trial`: only borrowed from Roblox for a few days, so nothing that lasts may come of it
local function grantPass(player: Player, item: Config.Item, trial: boolean?)
	EconomyService.setPass(player, item.key, item.vehicle, trial)
	if item.starter and not trial then
		starter(player, item)
	end
	if item.key == "DepotManager" then
		DepotService.manage(player)
	elseif item.key == "CourierPlus" then
		TitleService.show(player)
	elseif item.key == "NumberPlate" or item.key == "HornPack" then
		VehicleService.dress(player)
	end
	EconomyService.pushProfile(player)
end

-- Asks Roblox until there is an answer: a pass that was paid for must never be missing because one request failed.
-- `bought` = the player's own computer says they have just paid, so a "no" may only be Roblox being slow. It may also be a
-- lie, so nothing is handed over before Roblox agrees.
local function confirm(player: Player, item: Config.Item, bought: boolean?)
	local told = not bought
	local function give(trial: boolean?)
		grantPass(player, item, trial)
		if not told then
			told = true
			Analytics.robux(player, item.key, item.robux, true)
			Network.send(player, "Purchased", { name = item.name, text = item.text })
		end
	end
	for _, delay in RETRY do
		task.wait(delay)
		if not player.Parent then
			return
		end
		local ok, state = pcall(function()
			return (MarketplaceService :: any):GetPassOwnershipAsync(player, item.id)
		end)
		if ok and state.Owned then
			give()
			return
		elseif ok and state.Active then
			give(true)
			if not bought then
				return
			end
		elseif ok and not bought then
			return
		elseif not EconomyService.hasPass(player, item.key) then
			-- the older question still says whether they may use it, and Roblox renews its answer after every purchase
			local fine, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, item.id)
			end)
			if fine and has then
				give(true)
			end
		end
	end
	if not told then
		Network.send(
			player,
			"Notice",
			{ title = "Still waiting for Roblox", body = `If you bought {item.name}, it will be here when you rejoin`, tone = "warn" }
		)
	end
end

-- The purchase window has closed. A cheater can send this without paying, and as often as they like.
local checking: { [Player]: { [string]: boolean } } = {}
local function passBought(player: Player, item: Config.Item)
	local busy = checking[player] or {}
	if busy[item.key] or EconomyService.keeps(player, item.key) then
		return
	end
	checking[player], busy[item.key] = busy, true
	local ok, problem = pcall(confirm, player, item, true)
	busy[item.key] = nil
	if not next(busy) then
		checking[player] = nil
	end
	if not ok then
		warn(`[Shop] {item.key} for {player.Name}: {problem}`)
	end
end

-- One pay packet for each day a member plays
local function clubDay(player: Player)
	local data = DataService.get(player)
	if data and data.shop.clubDay < today() then
		data.shop.clubDay = today()
		data.boostLeft += Config.Club.boostMinutes * 60
		local cash = EconomyService.scale(player, Config.Club.cash)
		EconomyService.grant(player, cash, 0)
		QuestService.push(player)
		Network.send(player, "Notice", {
			icon = Config.Club.icon,
			title = "Courier Club pay packet",
			body = `+{Format.money(cash)} and {Config.Club.boostMinutes} minutes of 2x cash`,
			tone = "good",
			sound = "Purchase",
		})
	end
end

local function checkClub(player: Player)
	for _, delay in RETRY do
		task.wait(delay)
		if not player.Parent then
			return
		end
		local ok, state = pcall(function()
			return MarketplaceService:GetUserSubscriptionStatusAsync(player, Config.Club.subscription)
		end)
		if ok then
			if state.IsSubscribed then
				EconomyService.setPass(player, Config.Club.key, nil, true)
				clubDay(player)
			else
				EconomyService.clearPass(player, Config.Club.key)
			end
			TitleService.show(player)
			EconomyService.pushProfile(player)
			return
		end
	end
end

function MonetizationService.addPlayer(player: Player)
	local data = DataService.get(player)
	for _, item in Config.Passes do
		if data and data.shop.gifted[item.key] then
			grantPass(player, item)
		elseif item.id > 0 then
			task.spawn(confirm, player, item)
		end
	end
	if Config.Club.subscription ~= "" then
		task.spawn(checkClub, player)
	end
end

-- One step of the cash track. Whatever was paid for is handed over, even a step bought twice or out of turn; only the next
-- one in the row moves the track on. Gives back what to tell the player.
local function takeStep(player: Player, data: DataService.SaveData, item: Config.Item): string
	local text = item.text
	data.cash += item.cash or 0
	data.boostLeft += (item.boostMinutes or 0) * 60
	if item.step == data.shop.track + 1 then
		data.shop.track += 1
	end
	if item.brings then
		local _, instead = MonetizationService.receive(player, Config.ByKey[item.brings])
		if instead then
			text = `{Format.money((item.cash or 0) + instead)}. You had the {Config.ByKey[item.brings].name} already`
		end
	end
	Analytics.custom(player, "CashTrack", item.step or 0)
	return text
end

-- The second value is what to tell the player, if it is not the item's own text
local function apply(player: Player, item: Config.Item): (boolean, string?)
	local data = DataService.get(player)
	if not data then
		return false
	end
	if item.step then
		return true, takeStep(player, data, item)
	elseif item.cash then
		data.cash += item.cash
	elseif item.season then
		SeasonService.addPass(data)
	elseif item.boostMinutes then
		data.boostLeft += item.boostMinutes * 60
		if item.ad then
			data.shop.ads = (if data.shop.adDay == today() then data.shop.ads else 0) + 1
			data.shop.adDay = today()
		end
	elseif item.treatMinutes then
		Treat.add(item.treatMinutes, player.DisplayName)
	elseif item.event then
		table.insert(data.shop.events, item.event) -- EventService starts it as soon as the town is free
	elseif item.key == "StreakSaver" then
		if not EconomyService.restoreStreak(player) then
			data.cash += STREAK_FALLBACK -- the streak was gone (say, after changing server): never take money for nothing
		end
	else
		return false
	end
	return true
end

-- Gives a player anything in the shop that somebody else, or nobody, has paid Roblox for. The number is the cash they got
-- instead, because they had it already. `bought`: as if they had bought the pass themselves (DevTools).
function MonetizationService.receive(player: Player, item: Config.Item, bought: boolean?): (boolean, number?)
	local data = DataService.get(player)
	if not data then
		return false, nil
	end
	local cash: number? = nil
	if not Config.IsPass[item.key] then
		if not apply(player, item) then
			return false, nil
		end
	elseif not bought and EconomyService.keeps(player, item.key) then
		cash = item.robux * Config.GiftCash
		data.cash += cash :: number
	else
		if not bought then
			data.shop.gifted[item.key] = true
		end
		grantPass(player, item)
	end
	EconomyService.pushProfile(player)
	QuestService.push(player)
	if item.season then
		SeasonService.settle(player)
	end
	return true, cash
end

type Receipt = { PlayerId: number, ProductId: number, PurchaseId: string }
local NotYet, Granted = Enum.ProductPurchaseDecision.NotProcessedYet, Enum.ProductPurchaseDecision.PurchaseGranted

local function process(info: Receipt): Enum.ProductPurchaseDecision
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
		local name, text = item.name, item.text
		if item.giftOf and data.shop.giving[item.giftOf] then
			local sent, to = GiftService.send(player, item.giftOf, info.PurchaseId)
			if not sent then
				return NotYet
			end
			name, text = "Gift sent!", `{item.name} is on its way to {to}`
			Analytics.custom(player, "Gift", item.robux, `Item - {item.giftOf}`)
		elseif item.giftOf then -- nobody was picked: the buyer keeps it
			local kept, cash = MonetizationService.receive(player, Config.ByKey[item.giftOf])
			if not kept then
				return NotYet
			end
			text = if cash then `You had it already, so you got {Format.money(cash)}` else text
		else
			local done, told = apply(player, item)
			if not done then
				return NotYet
			end
			text = told or text
		end
		Analytics.robux(player, item.key, item.robux, true)
		table.insert(data.receipts, info.PurchaseId)
		while #data.receipts > MAX_RECEIPTS do
			table.remove(data.receipts, 1)
		end
		EconomyService.pushProfile(player)
		QuestService.push(player)
		if item.season then
			SeasonService.settle(player)
		end
		Network.send(player, "Purchased", { name = name, text = text })
	end
	-- if this save fails Roblox calls again, and the receipt list stops a double grant
	return if DataService.save(player) then Granted else NotYet
end

-- Posting a gift takes a moment. If Roblox asks about the same purchase again meanwhile, it has to wait for the first answer.
local processing: { [string]: boolean } = {}
function MonetizationService.processReceipt(info: Receipt): Enum.ProductPurchaseDecision
	if processing[info.PurchaseId] then
		return NotYet
	end
	processing[info.PurchaseId] = true
	local ok, decision = pcall(process, info)
	processing[info.PurchaseId] = nil
	if not ok then
		warn(`[Shop] receipt {info.PurchaseId}: {decision}`)
		return NotYet
	end
	return decision
end

-- The next step of the cash track, if it is a free one
function MonetizationService.claimTrack(player: Player): (boolean, string?)
	local data = DataService.get(player)
	local item = data and Config.Track[data.shop.track + 1]
	if not data or not item or item.robux > 0 or not (Config.TrackOpen or RunService:IsStudio()) then
		return false, "Nothing free to claim right now"
	end
	local _, text = apply(player, item)
	EconomyService.pushProfile(player)
	QuestService.push(player)
	Network.send(player, "Purchased", { name = item.name, text = text or item.text })
	task.spawn(DataService.save, player)
	return true
end

-- The reward itself comes as a receipt for AdBoost, once the ad has been watched to the end
function MonetizationService.watchAd(player: Player): (boolean, string?)
	local data, item, vehicle = DataService.get(player), Config.ByKey.AdBoost, VehicleService.get(player)
	if not data or not Config.Ads.on or item.id <= 0 then
		return false, "No ads right now"
	elseif data.shop.adDay == today() and data.shop.ads >= Config.Ads.perDay then
		return false, "That was the last one today"
	elseif RaidService.isActive(player) or (vehicle and vehicle.chassis.AssemblyLinearVelocity.Magnitude > 5) then
		return false, "Stop somewhere safe first"
	end
	local ok, result = pcall(function()
		local reward = (AdService :: any):CreateAdRewardFromDevProductId(item.id)
		return (AdService :: any):ShowRewardedVideoAdAsync(player, reward)
	end)
	if ok and result == (Enum :: any).ShowAdResult.ShowCompleted then
		return true
	end
	return false, "The ad did not finish"
end

function MonetizationService.start()
	GiftService.receive = MonetizationService.receive
	GiftService.start()
	Network.handle("WatchAd", 5, MonetizationService.watchAd)
	Network.handle("ClaimTrack", 0.5, MonetizationService.claimTrack)
	MarketplaceService.ProcessReceipt = MonetizationService.processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local item = Config.PassById[passId]
		if purchased and item then
			passBought(player, item)
		elseif item then
			Analytics.robux(player, item.key, item.robux, false)
		end
	end)
	-- a gift that was not bought after all is forgotten, so it can never turn up later
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, purchased)
		local player, item = Players:GetPlayerByUserId(userId), Config.ProductById[productId]
		local data = player and DataService.get(player)
		if player and item and not purchased then
			Analytics.robux(player, item.key, item.robux, false)
		end
		if data and item and item.giftOf and not purchased then
			data.shop.giving[item.giftOf] = nil
		end
	end)
	if Config.Club.subscription ~= "" then
		Players.UserSubscriptionStatusChanged:Connect(function(player, id)
			if id == Config.Club.subscription then
				checkClub(player)
			end
		end)
		task.spawn(function()
			while true do
				task.wait(60) -- for whoever plays past midnight
				for _, player in Players:GetPlayers() do
					if EconomyService.hasPass(player, Config.Club.key) then
						task.spawn(clubDay, player)
					end
				end
			end
		end)
	end
end

return MonetizationService
