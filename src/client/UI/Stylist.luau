--!strict
-- The Style tab of the garage: try any look on the preview for free, then pay once for the lot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)
local PaintConfig = require(Shared.PaintConfig)
local StyleConfig = require(Shared.StyleConfig)
local UnlockConfig = require(Shared.UnlockConfig)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Kit = require(script.Parent.Kit)
local Preview = require(script.Parent.Preview)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Stylist = {}
local WIDTH = 294
Stylist.Width = WIDTH
local openSlot = "paint"
local drafts: { [string]: StyleConfig.Style } = {} -- looks being tried on, per car
local dragging: ((number) -> ())? = nil
local onDrop: (() -> ())? = nil

-- True while a slider is held; redrawing the page then would pull it out of the player's hand
function Stylist.busy(): boolean
	return dragging ~= nil
end

function Stylist.draft(id: string, saved: StyleConfig.Style?): StyleConfig.Style
	return drafts[id] or saved or {}
end

function Stylist.forget(id: string)
	drafts[id] = nil
end

local function slider(parent: Instance, y: number, value: number, gradient: ColorSequence, change: (number) -> ())
	local track = Kit.new("TextButton", {
		Parent = parent,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromOffset(14, y),
		Size = UDim2.fromOffset(WIDTH - 28, 20),
	}, { Kit.corner(10), Kit.stroke(C.ink, 2.5), Kit.new("UIGradient", { Color = gradient }) }) :: TextButton
	local knob = Kit.new("Frame", {
		Parent = track,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(value, 0.5),
		Size = UDim2.fromOffset(12, 28),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
	}, { Kit.corner(6), Kit.stroke(C.ink, 2) })
	local function follow(x: number)
		local t = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		knob.Position = UDim2.fromScale(t, 0.5)
		change(t)
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = follow
			follow(input.Position.X)
		end
	end)
end

UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		dragging(input.Position.X)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		dragging = nil
		if onDrop then
			onDrop()
		end
	end
end)

local function hues(): ColorSequence
	local keys = {}
	for i = 0, 6 do
		keys[i + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 0.85, 1))
	end
	return ColorSequence.new(keys)
end

