--!strict
--[[
	The shop: wide banners for the offers and bundles, with the player's own car standing out of the frame, and bright cards
	for the rest. Looks sold one by one are not here, because the garage sells them on the car itself.
	"Gift" turns every price into a present for somebody else in the server; the wraps can be given that way too.

	Rules (docs/vault/Design/Shop and fairness.md): prices always on the button, and every saving or "+53%" is worked out
	from the real prices. No countdowns, no made-up discounts, nothing random.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local MonetizationConfig = require(Shared.MonetizationConfig)
local SeasonConfig = require(Shared.SeasonConfig)
local StyleConfig = require(Shared.StyleConfig)
local UnlockConfig = require(Shared.UnlockConfig)
local VehicleConfig = require(Shared.VehicleConfig)

local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local CashTrack = require(script.Parent.CashTrack)
local Garage = require(script.Parent.Garage)
local Gifts = require(script.Parent.Gifts)
local Kit = require(script.Parent.Plate)
local Live = require(script.Parent.Live)
local Looks = require(script.Parent.Looks)
local PackArt = require(script.Parent.PackArt)
local Personal = require(script.Parent.Personal)
local Preview = require(script.Parent.Preview)
local SeasonLook = require(script.Parent.SeasonLook)
local Shiny = require(script.Parent.Shiny)
local Toasts = require(script.Parent.Toasts)

type Item = MonetizationConfig.Item
type Pair = Shiny.Pair
local rgb = Color3.fromRGB
local CENTRE = Enum.TextXAlignment.Center

local WIDTH = 926
local BANNER, OVER = 206, 26 -- height of a banner, and how far its car may stand out above it
local EFFECTS = { glowStyle = "Glow", smoke = "Smoke", flame = "Nitro", marks = "Skids" }

-- The colours of each card, and the sticker over the corner of its picture
local PAINT: { [string]: { colors: Pair, sticker: string?, stickerColors: Pair?, words: string? } } = {
	PriorityDispatch = { colors = { rgb(255, 138, 208), rgb(196, 30, 124) }, sticker = "+1" },
	Overdrive = { colors = { rgb(92, 196, 255), rgb(18, 82, 214) }, sticker = "x2" },
	ArmouredCargo = { colors = { rgb(178, 126, 255), rgb(88, 34, 208) }, sticker = "-50%", stickerColors = Shiny.Blue },
	DepotManager = { colors = { rgb(120, 232, 86), rgb(22, 138, 52) }, sticker = "x3" },
	NumberPlate = { colors = { rgb(255, 214, 82), rgb(232, 126, 16) } },
	HornPack = { colors = { rgb(255, 118, 96), rgb(208, 26, 42) }, sticker = "+4" },
	Boost30 = { colors = { rgb(255, 190, 70), rgb(232, 84, 16) }, sticker = "x2" },
	TownTreat = { colors = { rgb(255, 128, 176), rgb(214, 28, 96) }, sticker = "x2", words = "2x cash for everybody here for 10 minutes" },
	StartRush = { colors = { rgb(110, 214, 255), rgb(22, 104, 222) } },
	StartCrates = { colors = { rgb(182, 132, 255), rgb(96, 40, 214) } },
	StartInvasion = { colors = { rgb(122, 236, 150), rgb(12, 128, 104) } },
	VoltEV = { colors = { rgb(84, 226, 255), rgb(16, 82, 196) } },
	BigRig = { colors = { rgb(255, 156, 66), rgb(196, 34, 28) } },
}
local CASH = { rgb(134, 238, 92), rgb(18, 134, 48) }
local TABS = {
	{ name = "Featured", icon = "star" },
	{ name = "Bundles", icon = "gift" },
	{ name = "Boosts", icon = "double" },
	{ name = "Cash", icon = "cash" },
	{ name = "Passes", icon = "crown" },
	{ name = "Cars", icon = "ev" },
}

-- What a card does besides being bought
local EXTRAS: { [string]: { words: string, page: string } } = {
	NumberPlate = { words = "Try it", page = "Plates" },
	HornPack = { words = "Listen", page = "Horns" },
}

local giving = false -- every price is a present for somebody else

local function commas(item: Item): string
	return `{Shiny.Robux} {Format.commas(Purchases.robux(item))}`
end

-- The button with the price on it. `mine` is what it says once it is owned
local function priceButton(parent: Instance, item: Item, mine: string?, x: number, y: number, w: number, h: number, press: (() -> ())?)
	local props = { Parent = parent, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) } :: { [string]: any }
	local size = math.floor(h * 0.56)
	if giving then
		if Gifts.can(item) then
			props.Name = `Gift{item.key}`
			Shiny.button(props, commas(MonetizationConfig.GiftFor[item.key]), Shiny.Pink, size, function()
				Gifts.pick(item)
			end, "@gift")
		end
		return
	end
	props.Name = "Buy"
	if mine then
		Shiny.button(props, mine, if press then Shiny.Blue else Shiny.Grey, math.floor(size * 0.86), press or function() end, if press then nil else "@check")
		return
	end
	Shiny.button(props, commas(item), Shiny.Green, size, function()
		if item.id <= 0 then
			Toasts.notice("Not on sale yet", nil, "warn")
		else
			Purchases.buy(item)
		end
	end)
end

-- A dark tile with something on it that is part of an offer
local function part(parent: Instance, name: string, words: string, x: number, y: number, w: number, h: number): Frame
	local f = Kit.new("Frame", {
		Name = name,
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
	}, { Kit.corner(12), Kit.stroke(Shiny.Black, 3), Shiny.blend({ rgb(64, 70, 104), rgb(20, 22, 38) }) }) :: Frame
	Shiny.text(f, words, -4, h - 25, w + 8, 18, { TextXAlignment = CENTRE, ZIndex = 8 })
	return f
end

-- A row of the list that holds one banner, with room above it for what stands out of the frame
local function banner(list: Instance, name: string, order: number, colors: Pair, look: any): Frame
	local row =
		Kit.new("Frame", { Name = `{name}Row`, Parent = list, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, BANNER + OVER) })
	return Shiny.card({ Name = name, Parent = row, Position = UDim2.fromOffset(0, OVER), Size = UDim2.fromOffset(WIDTH, BANNER) }, colors, look)
