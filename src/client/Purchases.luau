--!strict
-- Opens Roblox purchase prompts and looks up live prices.
local AdService = game:GetService("AdService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").MonetizationConfig)
local Net = require(script.Parent.Net)

local Purchases = {}
local prices: { [number]: number } = {}
local clubPrice: string? = nil

local function isPass(item: Config.Item): boolean
	return Config.PassById[item.id] ~= nil
end

function Purchases.robux(item: Config.Item): number
	return prices[item.id] or item.robux
end

function Purchases.price(item: Config.Item): string
	return `R$ {Purchases.robux(item)}`
end

function Purchases.buy(item: Config.Item)
	if item.id <= 0 then
		return
	end
	Net.track("Offer", item.key)
	if isPass(item) then
		MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, item.id)
	else
		MarketplaceService:PromptProductPurchase(Players.LocalPlayer, item.id)
	end
end

-- What the monthly club costs, in whatever money Roblox charges this player
function Purchases.clubPrice(): string
	return clubPrice or `R$ {Config.Club.robux}`
end

function Purchases.clubShown(): boolean
	return Config.Club.subscription ~= "" or RunService:IsStudio()
end

function Purchases.joinClub()
	if Config.Club.subscription ~= "" then
		Net.track("Offer", Config.Club.key)
		MarketplaceService:PromptSubscriptionPurchase(Players.LocalPlayer, Config.Club.subscription)
	end
end

function Purchases.privateServer()
	(MarketplaceService :: any):PromptVIPServerPurchase(Players.LocalPlayer)
end

-- Asks Roblox if there is an ad to show this player at this moment
function Purchases.adReady(): boolean
	if not Config.Ads.on or Config.ByKey.AdBoost.id <= 0 then
		return false
	end
	local ok, result = pcall(function()
		return (AdService :: any):GetAdAvailabilityNowAsync((Enum :: any).AdFormat.RewardedVideo)
	end)
	return ok and result.AdAvailabilityResult == (Enum :: any).AdAvailabilityResult.IsAvailable
end

-- Looks sold for Robux stay hidden until they are for sale. In Studio they always show, so they can be tried out
-- (see DevTools: workspace:SetAttribute("Dev", "pass") or "robux NebulaWrap").
function Purchases.shown(item: Config.Item): boolean
	return item.id > 0 or RunService:IsStudio()
end

function Purchases.passShown(): boolean
	return Purchases.shown(Config.ByKey.SeasonPass)
end

-- The cash track is in the shop until its last step is taken
function Purchases.trackShown(profile: any): boolean
	return (Config.TrackOpen or RunService:IsStudio()) and profile.track < #Config.Track
end

-- Its next step costs nothing
function Purchases.trackFree(profile: any): boolean
	return Purchases.trackShown(profile) and Config.Track[profile.track + 1].robux == 0
end

function Purchases.start()
	if Config.Club.subscription ~= "" then
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetSubscriptionProductInfoAsync(Config.Club.subscription)
			end)
			clubPrice = if ok and info then info.DisplayPrice else nil
		end)
	end
	local gifts = {}
	for _, gift in Config.GiftFor do
		table.insert(gifts, gift)
	end
	for _, list in { Config.Passes, Config.Products, Config.Track, gifts } do
		for _, item in list do
			if item.id > 0 then
				task.spawn(function()
					local ok, info = pcall(function()
						return MarketplaceService:GetProductInfo(item.id, if isPass(item) then Enum.InfoType.GamePass else Enum.InfoType.Product)
					end)
					if ok and info and info.PriceInRobux then
						prices[item.id] = info.PriceInRobux
					end
				end)
			end
		end
	end
end

return Purchases
