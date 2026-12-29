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
local Prompts = require(script.Parent.Prompts)

local Kit = {}

--[[
	The garage's look: dark see-through panels with a hairline edge, clean white lettering without outlines, flat white
	icons, amber for what is chosen or matters most, green for "go" and money. Every other screen wears UI/Plate, which
	is built on this.
]]
Kit.Color = {
	bg = Color3.fromRGB(24, 27, 33), -- panels and window bodies
	card = Color3.fromRGB(35, 39, 47),
	raised = Color3.fromRGB(50, 56, 67), -- quiet or unavailable buttons
	line = Color3.fromRGB(11, 13, 16), -- empty part of bars, slots
	edge = Color3.fromRGB(176, 188, 210), -- hairline round panels, mostly see-through
	text = Color3.fromRGB(244, 246, 250),
	muted = Color3.fromRGB(162, 170, 184),
	ink = Color3.fromRGB(16, 18, 22), -- lettering on amber
	accent = Color3.fromRGB(34, 122, 85), -- go
	accentDark = Color3.fromRGB(26, 82, 60),
	bright = Color3.fromRGB(72, 199, 142), -- green that has to show on dark: bars, markers
	cash = Color3.fromRGB(126, 219, 168),
	amber = Color3.fromRGB(255, 176, 56),
	red = Color3.fromRGB(214, 66, 70),
	blue = Color3.fromRGB(74, 144, 226),
	pink = Color3.fromRGB(224, 104, 158),
	purple = Color3.fromRGB(146, 112, 226),
	orange = Color3.fromRGB(240, 134, 52),
	night = Color3.fromRGB(20, 22, 27),
	slate = Color3.fromRGB(46, 51, 61),
	steel = Color3.fromRGB(92, 100, 116),
}
Kit.Glass = 0.14 -- how see-through panels over the game are
Kit.Bold = Enum.Font.BuilderSansBold
Kit.Black = Enum.Font.BuilderSansExtraBold
Kit.Medium = Enum.Font.BuilderSansMedium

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

-- The hairline round panels, cards and quiet buttons
function Kit.edge(transparency: number?): UIStroke
	return Kit.stroke(Kit.Color.edge, 1, transparency or 0.76)
end

-- A soft dark outline, only for lettering that floats over the game itself
function Kit.outline(label: Instance, thickness: number?): UIStroke
	return Kit.new("UIStroke", {
		Name = "Outline",
		Color = Kit.Color.ink,
		Thickness = thickness or 1.5,
		Transparency = 0.35,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = label,
	})
end

-- Quiet text is set lighter. Outline = true is for words straight over the game.
function Kit.label(props: { [string]: any }): TextLabel
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	local outlined = props.Outline == true
	props.Outline = nil
	props.Font = props.Font or (if props.TextColor3 == Kit.Color.muted then Kit.Medium else Kit.Bold)
	local label = Kit.new("TextLabel", props)
	if outlined then
		Kit.outline(label, math.clamp(label.TextSize / 16, 1, 2))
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
	if name:sub(1, 1) == "@" then -- a flat icon is part of the words
		local function tint()
			image.ImageColor3 = label.TextColor3
		end
		label:GetPropertyChangedSignal("TextColor3"):Connect(tint)
		tint()
	end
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

-- A touch lighter at the top; `lip` adds a darker edge underneath, so a button looks pressable
local function grey(v: number): Color3
	return Color3.new(v, v, v)
end
function Kit.shade(lip: number?): UIGradient
	local keys = { ColorSequenceKeypoint.new(0, grey(1)), ColorSequenceKeypoint.new(if lip then 1 - lip else 1, grey(0.92)) }
	if lip then
		table.insert(keys, ColorSequenceKeypoint.new(1 - lip + 0.004, grey(0.66)))
		table.insert(keys, ColorSequenceKeypoint.new(1, grey(0.66)))
	end
	return Kit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(keys) })
end

