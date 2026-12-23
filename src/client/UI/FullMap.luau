--!strict
-- The whole town on one screen, with every stop of the current delivery. M or a press on the minimap opens it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Format = require(ReplicatedStorage:WaitForChild("Shared").Format)
local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local MapView = require(script.Parent.MapView)
local Phone = require(script.Parent.Phone)
local C = Kit.Color

local FullMap = {}
local SIZE, SIDE, MAX_ZOOM = 560, 232, 4
local SHOWN, HIDDEN = UDim2.new(0.5, 0, 0.5, 14), UDim2.new(0.5, 0, 0.5, 44)
local EXTENT = MapView.Extent

local open = false
local backdrop: TextButton
local panel: Frame
local area: Frame
local view: MapView.View
local zoom, cx, cz = 1, 0, 0 -- magnification and the town position in the middle of the map

local function studsPerPixel(): number
	return 2 * EXTENT / (SIZE * zoom)
end

local function place()
	local limit = EXTENT - EXTENT / zoom
	cx, cz = math.clamp(cx, -limit, limit), math.clamp(cz, -limit, limit)
	local k = 1 / studsPerPixel()
	view.canvas.Size = UDim2.fromOffset(SIZE * zoom, SIZE * zoom)
	view.canvas.Position = UDim2.fromOffset(SIZE / 2 - (cx + EXTENT) * k, SIZE / 2 - (cz + EXTENT) * k)
	for _, street in view.streets do
		street.TextSize = math.floor(10 * math.sqrt(zoom) + 0.5)
	end
end

-- (x, z) stays where it is on screen
local function zoomTo(level: number, x: number, z: number)
	level = math.clamp(level, 1, MAX_ZOOM)
	cx, cz = x + (cx - x) * zoom / level, z + (cz - z) * zoom / level
	zoom = level
	place()
end

local function centreOnMe(level: number)
	local p = Navigator.position()
	if p then
		cx, cz = p.X, p.Z
	end
	zoom = level
	place()
end

function FullMap.isOpen(): boolean
	return open
end

function FullMap.open()
	if open then
		return
	end
	if Phone.isOpen() then
		Phone.close()
	end
	open = true
	Net.report("Map")
	zoom, cx, cz = 1, 0, 0
	place()
	backdrop.Visible, panel.Visible = true, true
	Kit.tween(backdrop, 0.2, { BackgroundTransparency = 0.45 })
	Kit.tween(panel, 0.25, { Position = SHOWN })
end

function FullMap.close()
	if not open then
		return
	end
	open = false
	Kit.tween(backdrop, 0.15, { BackgroundTransparency = 1 })
	Kit.tween(panel, 0.15, { Position = HIDDEN })
	task.delay(0.12, function()
		if not open then
			backdrop.Visible, panel.Visible = false, false
		end
	end)
end

function FullMap.toggle()
	Audio.play("Click")
	if open then
		FullMap.close()
	else
		FullMap.open()
	end
end