end

-- The player's car with these looks on it, bigger than the banner it stands on
local function hero(f: Frame, x: number, looks: { any }): Frame
	local light = Shiny.art(f, "glow", Color3.new(1, 1, 1), 0.35, { Position = UDim2.fromOffset(x - 10, -10), Size = UDim2.fromOffset(440, BANNER + 20) })
	if light then
		light.ScaleType = Enum.ScaleType.Stretch
	end
	local stage = Kit.new("Frame", {
		Name = "Hero",
		Parent = f,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, -OVER),
		Size = UDim2.fromOffset(420, BANNER + OVER + 4),
		ZIndex = 3,
	}) :: Frame
	Looks.picture(stage, looks, 0, 0, 420, BANNER + OVER + 4)
	return stage
end

local function lookOf(key: string): any
	local slot, choice = StyleConfig.lookOf(key)
	return if slot and choice then { slot = slot, choice = choice } else nil
end

local function starter(list: Instance, item: Item, order: number)
	local f = banner(list, item.key, order, { rgb(70, 190, 255), rgb(14, 62, 190) }, { rim = Shiny.Gold })
	Shiny.text(f, "STARTER PACK", 24, 12, 460, 50, { Name = "Title", Line = 5 })
	Shiny.blend(Shiny.Gold).Parent = f:FindFirstChild("Title") :: Instance
	for i, line in
		{
			{ "cash", Format.money(item.cash or 0) },
			{ "double", `2x cash, {item.boostMinutes}m` },
			{ "spray", "Airmail wrap" },
		}
	do
		local plate = part(f, `Part{i}`, line[2], 24 + (i - 1) * 150, 76, 140, 112)
		Kit.icon(plate, line[1], 26, -8, 88, { ZIndex = 5 })
	end
	local look = lookOf(item.key)
	if look then
		local stage = hero(f, 470, { look })
		Looks.tryOn(stage, "TryAirmail", { look }, UDim2.fromScale(1, 1), "Shop")
	end
	Shiny.ribbon(
		f,
		"ONCE PER PLAYER",
		Shiny.Blue,
		{ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(WIDTH - 14, -14), Size = UDim2.fromOffset(176, 28), ZIndex = 10 }
	)
	priceButton(f, item, nil, WIDTH - 194, BANNER - 72, 178, 58)
