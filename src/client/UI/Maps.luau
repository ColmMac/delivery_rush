--!strict
--[[
	Choose where to work: a card for each map with its picture, what it pays and what it takes to get in. Unlocking and
	travelling happen here. The strip underneath opens the map of the roads (UI/MapScreen).
]]
local EncodingService = game:GetService("EncodingService")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)
local MapConfig = require(Shared.MapConfig)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Here = require(script.Parent.Parent.World.Here)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local MapScreen = require(script.Parent.MapScreen)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Maps = {}

local WIDE, TALL, GAP = 1120, 640, 22
local CARD = (WIDE - 52 - GAP * (#MapConfig.List - 1)) / #MapConfig.List
local PHOTO = 210
local gui: ScreenGui
local stage: Frame
local cards: Frame
local cash: TextLabel
local scale: UIScale
local open = false

-- The pictures travel inside the place file like the icons: see tools/icons/photos.py. Unpacked the first time they are needed.
local photos: { [string]: Content } = {}
local waiting: { [string]: { ImageLabel } } = {}
local function unpack(value: StringValue): Content
	local size = value:GetAttribute("Size") :: Vector2
	local data = EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(value.Value)), Enum.CompressionAlgorithm.Zstd)
	local pixels = buffer.create(size.X * size.Y * 4)
	buffer.fill(pixels, 0, 255)
	local at, started = 0, os.clock()
	for channel = 0, 2 do
		for y = 0, size.Y - 1 do
			local v = 0
			for x = 0, size.X - 1 do -- six bits a channel, each as the difference from the pixel to its left
				v = (v + buffer.readu8(data, at)) % 64
				buffer.writeu8(pixels, (y * size.X + x) * 4 + channel, v * 4 + v // 16)
				at += 1
			end
			if os.clock() - started > 0.008 then
				task.wait()
				started = os.clock()
			end
		end
	end
	local image = AssetService:CreateEditableImage({ Size = size })
	assert(image, "no memory for the picture")
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	return Content.fromObject(image)
end
local function photo(image: ImageLabel, id: string)
	if photos[id] then
		image.ImageContent = photos[id]
	elseif waiting[id] then
		table.insert(waiting[id], image)
	else
		waiting[id] = { image }
		task.spawn(function()
			local folder = ReplicatedStorage.Assets:FindFirstChild("MapPhotos")
			local value = folder and folder:FindFirstChild(id)
			local ok, result = pcall(unpack, value :: any)
			if ok then
				photos[id] = result
				for _, other in waiting[id] do
					other.ImageContent = result
				end
			end
			waiting[id] = nil :: any -- without a picture the card keeps its plain sky
		end)
	end
end

-- Unlocks a map, or goes there when it is already unlocked
local function take(map: MapConfig.Map, owned: boolean)
	local ok, message = Net.call(if owned then "Travel" else "UnlockMap", map.id)
	if not ok then
		Audio.play("Late")
		Toasts.notice(tostring(message or "Try again in a moment"), nil, "warn")
	elseif owned then
		Maps.close()
		Toasts.notice(`Welcome to {map.name}`, if map.pay > 1 then `Every delivery here pays {map.pay}x` else nil, "good")
	else
		Audio.play("Fanfare")
		Kit.burst(cards)
		Toasts.notice(`{map.name} is yours to visit`, "Press Travel to go there now", "good")
	end
end

local function drawCard(map: MapConfig.Map, i: number, p: any)
	local here = Here.map == map
	local owned = map.price == 0 or p.maps[map.id] == true
	local levelled = p.level >= map.level
	local card = Kit.block({
		Name = map.id,
		Parent = cards,
		Position = UDim2.fromOffset((i - 1) * (CARD + GAP), 0),
		Size = UDim2.fromOffset(CARD, 432),
	}, { rim = if here then C.orange else nil, cut = 22 })
	local picture = Kit.new("ImageLabel", {
		Name = "Photo",
		Parent = card,
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.new(1, -32, 0, PHOTO),
		BackgroundColor3 = Color3.fromRGB(126, 172, 204),
		ScaleType = Enum.ScaleType.Crop,
		ImageColor3 = if owned then Color3.new(1, 1, 1) else Color3.fromRGB(104, 108, 120),
	}, { Kit.corner(12), Kit.stroke(C.black, 3) })
	photo(picture, map.id)
	if here then
		Kit.badge({ Parent = card, Text = "YOU ARE HERE", Position = UDim2.fromOffset(28, 28), Size = UDim2.fromOffset(186, 34), ZIndex = 4 }, C.orange, 20)
	elseif not owned then
		Kit.icon(card, "lock", 0, 0, 104, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 16 + PHOTO / 2), ZIndex = 4 })
	end
	Kit.label({
		Parent = card,
		Text = map.name:upper(),
		Font = Kit.Black,
		Position = UDim2.fromOffset(18, PHOTO + 24),
		Size = UDim2.new(1, -200, 0, 42),
		TextSize = 38,
		Outline = 2.5,
	})
	Kit.badge({
		Parent = card,
		Text = `x{map.pay} CASH`,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, PHOTO + 30),
		Size = UDim2.fromOffset(150, 34),
	}, C.amber, 22)
	Kit.label({
		Parent = card,
		Text = `{map.about:match("^[^,]+")}, {#map.districts} districts`,
		Position = UDim2.fromOffset(20, PHOTO + 66),
		Size = UDim2.new(1, -40, 0, 24),
		TextSize = 18,
		TextColor3 = C.muted,
	})
	local met = owned or levelled
	Kit.icon(card, if met then "check" else "cross", 18, PHOTO + 98, 34)
	Kit.label({
		Parent = card,
		Text = if owned then "UNLOCKED" elseif levelled then `LEVEL {map.level} REACHED` else `REACH LEVEL {map.level}  ({p.level}/{map.level})`,
		Position = UDim2.fromOffset(64, PHOTO + 98),
		Size = UDim2.new(1, -80, 0, 34),
		TextSize = 22,
	})
	local text, color = "", C.raised
	if here then
		text = "Working here"
	elseif owned then
		text, color = "Travel", C.accent
	elseif not levelled then
		text = `Level {map.level}  +  {Format.money(map.price)}`
	elseif p.cash < map.price then
		text = `Need {Format.money(map.price)}`
	else
		text, color = `Unlock  {Format.money(map.price)}`, C.accent
	end
	Kit.button({
		Name = "Go",
		Parent = card,
		Text = text,
		TextColor3 = if here then C.orange else nil,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 18, 1, -18),
		Size = UDim2.new(1, -36, 0, 58),
		TextSize = 30,
		BackgroundColor3 = if here then C.bg else color,
		Rim = if here then C.orange else nil,
	}, function()
		if not here then
			take(map, owned)
		end
	end)
