--!strict
--[[
	The full map: districts, your route and what is going on. The tabs show the other maps, which are bought and
	travelled to from here. Drag to move, scroll, pinch or
	use the buttons to zoom, and tap anywhere to have the arrows lead there.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)
local MapConfig = require(Shared.MapConfig)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Here = require(script.Parent.Parent.World.Here)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local MapDraw = require(script.Parent.MapDraw)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local MapScreen = {}

local ICONS: { [string]: string } = {
	["Town Centre"] = "@cart",
	Speedway = "@flag",
	Docks = "@truck",
	["Motor Works"] = "@wrench",
	Southside = "@heart",
	["North Ridge"] = "@star",
	["Central Green"] = "@heart",
	["Beacon Square"] = "@star",
	["Crown Tower"] = "@crown",
	["Grand Terminal"] = "@clock",
	["Pier Side"] = "@truck",
	Exchange = "@cash",
	Uptown = "@cart",
}
local PIN = C.purple
local gui: ScreenGui
local window: Frame
local viewing = MapConfig.Home
local world: Frame -- of the map being viewed; the others wait in `worlds` without a parent
local worlds: { [string]: Frame } = {}
local open = false
local restore: (() -> ())? = nil
local zoom, centre = 1, Vector2.new(0.5, 0.5) -- of the whole map showing, and the middle of the view as a fraction
local fit = 600 -- pixels the map's longer side takes at zoom 1

local signs: { UIScale } = {} -- names and pictures shrink with a small map
local signScale = 1
local meScale = Kit.new("UIScale", {}) -- the player's arrow, which moves from map to map
local function layout()
	if not world then
		return
	end
	signScale = math.clamp(fit * zoom / 820, 0.42, 1.15)
	local studs = MapDraw.size(viewing)
	local size = studs / math.max(studs.X, studs.Y) * fit * zoom
	local view = window.AbsoluteSize
	local function limit(at: number, map: number, room: number): number
		local reach = math.min(0.5, room / 2 / math.max(map, 1))
		return math.clamp(at, reach, 1 - reach)
	end
	centre = Vector2.new(limit(centre.X, size.X, view.X), limit(centre.Y, size.Y, view.Y))
	world.Size = UDim2.fromOffset(size.X, size.Y)
	world.Position = UDim2.new(0.5, -centre.X * size.X, 0.5, -centre.Y * size.Y)
	for _, scale in signs do
		scale.Scale = signScale
	end
	meScale.Scale = signScale
end

local function zoomTo(value: number)
	zoom = math.clamp(value, 1, 5)
	layout()
end

local movers: { Frame } = {}
local function marker(size: number, icon: string?, color: Color3?): Frame
	local spot = Kit.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color or C.night,
		BackgroundTransparency = if color then 0 else 1,
		Visible = false,
		ZIndex = 7,
	}, { Kit.corner(size) })
	table.insert(movers, spot)
	if color then
		Kit.stroke(Color3.new(1, 1, 1), 2.5).Parent = spot
	end
	if icon then
		Kit.icon(spot, icon, 0, 0, size, { ZIndex = 8, ImageColor3 = C.amber })
	end
	return spot
end

local lines: { Frame } = {}
local target: Frame
local crates: { Frame } = {}
local me: Frame

