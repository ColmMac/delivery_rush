--!strict
-- Presents: picking who gets one and what the card says, and opening the ones that arrive. What is in a present has been
-- handed over by the server already, so the opening can wait until the player is not busy driving.
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local MonetizationConfig = require(Shared.MonetizationConfig)
local StyleConfig = require(Shared.StyleConfig)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

export type News = { key: string, from: string, note: number, cash: number? }

local Gifts = {}
local WIDE, TALL, HEAD = 760, 510, 64
local gui: ScreenGui
local stage: Frame
local queue: { News } = {}
local opening = false
local picking: MonetizationConfig.Item? = nil
local chosen: Player? = nil
local note = 1
local asking = false

local function show(on: boolean)
	gui.Enabled = on
	Kit.panel("Gifts", on)
	if not on then
		Kit.clear(stage)
	end
end

local function centred(parent: Instance, words: string, y: number, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = {
		Parent = parent,
		Text = words,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, y),
		Size = UDim2.new(1, -60, 0, size + 8),
		TextSize = size,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 4,
	}
	for k, v in props or {} do
		p[k] = v
	end
	return Kit.label(p)
end

-- Sending ----------------------------------------------------------------------------------------------
-- True if this can be given away. In Studio always, so the window can be looked at.
function Gifts.can(item: MonetizationConfig.Item): boolean
	local gift = MonetizationConfig.GiftFor[item.key]
	return gift ~= nil and Purchases.shown(gift)
end

function Gifts.close()
	picking, chosen = nil, nil
	if not opening then
		show(false)
	end
end

local function send(gift: MonetizationConfig.Item)
	local to = chosen
	if gift.id <= 0 then
		Toasts.notice("Not on sale yet", nil, "warn")
	elseif not to or asking then
		return
	else
		asking = true
		local ok, message = Net.call("PrepareGift", gift.giftOf, to.UserId, note)
		asking = false
		if ok then
			Purchases.buy(gift)
			Gifts.close()
		elseif message then
			Toasts.notice(tostring(message), nil, "warn")
		end
	end
end