end

local function render()
	local p = Store.get("Profile")
	if not open or not p then
		return
	end
	cash.Text = Format.money(p.cash)
	Kit.clear(cards)
	for i, map in MapConfig.List do
		drawCard(map, i, p)
	end
end

function Maps.isOpen(): boolean
	return open
end

function Maps.open()
	if open or Store.get("Cutscene") or Store.get("GarageOpen") or not Store.get("Profile") then
		return
	end
	require(script.Parent.Results).close()
	open = true
	gui.Enabled = true
	Kit.panel("Maps", true)
	render()
	Kit.pop(stage, 0.9, 1, 0.3)
end

function Maps.close()
	if open then
		open = false
		gui.Enabled = false
		Kit.panel("Maps", false)
	end
end

function Maps.toggle()
	if open then
		Maps.close()
	elseif MapScreen.isOpen() then
		MapScreen.close()
	elseif not Kit.panelOpen() or require(script.Parent.Results).isOpen() then
		Maps.open()
	end
end

function Maps.start()
	gui = Kit.screen("Maps", 21)
	gui.Enabled = false
	Kit.shade(gui)
	scale = Kit.scale()
	stage = Kit.new("Frame", {
		Name = "Stage",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDE, TALL),
	}, { scale })
	Kit.onLayout(function()
		local camera = Workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		Kit.setRest(scale, math.clamp(math.min((size.X - 40) / WIDE, (size.Y - 36) / TALL), 0.35, 1.35))
	end)
	-- the title, the cash and the X stand on top of the panel
	local title = Kit.block(
		{ Name = "Title", Parent = stage, Position = UDim2.fromOffset(18, 0), Size = UDim2.fromOffset(280, 72), BackgroundColor3 = C.bg },
		{ rim = C.orange }
	)
	Kit.label({
		Parent = title,
		Text = "MAPS",
		Font = Kit.Black,
		TextSize = 48,
		Outline = 3,
		Size = UDim2.fromScale(1, 0.94),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local purse = Kit.block(
		{ Name = "Cash", Parent = stage, Position = UDim2.fromOffset(WIDE - 392, 6), Size = UDim2.fromOffset(280, 58), BackgroundColor3 = C.bg },
		{ rim = C.orange }
	)
	Kit.icon(purse, "cash", 14, 6, 46)
	cash = Kit.label({
		Parent = purse,
		Text = "",
		Font = Kit.Black,
		TextSize = 32,
		Outline = 2,
		Position = UDim2.fromOffset(70, 0),
		Size = UDim2.new(1, -80, 1, 0),
	})
	Kit.close({ Parent = stage, Position = UDim2.fromOffset(WIDE - 90, 0), Size = UDim2.fromOffset(74, 66), ZIndex = 4 }, Maps.close)
	local panel = Kit.block(
		{ Name = "Panel", Parent = stage, Position = UDim2.fromOffset(0, 76), Size = UDim2.fromOffset(WIDE, TALL - 76), BackgroundColor3 = C.bg, Active = true },
		{ rim = C.orange }
	)
	cards = Kit.new(
		"Frame",
		{ Name = "Cards", Parent = panel, BackgroundTransparency = 1, Position = UDim2.fromOffset(26, 24), Size = UDim2.fromOffset(WIDE - 52, 432) }
	)

	local strip = Kit.block({ Name = "Roads", Parent = panel, Position = UDim2.fromOffset(26, 472), Size = UDim2.fromOffset(WIDE - 52, 74) })
	Kit.icon(strip, "flag", 20, 9, 56)
	Kit.label({
		Parent = strip,
		Text = "ROAD MAP",
		Font = Kit.Black,
		Outline = 2,
		TextSize = 32,
		Position = UDim2.fromOffset(94, 6),
		Size = UDim2.fromOffset(500, 38),
	})
	Kit.label({
		Parent = strip,
		Text = "SEE EVERY STREET AND PIN A PLACE TO DRIVE TO",
		TextColor3 = C.muted,
		TextSize = 17,
		Position = UDim2.fromOffset(94, 44),
		Size = UDim2.fromOffset(640, 20),
	})
	Kit.button({
		Name = "OpenRoads",
		Parent = strip,
		Text = "Open",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(230, 54),
		TextSize = 32,
		BackgroundColor3 = C.blue,
	}, function()
		Maps.close()
		MapScreen.open()
	end)
	Store.on("Profile", render)
	Here.on(render)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		elseif input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect then
			Audio.play("Click")
			Maps.toggle()
		elseif open and (input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.ButtonB) then
			Maps.close()
		end
	end)
end

return Maps