-- A small key cap, for "press this"
function Kit.key(parent: Instance, text: string, size: number, props: { [string]: any }?): Frame
	local cap = Kit.new("Frame", {
		Name = "Key",
		Parent = parent,
		Size = UDim2.fromOffset(math.max(size, 10 + #text * size * 0.42), size),
		BackgroundColor3 = Kit.Color.line,
		BackgroundTransparency = 0.15,
		ZIndex = 5,
	}, {
		Kit.corner(math.ceil(size * 0.26)),
		Kit.edge(0.8),
		Kit.label({ Text = text, TextSize = math.floor(size * 0.62), Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 }),
	})
	for key, value in props or {} do
		cap[key] = value
	end
	return cap
end

-- The same for a key the player should press now: it turns into the controller's button for it, and is gone on a touch screen
function Kit.prompt(parent: Instance, key: string, size: number, props: { [string]: any }?, pad: string?): Frame
	local cap = Kit.key(parent, key, size, props)
	local label = cap:FindFirstChildOfClass("TextLabel") :: TextLabel
	Prompts.follow(cap, key, function(words)
		label.Text = words
		cap.Size = UDim2.fromOffset(math.max(size, 10 + #words * size * 0.42), size)
	end, pad)
	return cap
end

-- With a controller, the button the stick starts from: the one called `name`, else the first there is. False when there is
-- nothing to press in there
function Kit.focus(container: Instance, name: string?): boolean
	if Prompts.device() ~= "Gamepad" then
		return true
	end
	local first: GuiButton? = nil
	local named = name and container:FindFirstChild(name, true)
	if named and named:IsA("GuiButton") then
		first = named
	else
		for _, item in container:GetDescendants() do
			if item:IsA("GuiButton") and item.Visible and item.Selectable then
				first = item
				break
			end
		end
	end
	if first then
		GuiService.SelectedObject = first
	end
	return first ~= nil
end

-- Lets go of whatever the controller had selected in there, or the buttons of the car would stay with the menu
function Kit.unfocus(container: Instance)
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(container) then
		GuiService.SelectedObject = nil
	end
end

-- Panels scale with the viewport so the same layout works on phones and monitors
local scaled: { UIScale } = {}
local function factor(): number
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	-- on a computer the left-hand column (menu, cash, level, goal, event, map) has to fit under Roblox's top bar
	local tall = if Kit.touch then size.Y / 700 else (size.Y - 78) / 590
	return math.clamp(math.min(size.X / 1180, tall), 0.5, 1.25)
end

-- Windows fill more of a small screen than the panels around its edge, so their text stays readable on a phone
Kit.Window = Vector2.new(800, 506)
local windows: { [UIScale]: number } = {} -- how wide each one is
local function windowFactor(width: number): number
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	return math.clamp(math.min((size.X - 40) / width, (size.Y - 40) / Kit.Window.Y, math.max(1.15, size.Y / 660)), 0.5, 1.8)
end

-- Sizes that are being animated (Kit.pop). One that is still on its way to the old size would undo a new one
local popping: { [UIScale]: Tween } = {}
local function setScale(scale: UIScale, value: number)
	local tween = popping[scale]
	if tween then
		popping[scale] = nil
		tween:Cancel()
	end
	scale.Scale = value
end

-- A screen that works out its own size says so here, so that Kit.pop settles on it
local own: { [UIScale]: number } = {}
function Kit.setRest(scale: UIScale, value: number)
	own[scale] = value
	setScale(scale, value)
end

function Kit.windowScale(): UIScale
	local scale = Kit.new("UIScale", { Scale = windowFactor(Kit.Window.X) })
	windows[scale] = Kit.Window.X
	return scale
end

-- Makes a window wider or narrower than Kit.Window
function Kit.setWide(window: GuiObject, width: number)
	local scale = window:FindFirstChildOfClass("UIScale") :: UIScale
	if windows[scale] ~= width then
		windows[scale] = width
		setScale(scale, windowFactor(width))
		window.Size = UDim2.fromOffset(width, window.Size.Y.Offset)
	end
end

-- The size a UIScale should rest at
local function resting(scale: UIScale): number
	return if own[scale] then own[scale] elseif windows[scale] then windowFactor(windows[scale]) elseif table.find(scaled, scale) then factor() else 1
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

--[[
	Where the delivery track starts and how big it is; whatever hangs below it (warnings, notices) follows from this.
	On a phone it is smaller, and sits in Roblox's top bar between Roblox's buttons and the menu if there is room for it
	there, so that a raid leaves the road in view.
]]
Kit.Track = if Kit.touch then 620 else 690 -- how wide it is, words included
local menu = 0
function Kit.setMenu(width: number) -- how much of the top right corner the menu takes on a phone
	menu = width
end
function Kit.trackPlace(inset: number, scale: number): (number, number)
	if not Kit.touch then
		return 8, scale -- a computer has room between Roblox's own buttons
	end
	local size = scale * 0.88
	local camera = Workspace.CurrentCamera
	local wide, half = if camera then camera.ViewportSize.X else 1280, Kit.Track / 2 * size
	local clear = wide / 2 - half >= GuiService.TopbarInset.Min.X and wide / 2 + half <= wide - 10 - menu * scale
	return if clear then 6 else inset + 8, size
end

--[[
	The left-hand column on a computer. Panels stack up from the minimap in the corner, lowest `rank` at the bottom, and
	close up over the ones that are hidden. `least` lets a panel give up height in a short window, and hide below that.
]]
Kit.Column = 216 -- width
local docked: { { object: GuiObject, rank: number, least: number?, full: number } } = {}
local stacking = false
local function stack()
	if stacking then
		return
	end
	stacking = true
	local f, y = factor(), 16
	local camera = Workspace.CurrentCamera
	local room = (if camera then camera.ViewportSize.Y - 66 else 654) / f
	for _, entry in docked do
		if entry.object.Visible and not entry.least then
			room -= entry.object.Size.Y.Offset + 8
		end
	end
	for _, entry in docked do
		if entry.least then
			local height = math.floor(math.min(entry.full, room))
			entry.object.Visible = height >= entry.least
			entry.object.Size = UDim2.fromOffset(entry.object.Size.X.Offset, math.max(height, entry.least))
		end
	end
	for _, entry in docked do
		local object = entry.object
		if object.Visible then
			object.Position = UDim2.new(0, 16, 1, -math.floor(y + 0.5))
			y += (object.Size.Y.Offset + 8) * f
		end
	end
	stacking = false
end
function Kit.dock(object: GuiObject, rank: number, least: number?)
	object.AnchorPoint = Vector2.new(0, 1)
	table.insert(docked, { object = object, rank = rank, least = least, full = object.Size.Y.Offset })
	table.sort(docked, function(a, b)
		return a.rank < b.rank
	end)
	object:GetPropertyChangedSignal("Visible"):Connect(stack)
	object:GetPropertyChangedSignal("Size"):Connect(stack)
	stack()
end
Kit.onLayout(stack)

function Kit.watchViewport()
	local function apply()
		local f = factor()
		for _, s in scaled do
			setScale(s, own[s] or f)
		end
		for s, width in windows do
			setScale(s, windowFactor(width))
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

-- The window on top of the others that are open
function Kit.topPanel(): ScreenGui?
	local top: ScreenGui? = nil
	for _, gui in screens do
		if openPanels[gui.Name] and (not top or gui.DisplayOrder > top.DisplayOrder) then
			top = gui
		end
	end
	return top
end

function Kit.panelOpen(): boolean
	return next(openPanels) ~= nil
end

-- True while one of these is on the screen: small windows that open over the menu
function Kit.covered(): boolean
	return openPanels.Gifts or openPanels.Personal or false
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
	local tween = Kit.tween(scale, seconds or 0.25, { Scale = rest * (to or 1) }, Enum.EasingStyle.Back)
	popping[scale] = tween
	tween.Completed:Connect(function()
		if popping[scale] == tween then
			popping[scale] = nil
		end
	end)
end

-- What a button does, once at a time: presses while it is still busy are ignored. Something going wrong does not leave it
-- dead for good
function Kit.once(action: () -> ()): () -> ()
	local busy = false
	return function()
		if busy then
			return
		end
		busy = true
		Audio.play("Click")
		local ok, problem = pcall(action)
		busy = false
		if not ok then
			error(problem, 0)
		end
	end
end

-- A finger that slides off a button, or a window that shuts under it, still lets go of it
function Kit.release(button: GuiButton)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			Kit.pop(button, nil, 1, 0.2)
		end
	end)
	button.AncestryChanged:Connect(function()
		local scale = button:FindFirstChildOfClass("UIScale")
		if scale and not button.Parent then
			popping[scale] = nil
		end
	end)
end

-- Dark words on amber and other light colours, white on the rest
local function wordsOn(color: Color3): Color3
	return if color.R * 0.3 + color.G * 0.59 + color.B * 0.11 > 0.58 then Kit.Color.ink else Kit.Color.text
end

--[[
	Flat button with a hairline edge and a thin lip. Its Text, BackgroundColor3 and Visible can be changed freely
	afterwards; the words turn dark on a light colour. Icon puts a picture before the text, Key a key cap at the end
	(Kit.prompt, so a controller sees its own button and a touch screen none).
]]
-- Shrinks a label's words to its width. The limit is in real pixels, so it has to follow the size of the holder.
function Kit.fit(label: TextLabel, holder: GuiObject, size: number)
	local limit = Kit.new("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 6, Parent = label })
	label.TextScaled = true
	local function follow()
		local height = holder.Size.Y.Offset
		if height > 0 and holder.AbsoluteSize.Y > 0 then
			limit.MaxTextSize = math.max(7, math.floor(size * holder.AbsoluteSize.Y / height + 0.5))
		end
	end
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(follow)
	follow()
end

function Kit.button(props: { [string]: any }, onClick: () -> ()): TextButton
	props.BackgroundColor3 = props.BackgroundColor3 or Kit.Color.accent
	local radius, textColor, fade = props.Radius or 9, props.TextColor3, props.TextTransparency or 0
	local height = if props.Size then props.Size.Y.Offset else 0
	local lip = if height > 0 then math.clamp(3 / height, 0.03, 0.1) else 0.06
	local icon, key = props.Icon, props.Key
	props.Radius, props.TextColor3, props.Icon, props.Key = nil, nil, nil, nil
	props.TextTransparency = 1 -- the label below shows it
	local button = Kit.new("TextButton", props, { Kit.corner(radius), Kit.shade(lip), Kit.edge() }) :: TextButton
	local size = button.TextSize
	local room = if key then height * 0.56 + 8 else 0
	local label = Kit.label({
		Name = "Label",
		Parent = button,
		Text = button.Text,
		TextSize = size,
		TextColor3 = textColor or wordsOn(button.BackgroundColor3),
		TextTransparency = fade,
		RichText = button.RichText,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -16 - room, 1 - lip, 0),
		ZIndex = 2,
	})
	Kit.fit(label, button, size)
	if icon then
		Kit.tag(label, icon, math.ceil(size * 1.25))
	end
	if key then
		Kit.prompt(button, key, math.floor(height * 0.56), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5 - lip / 2, 0) })
	end
	button:GetPropertyChangedSignal("Text"):Connect(function()
		label.Text = button.Text
	end)
	if not textColor then
		button:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
			label.TextColor3 = wordsOn(button.BackgroundColor3)
		end)
	end

	button.MouseEnter:Connect(function()
		if not Kit.touch then
			Kit.pop(button, nil, 1.02, 0.15)
		end
	end)
	button.MouseLeave:Connect(function()
		Kit.pop(button, nil, 1, 0.15)
	end)
	button.MouseButton1Down:Connect(function()
		Kit.pop(button, nil, 0.96, 0.08)
	end)
	button.MouseButton1Up:Connect(function()
		Kit.pop(button, nil, 1, 0.3)
	end)
	Kit.release(button)
	button.Activated:Connect(Kit.once(onClick))
	return button