local function drawPicker()
	local item = picking
	if not item then
		return
	end
	local gift = MonetizationConfig.GiftFor[item.key]
	Kit.clear(stage)
	local panel = Kit.block({ Name = "Panel", Parent = stage, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, Active = true }, { rim = C.orange })
	Kit.header(panel, "gift", "Send a gift", HEAD, Gifts.close)

	local others = {}
	for _, player in Players:GetPlayers() do
		if player ~= Players.LocalPlayer then
			table.insert(others, player)
		end
	end
	if chosen and not table.find(others, chosen) then
		chosen = nil
	end
	local left = Kit.block({ Name = "What", Parent = panel, Position = UDim2.fromOffset(24, HEAD + 22), Size = UDim2.fromOffset(270, 314) })
	Kit.icon(left, item.icon, 85, 18, 100)
	centred(left, item.name, 128, 23, { Size = UDim2.new(1, -24, 0, 30) })
	centred(left, item.text, 164, 15, {
		Size = UDim2.new(1, -36, 0, 92),
		TextColor3 = C.muted,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	centred(left, Purchases.price(gift), 270, 25, { Font = Kit.Black, TextColor3 = C.amber })

	Kit.label({
		Parent = panel,
		Text = "WHO IS IT FOR?",
		Font = Kit.Black,
		TextColor3 = C.orange,
		TextSize = 18,
		Position = UDim2.fromOffset(316, HEAD + 20),
		Size = UDim2.fromOffset(400, 24),
	})
	local people = Kit.scroller({ Name = "People", Parent = panel, Position = UDim2.fromOffset(316, HEAD + 50), Size = UDim2.fromOffset(420, 134) }, 8)
	if #others == 0 then
		Kit.label({
			Parent = people,
			Text = "Nobody else is in this server right now. Invite a friend, then come back here.",
			TextWrapped = true,
			TextColor3 = C.muted,
			TextSize = 17,
			Size = UDim2.fromOffset(400, 60),
		})
	end
	for i, player in others do
		local on = player == chosen
		local row = Kit.button({
			Name = `To{player.UserId}`,
			Parent = people,
			LayoutOrder = i,
			Text = player.DisplayName,
			Size = UDim2.fromOffset(400, 58),
			TextSize = 20,
			BackgroundColor3 = if on then C.accent else C.raised,
		}, function()
			chosen = player
			drawPicker()
		end)
		Kit.new("ImageLabel", {
			Parent = row,
			Position = UDim2.fromOffset(10, 6),
			Size = UDim2.fromOffset(46, 46),
			BackgroundColor3 = C.line,
			Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`,
			ZIndex = 3,
		}, { Kit.corner(23) })
	end

	Kit.label({
		Parent = panel,
		Text = "WHAT DOES THE CARD SAY?",
		Font = Kit.Black,
		TextColor3 = C.orange,
		TextSize = 18,
		Position = UDim2.fromOffset(316, HEAD + 194),
		Size = UDim2.fromOffset(400, 24),
	})
	for i, words in MonetizationConfig.GiftNotes do
		Kit.button({
			Name = `Note{i}`,
			Parent = panel,
			Text = words,
			Position = UDim2.fromOffset(316 + (i - 1) % 2 * 206, HEAD + 224 + (i - 1) // 2 * 40),
			Size = UDim2.fromOffset(198, 34),
			TextSize = 13,
			BackgroundColor3 = if i == note then C.accent else C.raised,
		}, function()
			note = i
			drawPicker()
		end)
	end
	Kit.button({
		Name = "Send",
		Parent = panel,
		Text = if chosen then `Send to {chosen.DisplayName}` else "Pick somebody",
		Position = UDim2.fromOffset(24, TALL - 84),
		Size = UDim2.fromOffset(270, 58),
		TextSize = 21,
		BackgroundColor3 = if chosen and gift.id > 0 then C.accent else C.raised,
	}, function()
		send(gift)
	end)
end

function Gifts.pick(item: MonetizationConfig.Item)
	if opening then
		return
	end
	picking, chosen, note = item, nil, 1
	show(true)
	drawPicker()
	Kit.pop(stage, 0.92, 1, 0.3)
end

-- Opening ----------------------------------------------------------------------------------------------
-- In the menu, or stopped with nothing to deliver. Never over a drive, a cutscene or another window.
local function calm(): boolean
	if picking or opening or Store.get("Cutscene") or Store.get("GarageOpen") or Store.get("Repairing") then
		return false
	elseif Store.get("PhoneOpen") then
		return true
	end
	return not Kit.panelOpen() and not Store.get("Delivery") and (not DriveController.ride or math.abs(DriveController.telemetry.forwardSpeed) < 3)
end

local function finish()
	opening = false
	show(false)
end

local function unwrap(news: News, box: ImageLabel, ask: TextButton)
	local item = MonetizationConfig.ByKey[news.key]
	ask:Destroy()
	for i = 1, 8 do
		Kit.tween(box, 0.06, { Rotation = (if i % 2 == 0 then 1 else -1) * (6 + i * 1.5) })
		task.wait(0.06)
	end
	if not box.Parent then
		return
	end
	Audio.play("Fanfare")
	Kit.burst(stage)
	Kit.tween(box, 0.25, { ImageTransparency = 1, Size = UDim2.fromOffset(330, 330), Rotation = 0 })
	local prize = Kit.icon(stage, item.icon, 0, 0, 170, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(WIDE / 2, 200), ZIndex = 5 })
	Kit.pop(prize, 0, 1, 0.5)
	centred(stage, item.name, 298, 38, { Font = Kit.Black, Outline = 3 })
	centred(stage, if news.cash then `You have it already, so here is {Format.money(news.cash)}` else item.text, 346, 19, { TextColor3 = C.muted })
	Kit.button({
		Name = "Thanks",
		Parent = stage,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(WIDE / 2, 416),
		Size = UDim2.fromOffset(280, 64),
		Text = if StyleConfig.lookOf(item.key) then "Fit it in the garage" else "Thanks!",
		TextSize = 24,
		ZIndex = 5,
	}, function()
		finish()
		if StyleConfig.lookOf(item.key) and not news.cash then
			local Phone = require(script.Parent.Phone) :: any
			Phone.open("Garage")
		end
	end)
end

local function present(news: News)
	if not MonetizationConfig.ByKey[news.key] then
		return
	end
	opening = true
	show(true)
	Kit.clear(stage)
	Audio.play("Pickup")
	centred(stage, `A present from {news.from}!`, 0, 40, { Font = Kit.Black, Outline = 3, TextColor3 = C.amber })
	centred(stage, `"{MonetizationConfig.GiftNotes[news.note] or MonetizationConfig.GiftNotes[1]}"`, 56, 22, { Outline = 2 })
	local box = Kit.icon(stage, "gift", 0, 0, 230, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(WIDE / 2, 228), ZIndex = 4 })
	Kit.pop(box, 0.2, 1, 0.5)
	local pressed = false
	local ask: TextButton
	ask = Kit.button({
		Name = "Open",
		Parent = stage,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(WIDE / 2, 392),
		Size = UDim2.fromOffset(280, 72),
		Text = "Open it",
		TextSize = 32,
		ZIndex = 5,
	}, function()
		if not pressed then
			pressed = true
			unwrap(news, box, ask)
		end
	end)
end

function Gifts.start()
	gui = Kit.screen("Gifts", 26)
	gui.Enabled = false
	Kit.shade(gui, 0.08)
	stage = Kit.new("Frame", {
		Name = "Stage",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDE, TALL),
	}, { Kit.windowScale() })
	Players.PlayerRemoving:Connect(function()
		task.defer(drawPicker)
	end)
	Players.PlayerAdded:Connect(function()
		drawPicker()
	end)
	Store.on("Gifts", function(list)
		for _, news in list do
			table.insert(queue, news)
			if not calm() then -- otherwise it is on the screen straight away
				Toasts.notice(`A present from {news.from}!`, "It opens when you stop, or in the menu", "good", "gift")
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if #queue > 0 and calm() then
				present(table.remove(queue, 1) :: News)
			end
		end
	end)
end

return Gifts
