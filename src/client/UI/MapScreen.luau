--!strict
--[[
	The full map: the whole island with its districts, your route and what is going on. Drag to move, scroll, pinch or
	use the buttons to zoom, and tap anywhere to have the arrows lead there.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CityData = require(ReplicatedStorage:WaitForChild("Shared").CityData)

local Audio = require(script.Parent.Parent.Audio)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local MapDraw = require(script.Parent.MapDraw)
local C = Kit.Color

local MapScreen = {}

local ICONS: { [string]: string } = {
	["Town Centre"] = "shoes",
	Speedway = "flag",
	Docks = "truck",
	["Motor Works"] = "wrench",
	Farmland = "grocery",
	Southside = "heart",
	["Forest Way"] = "hamper",
	["North Ridge"] = "star",
}
local PIN = Color3.fromRGB(196, 92, 255)
local gui: ScreenGui
local window: Frame
local world: Frame
local open = false
local restore: (() -> ())? = nil
local zoom, centre = 1, Vector2.new(0.5, 0.5) -- of the whole map showing, and the middle of the view as a fraction
local fit = 600 -- pixels the map's longer side takes at zoom 1

local signs: { UIScale } = {} -- names and pictures shrink with a small map
local signScale = 1
local function layout()
	signScale = math.clamp(fit * zoom / 820, 0.42, 1.15)
	local size = Vector2.new(MapDraw.Width, MapDraw.Depth) / math.max(MapDraw.Width, MapDraw.Depth) * fit * zoom
	local view = window.AbsoluteSize
	local function limit(at: number, map: number, room: number): number
		local reach = math.min(0.5, room / 2 / math.max(map, 1))
		return math.clamp(at, reach, 1 - reach)
	end
	centre = Vector2.new(limit(centre.X, size.X, view.X), limit(centre.Y, size.Y, view.Y))
	world.Size = UDim2.fromOffset(size.X, size.Y)
	world.Position = UDim2.new(0.5, -centre.X * size.X, 0.5, -centre.Y * size.Y)
	for _, sign in signs do
		sign.Scale = signScale
	end
end

local function zoomTo(value: number)
	zoom = math.clamp(value, 1, 5)
	layout()
end

local function marker(size: number, icon: string?, color: Color3?): Frame
	local spot = Kit.new("Frame", {
		Parent = world,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color or C.night,
		BackgroundTransparency = if color then 0 else 1,
		Visible = false,
		ZIndex = 7,
	}, { Kit.corner(size) })
	if color then
		Kit.stroke(Color3.new(1, 1, 1), 2.5).Parent = spot
	end
	if icon then
		Kit.icon(spot, icon, 0, 0, size, { ZIndex = 8 })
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
	local character = Players.LocalPlayer.Character
	local root = character and character.PrimaryPart
	if root then
		local look = root.CFrame.LookVector
		me.Position = MapDraw.place(root.Position.X, root.Position.Z)
		me.Rotation = math.deg(math.atan2(look.X, -look.Z))
	end
	local t, route = Navigator.target, Navigator.route
	target.Visible = t ~= nil
	if t then
		target.Position, target.BackgroundColor3 = MapDraw.place(t.x, t.z), t.color
	end
	for i = 1, math.max(#route - 1, #lines) do
		if t and i < #route then
			lines[i] = MapDraw.segment(world, route[i].x, route[i].z, route[i + 1].x, route[i + 1].z, 40, t.color, 6, lines[i])
		elseif lines[i] then
			lines[i].Visible = false
		end
	end
	local event = Store.get("TownEvent")
	for i, spot in crates do
		local crate = event and event.crates and event.crates[i]
		spot.Visible = crate ~= nil and crate ~= false
		if crate then
			spot.Position = MapDraw.place(crate.x, crate.z)
		end
	end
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
	zoomTo(1)
	refresh()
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
	local spot = (at - world.AbsolutePosition) / world.AbsoluteSize
	local x, z = CityData.Bounds.x0 + spot.X * MapDraw.Width, CityData.Bounds.z0 + spot.Y * MapDraw.Depth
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
		{ "Next stop", C.accent },
		{ "Your pin", PIN },
		{ "Road", Color3.fromRGB(250, 178, 72) },
		{ "Motorway", Color3.fromRGB(240, 122, 48) },
		{ "Race track", Color3.fromRGB(58, 62, 74) },
	}
	for i, entry in rows do
		local y = 14 + (i - 1) * 30
		Kit.new("Frame", {
			Parent = parent,
			Position = UDim2.fromOffset(14, y + 3),
			Size = UDim2.fromOffset(if i > 3 then 26 else 18, if i > 3 then 9 else 18),
			BackgroundColor3 = entry[2],
		}, { Kit.corner(9), Kit.stroke(Color3.new(1, 1, 1), 1.5) })
		Kit.label({ Parent = parent, Text = entry[1], Position = UDim2.fromOffset(50, y), Size = UDim2.new(1, -56, 0, 24), TextSize = 17 })
	end
	local crate = 14 + #rows * 30
	Kit.icon(parent, "gift", 8, crate - 4, 32)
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
		BackgroundColor3 = Color3.fromRGB(58, 126, 190),
	}, { Kit.corner(26) })
	Kit.new("Frame", {
		Name = "Rim",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -60, 1, -60),
		BackgroundTransparency = 1,
	}, {
		Kit.corner(26),
		Kit.stroke(C.ink, 5),
	})
	world = Kit.new("Frame", { Name = "World", Parent = window })
	MapDraw.draw(world, 1.25, true)
	local function sign(object: Instance)
		table.insert(signs, Kit.new("UIScale", { Parent = object }))
	end
	for _, district in CityData.Districts do
		local at = MapDraw.place(district.x, district.z)
		sign(Kit.icon(world, ICONS[district.name] or "flag", 0, 0, 44, { AnchorPoint = Vector2.new(0.5, 1), Position = at, ZIndex = 7 }))
		sign(Kit.label({
			Parent = world,
			Text = district.name,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = at,
			Size = UDim2.fromOffset(170, 24),
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 8,
		}))
	end
	target = marker(20, nil, C.accent)
	for i = 1, 5 do
		crates[i] = marker(34, "gift")
	end
	me = MapDraw.arrow(world, 30)
	sign(me)

	local key = Kit.new("Frame", {
		Name = "Legend",
		Parent = gui,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 48, 1, -48),
		Size = UDim2.fromOffset(176, 232),
		BackgroundColor3 = C.night,
		BackgroundTransparency = 0.15,
		ZIndex = 3,
	}, { Kit.corner(18), Kit.stroke(C.steel, 1.5), Kit.scale() })
	legend(key)
	local title = Kit.label({
		Parent = gui,
		Name = "Title",
		Text = "MAP",
		Position = UDim2.fromOffset(56, 44),
		Size = UDim2.fromOffset(300, 50),
		TextSize = 40,
		ZIndex = 3,
	})
	Kit.scale().Parent = title
	local tip = Kit.label({
		Parent = gui,
		Name = "Tip",
		Text = "Tap anywhere and the arrows will take you there",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -42),
		Size = UDim2.fromOffset(520, 26),
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	Kit.scale().Parent = tip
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
			TextSize = 38,
			Radius = 16,
			BackgroundColor3 = C.slate,
		}, function()
			zoomTo(zoom * (if i == 1 then 1.5 else 1 / 1.5))
		end)
	end
	local close = Kit.button({
		Name = "Close",
		Parent = gui,
		Text = "X",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(58, 56),
		BackgroundColor3 = C.red,
		TextSize = 30,
		Radius = 16,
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
