--!strict
-- Opens Roblox purchase prompts and looks up live prices.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").MonetizationConfig)

local Purchases = {}
local prices: { [number]: number } = {}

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
	if isPass(item) then
		MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, item.id)
	else
		MarketplaceService:PromptProductPurchase(Players.LocalPlayer, item.id)
	end
end

-- Looks sold for Robux stay hidden until they are for sale. In Studio they always show, so they can be tried out
-- (see DevTools: workspace:SetAttribute("Dev", "pass") or "robux NebulaWrap").
function Purchases.shown(item: Config.Item): boolean
	return item.id > 0 or RunService:IsStudio()
end

function Purchases.passShown(): boolean
	return Purchases.shown(Config.ByKey.SeasonPass)
end

function Purchases.start()
	for _, list in { Config.Passes, Config.Products } do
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
