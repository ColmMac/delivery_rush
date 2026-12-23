--!strict
-- Theme and small building blocks shared by every screen.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Audio = require(script.Parent.Parent.Audio)
local Icons = require(script.Parent.Icons)

local Kit = {}

Kit.Color = {
	bg = Color3.fromRGB(33, 58, 138), -- window body
	card = Color3.fromRGB(50, 84, 184),
	raised = Color3.fromRGB(104, 124, 178), -- quiet or unavailable buttons
	line = Color3.fromRGB(24, 42, 104), -- empty part of bars, slots
	text = Color3.fromRGB(255, 255, 255),
	muted = Color3.fromRGB(200, 217, 255),
	ink = Color3.fromRGB(14, 20, 48), -- every outline
	accent = Color3.fromRGB(64, 212, 78),
	accentDark = Color3.fromRGB(38, 150, 60),
	cash = Color3.fromRGB(140, 255, 110),
	amber = Color3.fromRGB(255, 196, 38),
	red = Color3.fromRGB(255, 76, 76),
	blue = Color3.fromRGB(56, 172, 255),
	pink = Color3.fromRGB(255, 96, 172),
	purple = Color3.fromRGB(158, 98, 255),
	orange = Color3.fromRGB(255, 138, 44),
	-- the darker look of the full-screen garage, rewards and map
	night = Color3.fromRGB(22, 24, 33),
	slate = Color3.fromRGB(66, 72, 92),
	steel = Color3.fromRGB(96, 104, 128),
}
Kit.Bold = Enum.Font.FredokaOne
Kit.Black = Enum.Font.FredokaOne
Kit.Medium = Enum.Font.FredokaOne

Kit.touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