-- Draws the options into a scrolling list and the buy button into `buttons`. `redraw` repaints the whole page.
function Stylist.render(list: ScrollingFrame, buttons: Frame, preview: ViewportFrame, profile: any, id: string, redraw: () -> ())
	local saved: StyleConfig.Style = profile.styles[id] or {}
	local draft = table.clone(Stylist.draft(id, saved))
	local cost, changed = StyleConfig.price(saved, draft)
	onDrop = redraw

	local function try(key: string, value: (string | number)?, live: boolean?)
		draft[key] = value :: any
		drafts[id] = draft
		Preview.restyle(preview, id, draft)
		if not live then
			Audio.play("Click")
			redraw()
		end
	end

	local ready = #changed > 0
	Kit.button({
		Parent = buttons,
		Size = UDim2.new(1, if ready then -86 else 0, 1, 0),
		TextSize = 20,
		BackgroundColor3 = if ready and profile.cash >= cost then C.accent else C.raised,
		Text = if not ready then "Try any look for free" elseif cost == 0 then "Fit it for free" else `Fit it for {Format.money(cost)}`,
	}, function()
		if not ready then
			return
		end
		local changes = {}
		for _, key in changed do
			changes[key] = draft[key] or ""
		end
		local ok, message = Net.call("Restyle", id, changes)
		if ok then
			Stylist.forget(id)
			Audio.play("Purchase")
			redraw()
		else
			Toasts.notice(tostring(message), nil, "warn")
		end
	end)
	if ready then
		Kit.button({
			Parent = buttons,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 78, 1, 0),
			Text = "Undo",
			TextSize = 18,
			BackgroundColor3 = C.red,
		}, function()
			Stylist.forget(id)
			redraw()
		end)
	end

	if not StyleConfig.has(id, openSlot) then
		openSlot = "paint"
	end
	local slots = {}
	for _, slot in StyleConfig.Slots do
		if StyleConfig.has(id, slot.key) then
			table.insert(slots, slot)
		end
	end
	local columns, gap = 3, 6
	local cell = (WIDTH - gap * (columns - 1)) / columns
	local tabs =
		Kit.new("Frame", { Parent = list, LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, math.ceil(#slots / columns) * 44 - gap) })
	for i, slot in slots do
		local active = slot.key == openSlot
		Kit.button({
			Parent = tabs,
			Text = slot.name,
			TextSize = 15,
			BackgroundColor3 = if active then C.amber else C.raised,
			Position = UDim2.fromOffset((i - 1) % columns * (cell + gap), (i - 1) // columns * 44),
			Size = UDim2.fromOffset(cell, 38),
		}, function()
			openSlot = slot.key
			redraw()
		end)
	end

	local slot = StyleConfig.ByKey[openSlot]
	local value = draft[slot.key]
	local glow = slot.key == "glow"
	local card = Kit.block({ Parent = list, LayoutOrder = 2, Size = UDim2.fromOffset(WIDTH, 100) })
	Kit.label({
		Parent = card,
		Text = `{slot.name}  ·  {Format.money(slot.cost)}`,
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.fromOffset(190, 20),
		TextSize = 16,
	})
	Kit.button({
		Parent = card,
		Text = if glow then "None" else "Factory",
		TextSize = 14,
		Position = UDim2.fromOffset(WIDTH - 88, 7),
		Size = UDim2.fromOffset(78, 30),
		BackgroundColor3 = if value then C.raised else C.accent,
	}, function()
		try(slot.key, nil)
	end)

	if slot.kind == "choice" then
		local choices = slot.choices :: { any }
		local w = (WIDTH - 24 - 12) / 3
		for i, option in choices do
			local active = value == i
			local lock = UnlockConfig.needed(slot.key, i)
			local locked = lock ~= nil and not profile.unlocks[lock.id]
			local button = Kit.button({
				Parent = card,
				Icon = if locked then "lock" else nil,
				Text = option.name,
				TextSize = 15,
				BackgroundColor3 = option.color or C.raised,
				TextColor3 = C.text,
				Position = UDim2.fromOffset(12 + (i - 1) % 3 * (w + 6), 42 + (i - 1) // 3 * 42),
				Size = UDim2.fromOffset(w, 36),
			}, function()
				if locked then
					Toasts.notice(`{option.name} is earned, not bought`, "Win it on the season track in Progress", "warn")
					return
				end
				try(slot.key, i)
			end)
			local ring = button:FindFirstChildOfClass("UIStroke")
			if active and ring then
				ring.Color, ring.Thickness = C.text, 3.5
			end
		end
		card.Size = UDim2.fromOffset(WIDTH, 50 + math.ceil(#choices / 3) * 42)
		return
	end

	local swatches: { Color3 } = {}
	if glow then
		swatches = StyleConfig.GlowColors
	else
		for _, paint in PaintConfig do
			table.insert(swatches, paint.color)
		end
	end
	for i, tone in swatches do
		local hex = tone:ToHex()
		local active = value == hex
		local swatch = Kit.new("TextButton", {
			Parent = card,
			Text = "",
			BackgroundColor3 = tone,
			Position = UDim2.fromOffset(13 + (i - 1) % 6 * 46, 42 + (i - 1) // 6 * 42),
			Size = UDim2.fromOffset(38, 35),
		}, { Kit.corner(10), Kit.shade(), Kit.stroke(if active then C.text else C.ink, if active then 3.5 else 2) }) :: TextButton
		swatch.Activated:Connect(function()
			try(slot.key, hex)
		end)
	end
	local y = 50 + math.ceil(#swatches / 6) * 42
	Kit.label({
		Parent = card,
		Text = "Mix your own",
		Position = UDim2.fromOffset(14, y),
		Size = UDim2.fromOffset(200, 18),
		TextSize = 15,
		TextColor3 = C.muted,
	})
	local current = if type(value) == "string" then Color3.fromHex(value) else (if glow then swatches[1] else Color3.fromRGB(214, 52, 48))
	local h, s, v = current:ToHSV()
	local function mixed()
		try(slot.key, Color3.fromHSV(h, s, v):ToHex(), true)
	end
	slider(card, y + 26, h, hues(), function(t)
		h = math.min(t, 0.999)
		s, v = math.max(s, 0.3), math.max(v, 0.3) -- otherwise a grey car would ignore the rainbow
		mixed()
	end)
	slider(card, y + 58, s, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHSV(h, 1, 1)), function(t)
		s = t
		mixed()
	end)
	slider(card, y + 90, v, ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(h, s, 1)), function(t)
		v = t
		mixed()
	end)
	card.Size = UDim2.fromOffset(WIDTH, y + 124)
end

return Stylist
