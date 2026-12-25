--!strict
--[[
	The cash track at the top of the shop: two rows of prizes, taken in order. The next one is bright, the ones after it are
	locked, and some cost nothing. Every prize and every price can be seen from the start. It leaves the shop once the last
	step is taken.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local MonetizationConfig = require(Shared.MonetizationConfig)

local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Kit = require(script.Parent.Plate)
local Preview = require(script.Parent.Preview)
local Shiny = require(script.Parent.Shiny)
local Toasts = require(script.Parent.Toasts)

type Item = MonetizationConfig.Item
local rgb = Color3.fromRGB
local CENTRE = Enum.TextXAlignment.Center

local ACROSS, W, H = 4, 208, 128
local GAP, DOWN = 22, 10 -- between two tiles side by side, and between the rows
local LEFT, TOP, ABOVE = 14, 50, 4
local TALL = TOP + H * 2 + DOWN + 12

local LOOK: { [string]: Shiny.Pair } = {
	cash = { rgb(134, 238, 92), rgb(18, 134, 48) },
	boost = { rgb(255, 190, 70), rgb(232, 84, 16) },
	car = { rgb(84, 226, 255), rgb(16, 82, 196) },
	done = { rgb(74, 88, 116), rgb(38, 44, 66) },
}

local claiming = false
local function claim()
	if claiming then
		return
	end
	claiming = true
	local ok, message = Net.call("ClaimTrack")
	claiming = false
	if not ok then
		Toasts.notice(tostring(message or "Try again in a moment"), nil, "warn")
	end
end

local function tile(f: Frame, item: Item, n: number, p: any)
	local done, now = n <= p.track, n == p.track + 1
	local column, line = (n - 1) % ACROSS, (n - 1) // ACROSS
	local x, y = LEFT + column * (W + GAP), TOP + line * (H + DOWN)
	local kind = if done then "done" elseif item.brings then "car" elseif item.boostMinutes then "boost" else "cash"
	local card = Shiny.card(
		{ Name = item.key, Parent = f, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(W, H), ZIndex = 3 },
		LOOK[kind],
		{ rim = if now then Shiny.Gold else nil, plain = not now }
	)

	-- somebody who has the car already gets cash for it, and is told so before paying
	local pass = item.brings and MonetizationConfig.ByKey[item.brings]
	local swapped = pass ~= nil and not done and p.passes[pass.key] == true
	local text = item.text
	if pass and swapped then
		text = Format.money((item.cash or 0) + pass.robux * MonetizationConfig.GiftCash)
	end
	if pass and pass.vehicle and not swapped then
		Preview.create(card, pass.vehicle, {}, { Position = UDim2.fromOffset(29, -14), Size = UDim2.fromOffset(150, 84), ZIndex = 4 })
	else
		Kit.icon(card, if swapped then "gold" else item.icon, W / 2 - 37, -9, 74, { ZIndex = 4, ImageTransparency = if done then 0.5 else 0 })
	end
	Shiny.text(card, tostring(n), 10, 5, 40, 20, { Line = 2.5 })
	local words = Shiny.text(card, text, 6, 60, W - 12, 23, { Name = "Prize", TextXAlignment = CENTRE, TextTransparency = if done then 0.35 else 0 })
	Kit.fit(words, words, 23)

	if done then
		Kit.icon(card, "check", W / 2 - 18, 89, 34, { Name = "Done", ZIndex = 6 })
	else
		local price = if item.robux == 0 then "FREE" else `{Shiny.Robux} {Format.commas(Purchases.robux(item))}`
		local button = Shiny.button(
			{ Name = if now then "Take" else "Locked", Parent = card, Position = UDim2.fromOffset(12, 87), Size = UDim2.fromOffset(W - 24, 34) },
			price,
			if not now then Shiny.Grey elseif item.robux == 0 then Shiny.Gold else Shiny.Green,
			22,
			function()
				if not now then
					Toasts.notice(`Take step {p.track + 1} first`, nil, "warn")
				elseif item.robux == 0 then
					claim()
				elseif item.id <= 0 then
					Toasts.notice("Not on sale yet", nil, "warn")
				else
					Purchases.buy(item)
				end
			end,
			if now then nil else "@lock"
		)
		if now then
			Kit.pop(button, 0.8, 1, 0.5)
		end
	end
	if column < ACROSS - 1 and n < #MonetizationConfig.Track then
		Shiny.text(f, ">", x + W - 9, y + H / 2 - 24, GAP + 18, 40, {
			Name = "Arrow",
			TextXAlignment = CENTRE,
			TextColor3 = if done then Shiny.Green[1] else Color3.new(1, 1, 1),
			ZIndex = 7,
			Line = 4,
		})
	end
end

return function(list: Instance, order: number, width: number, p: any)
	local row = Kit.new("Frame", {
		Name = "CashTrackRow",
		Parent = list,
		LayoutOrder = order,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, TALL + ABOVE),
	})
	local f = Shiny.card(
		{ Name = "CashTrack", Parent = row, Position = UDim2.fromOffset(0, ABOVE), Size = UDim2.fromOffset(width, TALL) },
		{ rgb(150, 92, 255), rgb(58, 26, 168) },
		{ rim = Shiny.Gold }
	)
	local title = Shiny.text(f, "CASH TRACK", 20, 2, 330, 40, { Name = "Title", Line = 5 })
	Shiny.blend(Shiny.Gold).Parent = title
	Shiny.text(f, "Take them in order. Each one opens the next!", 296, 14, 420, 19)
	if Purchases.trackFree(p) then
		Shiny.ribbon(f, "FREE PRIZE READY", Shiny.Green, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromOffset(width - 14, 11),
			Size = UDim2.fromOffset(186, 30),
		})
	end
	for n, item in MonetizationConfig.Track do
		tile(f, item, n, p)
	end
end