end

local function seasonBanner(list: Instance, item: Item, order: number, season: any, phone: any)
	local look = SeasonLook.of(season.id)
	local f = banner(list, item.key, order, look.card, { rim = Shiny.Gold })
	local theme = SeasonConfig.theme(season.id)
	local set = {}
	for _, id in { theme.pass.wrap, theme.pass.topper, theme.pass.tint } do
		table.insert(set, UnlockConfig.ById[id])
	end
	hero(f, 10, set)
	Shiny.text(f, season.name:upper(), 440, 10, 330, 46, { Line = 5 })
	local title = Shiny.text(f, "SEASON PASS", 440, 58, 330, 32, { Line = 4 })
	Shiny.blend(Shiny.Gold).Parent = title
	Shiny.text(
		f,
		"20 prizes on two tracks. The free one is for everyone!",
		440,
		98,
		300,
		18,
		{ TextWrapped = true, Size = UDim2.fromOffset(300, 44), TextYAlignment = Enum.TextYAlignment.Top }
	)
	Shiny.text(f, `Step {season.tier} of {#season.tiers}   -   {season.daysLeft} day{if season.daysLeft == 1 then "" else "s"} left`, 440, BANNER - 42, 330, 18)
	-- anywhere on the banner opens it
	local open = Kit.new("TextButton", { Name = "OpenPass", Parent = f, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 })
	open.Activated:Connect(function()
		phone.open("Season")
	end)
	if season.pass then
		Shiny.ribbon(
			f,
			"YOURS",
			Shiny.Green,
			{ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(WIDTH - 14, 14), Size = UDim2.fromOffset(110, 28) }
		)
	end
	if giving then
		priceButton(f, item, nil, WIDTH - 194, BANNER - 72, 178, 58)
	else
		Shiny.button(
			{ Name = "SeePass", Parent = f, Position = UDim2.fromOffset(WIDTH - 194, BANNER - 72), Size = UDim2.fromOffset(178, 58) },
			"OPEN",
			Shiny.Gold,
			32,
			function()
				phone.open("Season")
			end
		)
	end
end

-- A wide banner with one car wearing the whole set and a tile for each effect in it. A press on a tile tries it on.
local function bundle(list: Instance, item: Item, order: number, p: any)
	local thunder = item.key == "ThunderPack"
	local colors = if thunder then { rgb(40, 70, 200), rgb(24, 24, 96) } else { rgb(255, 120, 190), rgb(90, 90, 240) }
	local f = banner(list, item.key, order, colors, {
		rim = if thunder then { rgb(255, 232, 92), rgb(120, 220, 255) } else Shiny.Rainbow,
		art = function(card: Frame)
			PackArt.fill(card, if thunder then "Thunder" else "Rainbow", 16)
		end,
	})
	local carX, side = if thunder then 6 else 500, if thunder then 440 else 22

	local have, missing, apart = 0, 0, 0
	local set, effects = {}, {}
	for _, key in item.gives :: { string } do
		local single, look = MonetizationConfig.ByKey[key], lookOf(key)
		if not look then
			continue
		end
		local mine = p.passes[key] == true
		apart += Purchases.robux(single)
		have += if mine then 1 else 0
		missing += if mine then 0 else Purchases.robux(single)
		table.insert(set, look)
		effects[look.slot] = StyleConfig.choice(look.slot, look.choice)
		local plate = part(f, look.slot, EFFECTS[look.slot], side + (#set - 1) * 116, 16, 108, 108)
		local picture = Kit.new("Frame", {
			Name = "Look",
			Parent = plate,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, -10),
			Size = UDim2.fromOffset(108, 80),
			BackgroundTransparency = 1,
			ZIndex = 4,
		})
		Preview.effect(picture, look.slot, effects[look.slot])
		if mine then
			Kit.icon(plate, "check", 84, -6, 30, { ZIndex = 8 })
		end
		Looks.tryOn(plate, `Try{key}`, { look }, UDim2.fromScale(1, 1), "Shop")
	end

	-- the big car, over a pool of its own light: its smoke and flame come out behind it, which is on the right
	local stage = hero(f, carX, {})
	local tones: { Color3 } = effects.glowStyle and effects.glowStyle.colors or Shiny.Rainbow
	for i = 1, 3 do
		local w, h = 290 + i * 26, 34 + i * 14
		Kit.new("Frame", {
			Name = "Pool",
			Parent = stage,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(204, 178),
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.2 + i * 0.17,
			ZIndex = 1,
		}, { Kit.corner(h), Shiny.blend(tones, 0) })
	end
	local function behind(slot: string, x: number, y: number, scale: number, turn: number)
		if effects[slot] then
			local cloud = Kit.new("Frame", {
				Name = slot,
				Parent = stage,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(100, 80),
				BackgroundTransparency = 1,
				Rotation = turn,
				ZIndex = 1,
			}, { Kit.new("UIScale", { Scale = scale }) })
			Preview.effect(cloud, slot, effects[slot])
		end
	end
	behind("smoke", 306, 112, 1.6, 0)
	behind("flame", 374, 134, 1.25, 90)

	Shiny.text(f, item.name, side, BANNER - 72, 330, 48, { Name = "Title", Line = 5 })
	-- every figure here is worked out from the real prices, and nobody is sold a pack that costs more than what they lack
	local price, all = Purchases.robux(item), missing == 0
	local dearer = not all and missing <= price
	local under = if giving
		then "All four effects, for all their cars"
		elseif all then "All four are yours. Fit them in the garage"
		elseif dearer then `You have {have} of 4. One by one is cheaper`
		else "All four effects, for all your cars"
	Shiny.text(f, under, side, BANNER - 29, 330, 17)
	if apart > price and (giving or (not all and not dearer)) then
		Shiny.ribbon(f, `SAVE {Shiny.Robux}{apart - price}`, { rgb(255, 92, 84), rgb(222, 24, 40) }, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromOffset(WIDTH - 12, -14),
			Size = UDim2.fromOffset(130, 30),
			ZIndex = 10,
		})
	end
	priceButton(
		f,
		item,
		if all then "Yours" elseif dearer then "See them" else nil,
		WIDTH - 190,
		BANNER - 68,
		174,
		54,
		if all or dearer
			then function()
				local Phone = require(script.Parent.Phone) :: any
				Phone.close()
				Garage.open("Effects")
			end
			else nil
	)