local function refresh()
	if not open then
		return
	end
	local here = viewing == Here.map
	local character = Players.LocalPlayer.Character
	local root = character and character.PrimaryPart
	me.Visible = here
	if root then
		local look = root.CFrame.LookVector
		me.Position = MapDraw.place(viewing, root.Position.X, root.Position.Z)
		me.Rotation = math.deg(math.atan2(look.X, -look.Z))
	end
	local t, route = Navigator.target, Navigator.path
	target.Visible = here and t ~= nil
	if t then
		target.Position, target.BackgroundColor3 = MapDraw.place(viewing, t.x, t.z), t.color
	end
	for i = 1, math.max(#route - 1, #lines) do
		if here and t and i < #route then
			lines[i] = MapDraw.segment(viewing, world, route[i].x, route[i].z, route[i + 1].x, route[i + 1].z, 40, t.color, 6, lines[i])
		elseif lines[i] then
			lines[i].Visible = false
		end
	end
	local event = Store.get("TownEvent")
	for i, spot in crates do
		local crate = event and event.crates and event.crates[i]
		spot.Visible = here and crate ~= nil and crate ~= false
		if crate then
			spot.Position = MapDraw.place(viewing, crate.x, crate.z)
		end
	end
end

local signsOf: { [string]: { UIScale } } = {}
local function sign(map: MapConfig.Map, object: Instance)
	table.insert(signsOf[map.id], Kit.new("UIScale", { Parent = object, Scale = signScale }))
end

local function drawMap(map: MapConfig.Map): Frame
	local frame = Kit.new("Frame", { Name = "World" })
	signsOf[map.id] = {}
	MapDraw.draw(map, frame, 1.25, true)
	for _, district in map.districts do
		local at = MapDraw.place(map, district.x, district.z)
		sign(map, Kit.icon(frame, ICONS[district.name] or "@pin", 0, 0, 30, { AnchorPoint = Vector2.new(0.5, 1), Position = at, ZIndex = 7 }))
		sign(
			map,
			Kit.label({
				Parent = frame,
				Text = district.name,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = at,
				Size = UDim2.fromOffset(170, 24),
				TextSize = 19,
				Outline = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 8,
			})
		)
	end
	return frame
end

-- The card under a map you are not on: what it offers, and how to get there
local offer: Frame
local offerTitle: TextLabel
local offerText: TextLabel
local offerButton: TextButton
local tip: TextLabel
local tabs: { [string]: TextButton } = {}
local function showOffer()
	local profile = Store.get("Profile")
	local away = viewing ~= Here.map
	offer.Visible, tip.Visible = away, not away
	for id, tab in tabs do
		tab.BackgroundColor3 = if id == viewing.id then C.amber else C.slate
	end
	if not away or not profile then
		return
	end
	offerTitle.Text = viewing.name
	if viewing.price == 0 or profile.maps[viewing.id] then
		offerText.Text = `{viewing.about}. Your car comes with you.`
		offerButton.Text, offerButton.BackgroundColor3 = "Travel", C.accent
	elseif profile.level < viewing.level then
		offerText.Text = `{viewing.about}. Opens at level {viewing.level} for {Format.money(viewing.price)}.`
		offerButton.Text, offerButton.BackgroundColor3 = `Level {viewing.level}`, C.slate
	else
		offerText.Text = `{viewing.about}. Pay once, travel whenever you like.`
		offerButton.Text = `Unlock  {Format.money(viewing.price)}`
		offerButton.BackgroundColor3 = if profile.cash >= viewing.price then C.accent else C.slate
	end
end

local function view(map: MapConfig.Map)
	if world then
		world.Parent = nil
	end
	worlds[map.id] = worlds[map.id] or drawMap(map)
	viewing, world, signs = map, worlds[map.id], signsOf[map.id]
	world.Parent = window
	for _, spot in movers do
		spot.Parent = world
	end
	centre = Vector2.new(0.5, 0.5)
	zoomTo(1)
	refresh()
	showOffer()
end

-- Unlocks the map being viewed, or goes there when it is already unlocked
local function take()
	local profile, map = Store.get("Profile"), viewing
	if not profile then
		return
	end
	local owned = map.price == 0 or profile.maps[map.id]
	if owned then
		offerButton.Text = "Travelling…"
	end
	local ok, message = Net.call(if owned then "Travel" else "UnlockMap", map.id)
	if not ok then
		Toasts.notice(tostring(message or "Try again in a moment"), nil, "warn")
	elseif owned then
		MapScreen.close()
		Toasts.notice(`Welcome to {map.name}`, if map.pay > 1 then `Every delivery here pays {map.pay}x` else nil, "good")
	else
		Audio.play("Purchase")
		Toasts.notice(`{map.name} is yours to visit`, "Press Travel to go there now", "good")
	end
	showOffer()
end

function MapScreen.isOpen(): boolean
	return open
end

function MapScreen.open()
	if open or Store.get("Cutscene") or Store.get("GarageOpen") then
		return
	end
	open = true
	restore = Kit.hideScreens(gui, { "Toasts", "Controls" })
	gui.Enabled = true
	Kit.panel("Map", true)
	view(Here.map)
	Kit.pop(window, 0.95, 1, 0.3)
end

function MapScreen.close()
	if not open then
		return
	end
	open = false
	gui.Enabled = false
	Kit.panel("Map", false)
	if restore then
		restore()
		restore = nil
	end
end

function MapScreen.toggle()
	Audio.play("Click")
	if open then
		MapScreen.close()
	else
		MapScreen.open()
	end
end

-- Tap: lead the arrows there, or call them off when tapping the same place again
local function pin(at: Vector2)
	if viewing ~= Here.map then
		return
	end
	local spot = (at - world.AbsolutePosition) / world.AbsoluteSize
	local size = MapDraw.size(viewing)
	local x, z = viewing.bounds.x0 + spot.X * size.X, viewing.bounds.z0 + spot.Y * size.Y
	if spot.X < 0 or spot.X > 1 or spot.Y < 0 or spot.Y > 1 then
		return
	end
	Audio.play("Click")
	local t = Navigator.target
	if Navigator.guiding() and t and (Vector2.new(t.x, t.z) - Vector2.new(x, z)).Magnitude < 90 then
		Navigator.setOverride(nil)
	else
		Navigator.setOverride({ x = x, z = z, name = "Your pin", color = PIN, radius = 60 })
	end
end

local function legend(parent: Frame)
	local rows: { { string | Color3 } } = {
		{ "You", C.blue },
		{ "Next stop", C.bright },
		{ "Your pin", PIN },
		{ "Road", MapDraw.Road },
		{ "Motorway", MapDraw.Motorway },
		{ "Race track", MapDraw.Track },
	}
	for i, entry in rows do
		local y = 14 + (i - 1) * 30
		Kit.new("Frame", {
			Parent = parent,
			Position = UDim2.fromOffset(14, y + 3),
			Size = UDim2.fromOffset(if i > 3 then 26 else 18, if i > 3 then 9 else 18),
			BackgroundColor3 = entry[2],
		}, { Kit.corner(9) })
		Kit.label({ Parent = parent, Text = entry[1], Position = UDim2.fromOffset(50, y), Size = UDim2.new(1, -56, 0, 24), TextSize = 17 })
	end
	local crate = 14 + #rows * 30
	Kit.icon(parent, "@gift", 13, crate + 1, 22, { ImageColor3 = C.amber })
	Kit.label({ Parent = parent, Text = "Supply crate", Position = UDim2.fromOffset(50, crate), Size = UDim2.new(1, -56, 0, 24), TextSize = 17 })
end

function MapScreen.start()
	gui = Kit.screen("Map", 21)
	gui.Enabled = false
	Kit.new("TextButton", {
		Name = "Shade",
		Parent = gui,
		Position = UDim2.fromOffset(-Kit.Bleed, 0),
		Size = UDim2.new(1, Kit.Bleed * 2, 1, 0),
		BackgroundColor3 = Color3.fromRGB(12, 14, 22),
		BackgroundTransparency = 0.25,
		ZIndex = 0,
	})
	window = Kit.new("CanvasGroup", {
		Name = "Window",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -60, 1, -60),
		BackgroundColor3 = MapDraw.Water,
	}, { Kit.corner(16) })
	Kit.new("Frame", {
		Name = "Rim",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -60, 1, -60),
		BackgroundTransparency = 1,
	}, {
		Kit.corner(16),
		Kit.edge(0.5),
	})
	target = marker(20, nil, C.bright)
	for i = 1, 5 do
		crates[i] = marker(26, "@gift")
	end
	me = MapDraw.arrow(window, 30)
	table.insert(movers, me)
	meScale.Parent = me

	local key = Kit.new("Frame", {
		Name = "Legend",
		Parent = gui,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 48, 1, -48),
		Size = UDim2.fromOffset(176, 232),
		BackgroundColor3 = C.night,
		BackgroundTransparency = Kit.Glass,
		ZIndex = 3,
	}, { Kit.corner(12), Kit.edge(), Kit.scale() })
	legend(key)
	local title = Kit.label({
		Parent = gui,
		Name = "Title",
		Text = "Map",
		Font = Kit.Black,
		Outline = true,
		Position = UDim2.fromOffset(66, 44),
		Size = UDim2.fromOffset(300, 44),
		TextSize = 34,
		ZIndex = 3,
	})
	Kit.marker(title, -14, 8, 28)
	Kit.scale().Parent = title
	tip = Kit.label({
		Parent = gui,
		Name = "Tip",
		Text = "Tap anywhere and the arrows will take you there",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -42),
		Size = UDim2.fromOffset(520, 26),
		TextSize = 17,
		TextColor3 = C.muted,
		Outline = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	Kit.scale().Parent = tip

	local bar = Kit.new("Frame", {
		Name = "Maps",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(#MapConfig.List * 190 - 10, 46),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, { Kit.scale() })
	for i, map in MapConfig.List do
		tabs[map.id] = Kit.button({
			Name = map.id,
			Parent = bar,
			Text = if map.pay > 1 then `{map.name}  {map.pay}x` else map.name,
			Position = UDim2.fromOffset((i - 1) * 190, 0),
			Size = UDim2.fromOffset(180, 46),
			TextSize = 19,
			BackgroundColor3 = C.slate,
			ZIndex = 5,
		}, function()
			view(map)
		end)
	end
	offer = Kit.new("Frame", {
		Name = "Offer",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -48),
		Size = UDim2.fromOffset(560, 84),
		BackgroundColor3 = C.night,
		BackgroundTransparency = Kit.Glass,
		Visible = false,
		ZIndex = 5,
	}, { Kit.corner(12), Kit.edge(), Kit.scale() })
	Kit.marker(offer, 18, 18, 22)
	offerTitle = Kit.label({
		Parent = offer,
		Font = Kit.Black,
		Position = UDim2.fromOffset(32, 14),
		Size = UDim2.fromOffset(320, 28),
		TextSize = 24,
		ZIndex = 6,
	})
	offerText = Kit.label({
		Parent = offer,
		Position = UDim2.fromOffset(18, 46),
		Size = UDim2.fromOffset(350, 24),
		TextSize = 15,
		TextColor3 = C.muted,
		ZIndex = 6,
	})
	offerButton = Kit.button({
		Name = "Go",
		Parent = offer,
		Text = "Travel",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, 0),
		Size = UDim2.fromOffset(168, 50),
		TextSize = 20,
		BackgroundColor3 = C.accent,
		ZIndex = 6,
	}, take)
	Store.on("Profile", function()
		if open then
			showOffer()
		end
	end)
	local controls = Kit.new("Frame", {
		Name = "Controls",
		Parent = gui,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -46, 1, -48),
		Size = UDim2.fromOffset(58, 126),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, { Kit.scale() })
	for i, mark in { "+", "-" } do
		Kit.button({
			Name = if i == 1 then "ZoomIn" else "ZoomOut",
			Parent = controls,
			Text = mark,
			Position = UDim2.fromOffset(0, (i - 1) * 66),
			Size = UDim2.fromOffset(58, 58),
			TextSize = 30,
			BackgroundColor3 = C.slate,
		}, function()
			zoomTo(zoom * (if i == 1 then 1.5 else 1 / 1.5))
		end)
	end
	local close = Kit.close({
		Parent = gui,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -46, 0, 44),
		Size = UDim2.fromOffset(48, 46),
		ZIndex = 5,
	}, MapScreen.close)
	Kit.scale().Parent = close

	-- one finger or the mouse moves the map; a press that never moved is a tap
	local held: InputObject? = nil
	local from, moved = Vector2.zero, 0
	local surface =
		Kit.new("TextButton", { Name = "Surface", Parent = window, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 }) :: TextButton
	surface.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			held, from, moved = input, Vector2.new(input.Position.X, input.Position.Y), 0
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not open then
			return
		elseif input.UserInputType == Enum.UserInputType.MouseWheel then
			zoomTo(zoom * 1.25 ^ input.Position.Z)
		elseif held and (input.UserInputType == Enum.UserInputType.MouseMovement or input == held) then
			local at = Vector2.new(input.Position.X, input.Position.Y)
			moved += (at - from).Magnitude
			centre -= (at - from) / world.AbsoluteSize
			from = at
			layout()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if held and (input == held or input.UserInputType == Enum.UserInputType.MouseButton1) then
			held = nil
			if open and moved < 8 then
				pin(Vector2.new(input.Position.X, input.Position.Y))
				task.delay(0.3, refresh)
			end
		end
	end)
	local pinchFrom = 1
	surface.TouchPinch:Connect(function(_, size, _, state)
		if state == Enum.UserInputState.Begin then
			pinchFrom = zoom
		end
		moved += 20
		zoomTo(pinchFrom * size)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		elseif input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect then
			MapScreen.toggle()
		elseif open and (input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.ButtonB) then
			MapScreen.close()
		end
	end)

	Here.on(view) -- draws it now, so opening it is quick
	Kit.onLayout(function()
		local camera = Workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		fit = math.min(size.X, size.Y) - 60
		layout()
	end)
	-- a new stop takes over from a pin
	local stop = ""
	Store.on("Delivery", function(d)
		local now = if d then `{d.job.id}{d.stage}{d.stop}` else ""
		if now ~= stop then
			stop = now
			if Navigator.target and Navigator.target.name == "Your pin" then
				Navigator.setOverride(nil)
			end
		end
	end)
	local wait = 0
	RunService.Heartbeat:Connect(function(dt)
		wait += dt
		if wait > 0.1 then
			wait = 0
			refresh()
		end
	end)
end

return MapScreen