-- One ScreenGui per layer so popups can sit above the HUD
local screens: { ScreenGui } = {}
function Kit.screen(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = order
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ClipToDeviceSafeArea = false -- backdrops reach under a phone's notch
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	table.insert(screens, gui)
	return gui
end

Kit.Bleed = 120 -- pixels a backdrop goes past each side of the screen, to cover the notch margins

-- Hides every layer except `keep` and any named in `also`; returns a function that brings them back
function Kit.hideScreens(keep: ScreenGui, also: { string }?): () -> ()
	local hidden = {}
	for _, gui in screens do
		if gui ~= keep and gui.Enabled and not table.find(also or {}, gui.Name) then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
	return function()
		for _, gui in hidden do
			gui.Enabled = true
		end
	end
end

function Kit.new(class: string, props: { [string]: any }, children: { Instance }?): any
	local object = Instance.new(class) :: any
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
	end
	if object:IsA("TextLabel") or object:IsA("TextButton") then
		object.Font = Kit.Bold
		object.TextColor3 = Kit.Color.text
		object.TextSize = 14
		object.Text = ""
	end
	if object:IsA("TextLabel") then
		object.BackgroundTransparency = 1
	end
	if object:IsA("GuiButton") then
		object.AutoButtonColor = false
	end
	local parent = nil
	for key, value in props do
		if key == "Parent" then
			parent = value
		else
			object[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = object
	end
	object.Parent = parent
	return object
end

function Kit.corner(radius: number): UICorner
	return Kit.new("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Kit.stroke(color: Color3, thickness: number?, transparency: number?): UIStroke
	return Kit.new("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Kit.padding(x: number, y: number): UIPadding
	return Kit.new("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	})
end

function Kit.list(gap: number, horizontal: boolean?, align: Enum.HorizontalAlignment?): UIListLayout
	return Kit.new("UIListLayout", {
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
	})
end

-- The dark outline that keeps white lettering readable on any colour
function Kit.outline(label: Instance, thickness: number?): UIStroke
	return Kit.new("UIStroke", {
		Name = "Outline",
		Color = Kit.Color.ink,
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = label,
	})
end

-- Outlined text. Outline = false leaves the outline off.
function Kit.label(props: { [string]: any }): TextLabel
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	local outlined = props.Outline ~= false
	props.Outline = nil
	local label = Kit.new("TextLabel", props)
	if outlined then
		Kit.outline(label, math.clamp(label.TextSize / 11, 1.3, 3))
	end
	return label
end

function Kit.icon(parent: Instance, name: string, x: number, y: number, size: number, props: { [string]: any }?): ImageLabel
	local image = Icons.new(name) :: any
	image.Position, image.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(size, size)
	for key, value in props or {} do
		image[key] = value
	end
	image.Parent = parent
	return image
end

--[[
	Puts an icon in front of a label's text and keeps it there, whatever the alignment, as the text changes.
	Hidden while the text is empty. Change it with Icons.set.
]]
function Kit.tag(label: TextLabel, name: string, size: number?): ImageLabel
	local side = size or math.ceil(label.TextSize * 1.45)
	local room = side + math.ceil(side * 0.22)
	Kit.new("UIPadding", { PaddingLeft = UDim.new(0, room), Parent = label })
	local image = Kit.icon(label, name, 0, 0, side, { AnchorPoint = Vector2.new(0, 0.5), ZIndex = label.ZIndex + 1 })
	local function place()
		local scale = image.AbsoluteSize.X / side
		local width = label.AbsoluteSize.X - room * scale
		local spare = if width > 0 then math.max(0, width - label.TextBounds.X) / width else 0
		local start = if label.TextXAlignment == Enum.TextXAlignment.Center
			then spare / 2
			elseif label.TextXAlignment == Enum.TextXAlignment.Right then spare
			else 0
		image.Position = UDim2.new(start, -room, 0.5, 0)
		image.Visible = label.Text ~= ""
	end
	label:GetPropertyChangedSignal("TextBounds"):Connect(place)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	label:GetPropertyChangedSignal("Text"):Connect(place)
	place()
	return image
end

-- Light at the top, darker at the bottom; `lip` adds a hard dark edge underneath, like the side of a thick button
local function grey(v: number): Color3
	return Color3.new(v, v, v)
end
function Kit.shade(lip: number?): UIGradient
	local keys = { ColorSequenceKeypoint.new(0, grey(1)), ColorSequenceKeypoint.new(if lip then 1 - lip else 1, grey(0.86)) }
	if lip then
		table.insert(keys, ColorSequenceKeypoint.new(1 - lip + 0.004, grey(0.58)))
		table.insert(keys, ColorSequenceKeypoint.new(1, grey(0.58)))
	end
	return Kit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(keys) })
end

-- Panels scale with the viewport so the same layout works on phones and monitors
local scaled: { UIScale } = {}
local function factor(): number
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	-- on a computer the left-hand column (wallet, goal, menu, map) has to fit under Roblox's top bar
	local tall = if Kit.touch then size.Y / 700 else (size.Y - 86) / 625
	return math.clamp(math.min(size.X / 1180, tall), 0.5, 1.25)
end

-- Windows fill more of a small screen than the panels around its edge, so their text stays readable on a phone
Kit.Window = Vector2.new(640, 460)
local windows: { [UIScale]: boolean } = {}
local function windowFactor(): number
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	return math.clamp(math.min((size.X - 60) / Kit.Window.X, (size.Y - 48) / Kit.Window.Y), 0.5, 1.15)
end

-- A screen that works out its own size says so here, so that Kit.pop settles on it
local own: { [UIScale]: number } = {}
function Kit.setRest(scale: UIScale, value: number)
	own[scale] = value
	scale.Scale = value
end

-- The size a UIScale should rest at
local function resting(scale: UIScale): number
	return if own[scale] then own[scale] elseif windows[scale] then windowFactor() elseif table.find(scaled, scale) then factor() else 1
end

function Kit.scale(): UIScale
	local s = Kit.new("UIScale", { Scale = factor() })
	table.insert(scaled, s)
	return s
end

--[[
	For layers that stack below Roblox's own top bar: calls back with the bar's height and the panel scale, now
	and whenever either changes (the bar's height reads 0 while the game is starting).
]]
local layouts: { (number, number) -> () } = {}
local function relayout()
	local inset = math.max(GuiService:GetGuiInset().Y, GuiService.TopbarInset.Max.Y)
	for _, place in layouts do
		place(inset, factor())
	end
end
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(relayout)

function Kit.onLayout(place: (number, number) -> ())
	table.insert(layouts, place)
	relayout()
end

-- The goal card sits beside the wallet where there is room, else under it (which moves the minimap down on touch)
function Kit.goalBeside(): boolean
	local camera = Workspace.CurrentCamera
	return Kit.touch and camera ~= nil and camera.ViewportSize.X / 2 > 24 + 655 * factor()
end

function Kit.watchViewport()
	local function apply()
		local f = factor()
		for _, s in scaled do
			s.Scale = own[s] or f
		end
		for s in windows do
			s.Scale = windowFactor()
		end
		relayout()
	end
	local function hook()
		local camera = Workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(apply)
			apply()
		end
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hook)
	hook()
end

-- Roblox's player list sits over the top right corner and swallows clicks, so it steps aside for open panels
local openPanels: { [string]: boolean } = {}
function Kit.panel(name: string, isOpen: boolean)
	openPanels[name] = if isOpen then true else nil
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, next(openPanels) == nil)
	relayout() -- notices move out of a window's way
end

function Kit.panelOpen(): boolean
	return next(openPanels) ~= nil
end

function Kit.tween(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local tween = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal)
	tween:Play()
	return tween
end

-- Grows, squashes or settles anything with a UIScale, whatever size it normally is
function Kit.pop(object: GuiObject, from: number?, to: number?, seconds: number?)
	local scale = object:FindFirstChildOfClass("UIScale") or Kit.new("UIScale", { Parent = object })
	local rest = resting(scale)
	if from then
		scale.Scale = rest * from
	end
	Kit.tween(scale, seconds or 0.25, { Scale = rest * (to or 1) }, Enum.EasingStyle.Back)
end

--[[
	Chunky button: glossy face, thick outline, and a lip it sinks into when pressed.
	Its Text, BackgroundColor3 and Visible can be changed freely afterwards. Icon puts a picture before the text.
]]
function Kit.button(props: { [string]: any }, onClick: () -> ()): TextButton
	props.BackgroundColor3 = props.BackgroundColor3 or Kit.Color.accent
	local radius, textColor, fade = props.Radius or 12, props.TextColor3 or Kit.Color.text, props.TextTransparency or 0
	local height = if props.Size then props.Size.Y.Offset else 0
	local lip = if height > 0 then math.clamp(4 / height, 0.05, 0.14) else 0.1
	local icon = props.Icon
	props.Radius, props.TextColor3, props.Icon = nil, nil, nil
	props.TextTransparency = 1 -- the label below shows it, with an outline
	local button = Kit.new("TextButton", props, { Kit.corner(radius), Kit.shade(lip), Kit.stroke(Kit.Color.ink, 2.5) }) :: TextButton
	local size = button.TextSize
	local label = Kit.label({
		Name = "Label",
		Parent = button,
		Text = button.Text,
		TextSize = size,
		TextColor3 = textColor,
		Outline = if select(3, textColor:ToHSV()) < 0.3 then false else nil, -- dark words need no dark outline
		TextTransparency = fade,
		RichText = button.RichText,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, -12, 1 - lip, 0),
		TextScaled = true,
		ZIndex = 2,
	})
	Kit.new("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 6, Parent = label })
	if icon then
		Kit.tag(label, icon, math.ceil(size * 1.45))
	end
	button:GetPropertyChangedSignal("Text"):Connect(function()
		label.Text = button.Text
	end)

	button.MouseEnter:Connect(function()
		if not Kit.touch then
			Kit.pop(button, nil, 1.04, 0.15)
		end
	end)
	button.MouseLeave:Connect(function()
		Kit.pop(button, nil, 1, 0.15)
	end)
	button.MouseButton1Down:Connect(function()
		Kit.pop(button, nil, 0.92, 0.08)
	end)
	button.MouseButton1Up:Connect(function()
		Kit.pop(button, nil, 1, 0.3)
	end)
	local busy = false
	button.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		Audio.play("Click")
		onClick()
		busy = false
	end)
	return button
end

function Kit.bar(props: { [string]: any }, color: Color3): (Frame, Frame)
	props.BackgroundColor3 = props.BackgroundColor3 or Kit.Color.line
	local fill = Kit.new("Frame", { Name = "Fill", BackgroundColor3 = color, Size = UDim2.fromScale(0, 1) }, { Kit.corner(8), Kit.shade() })
	return Kit.new("Frame", props, { Kit.corner(8), Kit.stroke(Kit.Color.ink, 2), fill }), fill
end

-- A coloured, outlined block to put things on
function Kit.block(props: { [string]: any }, radius: number?): Frame
	props.BackgroundColor3 = props.BackgroundColor3 or Kit.Color.card
	return Kit.new("Frame", props, { Kit.corner(radius or 16), Kit.shade(), Kit.stroke(Kit.Color.ink, 2.5) })
end

export type Window = { frame: Frame, body: Frame, title: TextLabel, icon: ImageLabel, header: { Frame }, open: () -> (), close: () -> () }

-- A big centred window: coloured header with a tilted icon, and a red X on the corner
function Kit.window(gui: ScreenGui, name: string, color: Color3, icon: string, onClose: () -> ()): Window
	local scale = Kit.new("UIScale", { Scale = windowFactor() })
	windows[scale] = true
	local frame = Kit.new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 8),
		Size = UDim2.fromOffset(Kit.Window.X, Kit.Window.Y),
		BackgroundColor3 = Kit.Color.bg,
		Visible = false,
		Active = true,
		Parent = gui,
	}, { Kit.corner(24), Kit.stroke(Kit.Color.ink, 4), scale })
	local header = Kit.new(
		"Frame",
		{ Name = "Header", Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = color, Parent = frame },
		{ Kit.corner(24), Kit.shade() }
	)
	-- squares off the header's lower corners
	local skirt = Kit.new(
		"Frame",
		{ Name = "Skirt", Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = color:Lerp(Color3.new(), 0.1), Parent = frame }
	)
	Kit.new("Frame", { Name = "Edge", Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = Kit.Color.ink, Parent = frame })
	local badge = Kit.icon(frame, icon, -6, -24, 90, { Rotation = -6, ZIndex = 4 })
	local title = Kit.label({ Parent = frame, Text = name, Position = UDim2.fromOffset(92, 6), Size = UDim2.new(1, -160, 0, 48), TextSize = 34, ZIndex = 4 })
	Kit.button({
		Name = "Close",
		Parent = frame,
		Text = "X",
		Position = UDim2.new(1, -40, 0, -12),
		Size = UDim2.fromOffset(52, 50),
		BackgroundColor3 = Kit.Color.red,
		TextSize = 28,
		Radius = 14,
		ZIndex = 6,
	}, onClose)
	local body =
		Kit.new("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 74), Size = UDim2.new(1, -32, 1, -86), Parent = frame })
	return {
		frame = frame,
		body = body,
		title = title,
		icon = badge,
		header = { header, skirt },
		open = function()
			if not frame.Visible then
				frame.Visible = true
				Kit.pop(frame, 0.75, 1, 0.35)
			end
		end,
		close = function()
			frame.Visible = false
		end,
	}
end

-- Confetti from the middle of `parent`, for good news only
function Kit.burst(parent: GuiObject)
	local colors = { Kit.Color.accent, Kit.Color.amber, Kit.Color.blue, Kit.Color.pink, Kit.Color.purple }
	for i = 1, 18 do
		local angle, reach = i / 18 * math.pi * 2, math.random(110, 210)
		local piece = Kit.new("Frame", {
			Name = "Confetti",
			Parent = parent,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(12, 8),
			Rotation = math.random(0, 180),
			BackgroundColor3 = colors[i % #colors + 1],
			ZIndex = 0,
		}, { Kit.corner(3) })
		Kit.tween(
			piece,
			0.9,
			{ Position = UDim2.new(0.5, math.cos(angle) * reach * 1.5, 0.5, math.sin(angle) * reach), Rotation = 360, BackgroundTransparency = 1 }
		)
		task.delay(0.95, piece.Destroy, piece)
	end
end

function Kit.clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

function Kit.scroller(props: { [string]: any }, gap: number): ScrollingFrame
	props.BackgroundTransparency = 1
	props.ScrollBarThickness = 6
	props.ScrollBarImageColor3 = Kit.Color.muted
	props.CanvasSize = UDim2.new()
	props.AutomaticCanvasSize = Enum.AutomaticSize.Y
	props.ScrollingDirection = Enum.ScrollingDirection.Y
	return Kit.new("ScrollingFrame", props, {
		Kit.list(gap),
		Kit.new("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingTop = UDim.new(0, 3), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 8) }),
	})
end

return Kit