end

local function vip(list: Instance, item: Item, order: number, p: any)
	local f = banner(list, item.key, order, { rgb(255, 206, 64), rgb(186, 84, 8) }, { rim = { rgb(255, 250, 190), rgb(255, 214, 70) } })
	Kit.icon(f, "crown", 14, -14, 92, { ZIndex = 5, Rotation = -8 })
	Shiny.text(f, item.name, 116, 14, 380, 46, { Line = 5 })
	for i, line in { { "cash", "+25% cash" }, { "tag", "Gold name" }, { "medal", "VIP title" }, { "spray", "Gilded wrap" } } do
		local plate = part(f, `Part{i}`, line[2], 22 + (i - 1) * 118, 84, 110, 104)
		Kit.icon(plate, line[1], 17, -6, 76, { ZIndex = 5 })
	end
	local look = lookOf(item.key)
	if look then
		local stage = hero(f, 498, { look })
		Looks.tryOn(stage, "TryGilded", { look }, UDim2.fromScale(1, 1), "Shop")
	end
	priceButton(f, item, if p.passes[item.key] then "Yours" else nil, WIDTH - 190, BANNER - 68, 174, 54)
end

-- Narrow and tall: picture, amount, price
local TALL = 232
local function tallCard(row: Instance, item: Item, x: number, w: number, big: string, small: string, ribbon: string?, ribbonColors: Pair?)
	local paint = PAINT[item.key]
	local f = Shiny.card(
		{ Name = item.key, Parent = row, Position = UDim2.fromOffset(x, 14), Size = UDim2.fromOffset(w, TALL - 14) },
		if paint then paint.colors else CASH
	)
	Shiny.art(f, "glow", Color3.new(1, 1, 1), 0.5, { Position = UDim2.new(0.5, -75, 0, 0), Size = UDim2.fromOffset(150, 130), ZIndex = 1 })
	Kit.icon(f, item.icon, 0, 0, 112, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), ZIndex = 4 })
	if paint and paint.sticker then
		Shiny.sticker(f, paint.sticker, w / 2 + 44, 94, 40, paint.stickerColors)
	end
	local title = Shiny.text(f, big, 6, 114, w - 12, 25, { TextXAlignment = CENTRE })
	Kit.fit(title, title, 25)
	Shiny.text(f, small, 8, 141, w - 16, 14, {
		Size = UDim2.new(1, -16, 0, 32),
		TextXAlignment = CENTRE,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = true,
	})
	if ribbon then
		Shiny.ribbon(
			f,
			ribbon,
			ribbonColors or Shiny.Blue,
			{ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -14), Size = UDim2.new(1, -24, 0, 28) }
		)
	end
	priceButton(f, item, nil, 10, TALL - 14 - 42, w - 20, 36)