-- Right-hand column: the stops in order, then what the colours mean
local function buildSide(side: Frame): () -> ()
	local rows = Kit.new("Frame", { Name = "Stops", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 74), Size = UDim2.new(1, 0, 0, 230), Parent = side })
	local summary = Kit.label({ Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 18), TextSize = 13, Font = Kit.Medium, TextColor3 = C.muted, Parent = side })
	local key = Kit.new("Frame", { Name = "Key", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -48), Size = UDim2.new(1, 0, 0, 84), Parent = side })
	local names = { { "House", "Homes" }, { "Restaurant", "Food" }, { "Shop", "Shops" }, { "Office", "Offices" }, { "Warehouse", "Warehouses" }, { "Landmark", "Landmarks" } }
	for i, item in names do
		local x, y = (i - 1) % 2 * 112, math.floor((i - 1) / 2) * 28
		Kit.new("Frame", { Position = UDim2.fromOffset(x, y + 4), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = MapView.Buildings[item[1]], Parent = key }, { Kit.corner(4) })
		Kit.label({ Text = item[2], Position = UDim2.fromOffset(x + 22, y), Size = UDim2.fromOffset(88, 22), TextSize = 13, Font = Kit.Medium, TextColor3 = C.muted, Parent = key })
	end
	Kit.label({
		Text = if Kit.touch then "Drag to move  ·  + and − to zoom" else "Drag to move  ·  Scroll to zoom\nPress M to close", TextWrapped = true, TextSize = 12, Font = Kit.Medium, TextColor3 = C.muted,
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 32), Parent = side,
	})

	local drawn: any = nil
	local first: TextLabel? = nil
	return function()
		if drawn ~= Navigator.stops then
			drawn = Navigator.stops
			first = nil
			Kit.clear(rows)
			for i, stop in Navigator.stops do
				local row = Kit.new("Frame", { Position = UDim2.fromOffset(0, (i - 1) * 56), Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = if i == 1 then C.raised else C.card, Parent = rows }, { Kit.corner(12) })
				local badge = MapView.badge(26, stop.color, stop.icon)
				badge.Position = UDim2.fromOffset(25, 25)
				badge.Parent = row
				Kit.label({ Text = stop.name, Position = UDim2.fromOffset(48, 7), Size = UDim2.new(1, -56, 0, 18), TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
				local detail = Kit.label({ Text = stop.action, Position = UDim2.fromOffset(48, 26), Size = UDim2.new(1, -56, 0, 16), TextSize = 12, Font = Kit.Medium, TextColor3 = C.muted, Parent = row })
				if i == 1 then
					first = detail
				else
					detail.Text = `{stop.action}  ·  {Format.distance(stop.leg)} further`
				end
			end
		end
		local next = Navigator.stops[1]
		if next and first then
			first.Text = if Navigator.detour then next.action else `{next.action}  ·  {Format.distance(Navigator.distance)} away`
		end
		local target = Navigator.target
		summary.Text = if Navigator.detour and target
			then `Heading to {target.name}  ·  {Format.distance(Navigator.distance)}`
			elseif next then "Your delivery"
			else "No delivery. Take a job to see its route."
	end
end

function FullMap.start()
	local gui = Kit.screen("FullMap", 22)
	backdrop = Kit.new("TextButton", { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 1, Visible = false, Parent = gui })
	backdrop.Activated:Connect(FullMap.close)
	panel = Kit.new("Frame", {
		Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = HIDDEN, Size = UDim2.fromOffset(SIZE + SIDE + 50, SIZE + 32), BackgroundColor3 = C.bg, Visible = false, Active = true, ZIndex = 2, Parent = gui,
	}, { Kit.corner(22), Kit.stroke(C.line, 2), Kit.scale() })
	area = Kit.new("Frame", { Name = "Area", Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(SIZE, SIZE), BackgroundColor3 = MapView.Sea, ClipsDescendants = true, Active = true, Parent = panel })
	view = MapView.create(area, true)
	for i, control in { { "+", 1.6 }, { "−", 1 / 1.6 }, { "◎", 0 } } do
		local factor = control[2] :: number
		Kit.button({
			Name = `Zoom{i}`, Parent = area, Text = control[1], TextSize = 22, ZIndex = 30, BackgroundColor3 = C.bg,
			AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -10 - (3 - i) * 46), Size = UDim2.fromOffset(40, 40),
		}, function()
			if factor == 0 then
				centreOnMe(math.max(zoom, 2))
			elseif zoom == 1 and factor > 1 then
				centreOnMe(factor)
			else
				zoomTo(zoom * factor, cx, cz)
			end
		end)
	end

	local side = Kit.new("Frame", { Name = "Side", BackgroundTransparency = 1, Position = UDim2.fromOffset(SIZE + 34, 16), Size = UDim2.new(0, SIDE, 1, -32), Parent = panel }, {
		Kit.label({ Text = "Town map", Size = UDim2.new(1, -44, 0, 34), TextSize = 24, Font = Kit.Black }),
	})
	Kit.button({ Name = "Close", Parent = side, Text = "✕", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(36, 34), BackgroundColor3 = C.raised, TextSize = 16 }, FullMap.close)
	local updateSide = buildSide(side)

	-- drag to pan, wheel to zoom at the cursor ------------------------------------------------------
	local dragging: InputObject? = nil
	local last = Vector3.zero
	local function screenScale(): number
		return area.AbsoluteSize.X / SIZE
	end
	area.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, last = input, input.Position
		end
	end)
	area.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			local offset = Vector2.new(input.Position.X, input.Position.Y) - area.AbsolutePosition
			local k = studsPerPixel() / screenScale()
			local half = area.AbsoluteSize / 2
			zoomTo(zoom * 1.25 ^ input.Position.Z, cx + (offset.X - half.X) * k, cz + (offset.Y - half.Y) * k)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input == dragging or (input.UserInputType == Enum.UserInputType.MouseMovement and dragging.UserInputType == Enum.UserInputType.MouseButton1)) then
			local k = studsPerPixel() / screenScale()
			cx -= (input.Position.X - last.X) * k
			cz -= (input.Position.Y - last.Y) * k
			last = input.Position
			place()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == dragging then
			dragging = nil
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.DPadLeft) then
			FullMap.toggle()
		end
	end)
	Store.on("OpenDealership", FullMap.close)

	RunService.RenderStepped:Connect(function()
		if not open then
			return
		elseif Phone.isOpen() then
			FullMap.close()
			return
		end
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		if root then
			local p = root.Position
			view.update(p, root.CFrame.LookVector)
			local reach = EXTENT / zoom - 10 * studsPerPixel()
			view.me.Visible = math.abs(p.X - cx) < reach and math.abs(p.Z - cz) < reach -- its arrow is rotated, so it would not clip
		end
		updateSide()
	end)
end

return FullMap