end

function Kit.bar(props: { [string]: any }, color: Color3): (Frame, Frame)
	props.BackgroundColor3 = props.BackgroundColor3 or Kit.Color.line
	local fill = Kit.new("Frame", { Name = "Fill", BackgroundColor3 = color, Size = UDim2.fromScale(0, 1) }, { Kit.corner(6) })
	return Kit.new("Frame", props, { Kit.corner(6), Kit.edge(0.82), fill }), fill
end

-- A panel to put things on
function Kit.block(props: { [string]: any }, radius: number?): Frame
	props.BackgroundColor3 = props.BackgroundColor3 or Kit.Color.card
	return Kit.new("Frame", props, { Kit.corner(radius or 10), Kit.shade(), Kit.edge() })
end

-- The short amber bar in front of a heading
function Kit.marker(parent: Instance, x: number, y: number, height: number, color: Color3?): Frame
	return Kit.new("Frame", {
		Name = "Marker",
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(4, height),
		BackgroundColor3 = color or Kit.Color.amber,
		ZIndex = 4,
	}, { Kit.corner(2) })
end

-- Confetti from the middle of `parent`, for good news only
function Kit.burst(parent: GuiObject)
	local colors = { Kit.Color.bright, Kit.Color.amber, Kit.Color.text, Kit.Color.amber }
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
	props.ScrollBarThickness = 5
	props.ScrollBarImageColor3 = Kit.Color.amber
	props.CanvasSize = UDim2.new()
	props.AutomaticCanvasSize = Enum.AutomaticSize.Y
	props.ScrollingDirection = Enum.ScrollingDirection.Y
	return Kit.new("ScrollingFrame", props, {
		Kit.list(gap),
		Kit.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 8) }),
	})
end

return Kit