end

local HALF = 456
local function wideCard(row: Instance, item: Item, x: number, p: any)
	local paint = PAINT[item.key] or { colors = Shiny.Blue }
	local owned, extra = p.passes[item.key] == true, EXTRAS[item.key]
	local f = Shiny.card({ Name = item.key, Parent = row, Position = UDim2.fromOffset(x, 4), Size = UDim2.fromOffset(HALF, 142) }, paint.colors)
	Kit.icon(f, item.icon, 12, 10, 122, { ZIndex = 4 })
	if paint.sticker then
		Shiny.sticker(f, paint.sticker, if #paint.sticker > 3 then 78 else 112, 112, 44, paint.stickerColors)
	end
	Shiny.text(f, item.name, 152, 8, HALF - 160, 25)
	Shiny.text(f, item.text, 152, 37, HALF - 166, 16, {
		Size = UDim2.fromOffset(HALF - 166, 46),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local open = extra and function()
		Personal.open(extra.page)
	end
	local left = 152
	if extra and not owned and not giving then
		Shiny.button(
			{ Name = "Try", Parent = f, Position = UDim2.fromOffset(left, 90), Size = UDim2.fromOffset(100, 42) },
			extra.words,
			Shiny.Blue,
			20,
			open :: any
		)
		left += 110
	end
	priceButton(f, item, if not owned then nil elseif extra then "Change" else "Owned", left, 90, HALF - left - 12, 42, if owned then open else nil)
end

local function carCard(row: Instance, item: Item, x: number, p: any)
	local f = Shiny.card({ Name = item.key, Parent = row, Position = UDim2.fromOffset(x, OVER), Size = UDim2.fromOffset(HALF, BANNER) }, PAINT[item.key].colors)
	Shiny.art(f, "glow", Color3.new(1, 1, 1), 0.4, { Position = UDim2.fromOffset(150, -10), Size = UDim2.fromOffset(320, 210) })
	Preview.create(f, item.vehicle :: string, {}, { Position = UDim2.fromOffset(126, -OVER), Size = UDim2.fromOffset(330, 196), ZIndex = 3 })
	Shiny.text(f, item.name, 16, 10, 300, 34, { Line = 4 })
	Shiny.ribbon(f, "ROBUX ONLY", Shiny.Gold, { Position = UDim2.fromOffset(16, 52), Size = UDim2.fromOffset(122, 26) })
	Shiny.text(
		f,
		`Legendary pay: +{math.floor((VehicleConfig.ById[item.vehicle :: string].payBonus - 1) * 100 + 0.5)}% on every delivery`,
		16,
		BANNER - 58,
		210,
		16,
		{ Size = UDim2.fromOffset(222, 44), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center }
	)
	priceButton(f, item, if p.passes[item.key] then "Yours" else nil, HALF - 186, BANNER - 62, 172, 48)
end

-- One full-width offer without a car
local function strip(list: Instance, order: number, name: string, icon: string, title: string, words: string, button: string, on: boolean, press: () -> ())
	local row = Kit.new("Frame", { Parent = list, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, 124) })
	local f = Shiny.card(
		{ Name = name, Parent = row, Position = UDim2.fromOffset(0, 10), Size = UDim2.fromOffset(WIDTH, 110) },
		{ rgb(168, 112, 255), rgb(66, 30, 172) }
	)
	Kit.icon(f, icon, 16, -8, 116, { ZIndex = 4 })
	Shiny.text(f, title, 150, 14, 480, 32, { Line = 4 })
	Shiny.text(f, words, 150, 52, 530, 16, { Size = UDim2.fromOffset(530, 44), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	Shiny.button(
		{ Name = "Go", Parent = f, Position = UDim2.fromOffset(WIDTH - 216, 28), Size = UDim2.fromOffset(200, 54) },
		button,
		if on then Shiny.Green else Shiny.Grey,
		25,
		press
	)
end

return function(container: Frame, phone: any)
	local list = Kit.scroller({ Name = "List", Parent = container, Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 1, -58) }, 12)
	list.ScrollBarThickness = 8
	local adReady = false
	local drawn = "" -- what the page was last drawn for: cash changes all the time and changes nothing here
	local marks: { { tab: number, row: GuiObject } } = {} -- where each tab begins
	local chips: { [number]: TextButton } = {}
	local present: TextButton
	local render: () -> ()
	local update: () -> ()

	local function top(row: GuiObject): number -- where on the list a row is
		return row.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y
	end
	local function light()
		local now = if marks[1] then marks[1].tab else 1
		local at = list.CanvasPosition.Y
		if at > 4 and at >= list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y - 4 then
			now = marks[#marks].tab
		else
			for _, mark in marks do
				if top(mark.row) <= at + 60 then
					now = mark.tab
				end
			end
		end
		for i, chip in chips do
			local on = i == now
			chip.BackgroundColor3 = if on then Color3.new(1, 1, 1) else rgb(18, 19, 28)
			chip.BackgroundTransparency = if on then 0 else 0.25
		end
	end

	for i, tab in TABS do
		local chip = Kit.new("TextButton", {
			Name = `{tab.name}Chip`,
			Parent = container,
			Position = UDim2.fromOffset(2 + (i - 1) * 134, 12),
			Size = UDim2.fromOffset(126, 38),
			BackgroundColor3 = rgb(18, 19, 28),
		}, { Kit.corner(9), Kit.stroke(Shiny.Black, 2) }) :: TextButton
		Kit.icon(chip, tab.icon, 38, -16, 50, { ZIndex = 3 })
		Shiny.text(chip, tab.name, 0, 16, 126, 21, { TextXAlignment = CENTRE, Line = 3 })
		Kit.press(chip, function()
			for _, mark in marks do
				if mark.tab == i then
					Kit.tween(list, 0.45, { CanvasPosition = Vector2.new(0, math.max(0, top(mark.row) - 4)) })
				end
			end
		end)
		chips[i] = chip
	end
	present = Shiny.button(
		{ Name = "GiftMode", Parent = container, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(140, 46) },
		"Gift",
		Shiny.Pink,
		25,
		function()
			giving = not giving
			update()
		end,
		"gift"
	)

	function render()
		local p, season = Store.get("Profile"), Store.get("Season")
		if not p then
			return
		end
		local scrollTo = list.CanvasPosition
		Looks.keep("Shop")
		Kit.clear(list)
		table.clear(marks)
		local count = 0
		local byKey = MonetizationConfig.ByKey
		local function shown(item: Item): boolean
			return Purchases.shown(item) and (not giving or Gifts.can(item))
		end
		local function row(name: string, order: number, height: number): Frame
			return Kit.new("Frame", { Name = name, Parent = list, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, height) })
		end
		local function mark(tab: number, object: Instance?)
			if object then
				table.insert(marks, { tab = tab, row = object :: GuiObject })
			end
		end

		if giving then
			local f = row("Giving", 0, 34)
			Shiny.text(
				f,
				"Pick a present, then who gets it. They have to be in this server.",
				0,
				4,
				WIDTH,
				22,
				{ TextXAlignment = CENTRE, TextColor3 = Shiny.Pink[1] }
			)
		end

		-- offers
		if Purchases.trackShown(p) and not giving then
			count += 1
			CashTrack(list, 1, WIDTH, p)
		end
		if shown(byKey.StarterPack) and (giving or not p.passes.StarterPack) then
			count += 1
			starter(list, byKey.StarterPack, 2)
		end
		if season and Purchases.passShown() and (not giving or Gifts.can(byKey.SeasonPass)) then
			count += 1
			seasonBanner(list, byKey.SeasonPass, 3, season, phone)
		end
		local club = MonetizationConfig.Club
		if Purchases.clubShown() and not giving then
			count += 1
			local member = p.passes[club.key] == true
			local open = club.subscription ~= ""
			local words = if member then "Member" elseif open then `{Purchases.clubPrice()} a month` else "Not open yet"
			strip(list, 4, club.key, club.icon, club.name, club.text, words, open and not member, function()
				if not member then
					Purchases.joinClub()
				end
			end)
		end
		if adReady and not giving then
			count += 1
			local reward = byKey.AdBoost
			strip(list, 5, "Ad", reward.icon, "Watch an ad", `{reward.text}. Up to {MonetizationConfig.Ads.perDay} a day`, "Watch", true, function()
				adReady = false
				local ok, message = Net.call("WatchAd")
				if ok then
					adReady = Purchases.adReady()
				elseif message then
					Toasts.notice(tostring(message), nil, "warn")
				end
				update()
			end)
		end
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") and child.LayoutOrder >= 1 and (not marks[1] or child.LayoutOrder < marks[1].row.LayoutOrder) then
				marks[1] = { tab = 1, row = child }
			end
		end

		local bundles, boosts, cash, passes, cars, wraps = {}, {}, {}, {}, {}, {}
		for i, group in { MonetizationConfig.Passes, MonetizationConfig.Products } do
			for _, item in group do
				if not shown(item) or item.key == "StreakSaver" or item.season or item.starter or item.ad then
					continue
				elseif item.gives then
					table.insert(bundles, item)
				elseif item.cash then
					table.insert(cash, item)
				elseif i == 2 then
					table.insert(boosts, item)
				elseif item.vehicle then
					table.insert(cars, item)
				elseif item.key == "CourierPlus" then
					table.insert(passes, 1, item)
				elseif not StyleConfig.lookOf(item.key) then
					table.insert(passes, item)
				elseif giving then
					table.insert(wraps, item) -- the garage sells these, but only to the player themself
				end
			end
		end
		count += #bundles + #boosts + #cash + #passes + #cars + #wraps

		if #bundles > 0 then
			mark(2, Shiny.heading(list, "Bundles", "Bundles", 10, WIDTH))
			for i, item in bundles do
				bundle(list, item, 10 + i, p)
			end
		end
		if #boosts > 0 then
			mark(3, Shiny.heading(list, "Boosts", "Boosts & Events", 20, WIDTH))
			local f = row("BoostRow", 21, TALL)
			local w = 177
			for i, item in boosts do
				local everyone = item.treatMinutes ~= nil or item.event ~= nil
				tallCard(
					f,
					item,
					(i - 1) * (w + 10),
					w,
					item.name,
					PAINT[item.key].words or item.text,
					if everyone then "WHOLE SERVER" else nil,
					if item.treatMinutes then Shiny.Rainbow else Shiny.Blue
				)
			end
		end
		if #cash > 0 then
			mark(4, Shiny.heading(list, "Cash", "Cash", 30, WIDTH))
			local first = cash[1].cash :: number / Purchases.robux(cash[1])
			local f
			for i, item in cash do
				if i % 3 == 1 then
					f = row(`CashRow{i // 3 + 1}`, 31 + i, TALL)
				end
				local more = math.floor(((item.cash :: number) / Purchases.robux(item) / first - 1) * 100 + 0.5)
				local best = i == #cash and more > 0
				tallCard(
					f,
					item,
					(i - 1) % 3 * 312,
					302,
					Format.money(item.cash :: number),
					item.name,
					if best then `BEST VALUE  +{more}%` elseif more > 0 then `+{more}% VALUE` else nil,
					if best then Shiny.Rainbow elseif more >= 90 then Shiny.Gold else Shiny.Blue
				)
			end
		end
		if #passes > 0 then
			mark(5, Shiny.heading(list, "Passes", "Yours for Good", 40, WIDTH))
			local n = 0
			local f
			for _, item in passes do
				if item.key == "CourierPlus" then
					vip(list, item, 41, p)
					continue
				end
				if n % 2 == 0 then
					f = row(`PassRow{n // 2 + 1}`, 42 + n, 150)
				end
				wideCard(f, item, n % 2 * (HALF + 14), p)
				n += 1
			end
		end
		if #cars > 0 then
			mark(6, Shiny.heading(list, "Cars", "Special Cars", 60, WIDTH))
			local f = row("CarRow", 61, BANNER + OVER)
			for i, item in cars do
				carCard(f, item, (i - 1) * (HALF + 14), p)
			end
		end
		if #wraps > 0 then
			Shiny.heading(list, "Wraps", "Wraps", 70, WIDTH)
			local f = row("WrapRow", 71, BANNER + OVER)
			for i, item in wraps do
				local card = Shiny.card(
					{ Name = item.key, Parent = f, Position = UDim2.fromOffset((i - 1) * (HALF + 14), OVER), Size = UDim2.fromOffset(HALF, BANNER) },
					{ rgb(150, 110, 255), rgb(40, 30, 130) }
				)
				Looks.picture(card, { lookOf(item.key) }, 110, -OVER, 340, 190)
				Shiny.text(card, item.name, 16, 10, 300, 28, { Line = 4 })
				Shiny.text(card, "For all their cars", 16, BANNER - 40, 220, 17)
				priceButton(card, item, nil, HALF - 186, BANNER - 62, 172, 48)
			end
		end
		if MonetizationConfig.PrivateServers and not giving then
			count += 1
			strip(list, 90, "Private", "lock", "Private server", "A town of your own for you and your friends", "Get one", true, Purchases.privateServer)
		end
		if count == 0 then
			local f = Shiny.card({ Parent = row("Empty", 1, 190), Size = UDim2.fromOffset(WIDTH, 180) }, Shiny.Blue)
			Kit.icon(f, "cart", (WIDTH - 90) / 2, 6, 90, { ZIndex = 4 })
			Shiny.text(f, "The shop opens soon", 0, 100, WIDTH, 34, { TextXAlignment = CENTRE })
			Shiny.text(f, "Nothing for sale yet. Go and earn it!", 0, 142, WIDTH, 19, { TextXAlignment = CENTRE })
		else
			Shiny.text(
				row("Fair", 99, 30),
				"Optional extras. Everything you need to progress can be earned by playing.",
				0,
				2,
				WIDTH,
				17,
				{ TextXAlignment = CENTRE, TextColor3 = rgb(196, 204, 226) }
			)
		end
		Looks.drop()

		for i, chip in chips do
			local there = false
			for _, one in marks do
				there = there or one.tab == i
			end
			chip.Visible = there
		end
		local can = giving
		for key in MonetizationConfig.GiftFor do
			can = can or Gifts.can(MonetizationConfig.ByKey[key])
		end
		present.Visible = can;
		(present:FindFirstChild("Label") :: TextLabel).Text = if giving then "Done" else "Gift"
		task.defer(function()
			list.CanvasPosition = scrollTo
			light()
		end)
	end

	-- everything the page depends on, in one line of text
	local function state(): string
		local p, season = Store.get("Profile"), Store.get("Season")
		if not p then
			return ""
		end
		local parts = { p.equipped, tostring(giving), tostring(adReady), tostring(p.track) }
		if season then
			table.insert(parts, `{season.id} {season.tier} {season.daysLeft} {season.pass}`)
		end
		for _, item in MonetizationConfig.Passes do
			table.insert(parts, `{p.passes[item.key] == true}{Purchases.robux(item)}`)
		end
		for _, item in MonetizationConfig.Products do
			table.insert(parts, tostring(Purchases.robux(item)))
		end
		for _, item in MonetizationConfig.Track do
			table.insert(parts, tostring(Purchases.robux(item)))
		end
		table.insert(parts, tostring(p.passes[MonetizationConfig.Club.key]))
		for _, slot in StyleConfig.Slots do
			table.insert(parts, tostring((p.styles[p.equipped] or {})[slot.key]))
		end
		return table.concat(parts, "/")
	end
	function update()
		local now = state()
		if now ~= "" and now ~= drawn then
			drawn = now
			render()
		end
	end
	Live(container, { "Profile", "Season" }, update)
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(light)
	container:GetPropertyChangedSignal("Visible"):Connect(function()
		if container.Visible then
			giving = false
			adReady = Purchases.adReady()
			update()
			local p, offer = Store.get("Profile"), Store.get("ShopTop") -- opened from the Starter Pack on the main screen
			if offer or (p and Purchases.trackFree(p)) then
				Store.set("ShopTop", nil)
				local function jump()
					local starterRow = offer and list:FindFirstChild("StarterPackRow")
					list.CanvasPosition = Vector2.new(0, if starterRow then math.max(0, top(starterRow) - 4) else 0)
				end
				jump()
				task.delay(0, jump) -- once more, after a redraw has put back where the page was
			end
		end
	end)
end
