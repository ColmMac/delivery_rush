--!strict
-- Theme and small building blocks shared by every screen.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Audio = require(script.Parent.Parent.Audio)

local Kit = {}

Kit.Color = {
	bg = Color3.fromRGB(17, 21, 30),
	card = Color3.fromRGB(28, 34, 46),
	raised = Color3.fromRGB(41, 49, 65),
	line = Color3.fromRGB(56, 66, 86),
	text = Color3.fromRGB(244, 247, 251),
	muted = Color3.fromRGB(156, 167, 186),
	accent = Color3.fromRGB(25, 195, 125),
	accentDark = Color3.fromRGB(16, 74, 56),
	ink = Color3.fromRGB(9, 32, 24),
	amber = Color3.fromRGB(247, 190, 72),
	red = Color3.fromRGB(235, 87, 80),
	blue = Color3.fromRGB(74, 158, 240),
}
Kit.Bold = Enum.Font.GothamBold
Kit.Black = Enum.Font.GothamBlack
Kit.Medium = Enum.Font.GothamMedium

Kit.touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

-- Which kind of controls to name in hints right now: "keys", "pad" or "touch"
function Kit.device(): string
	if Kit.touch then
		return "touch"
	end
	local last = UserInputService:GetLastInputType()
	return if last == Enum.UserInputType.Gamepad1 then "pad" else "keys"
end

-- One ScreenGui per layer so popups can sit above the HUD
function Kit.screen(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = order
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

function Kit.new(class: string, props: { [string]: any }, children: { any }?): any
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

function Kit.corner(radius: number): any
	return Kit.new("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Kit.stroke(color: Color3, thickness: number?, transparency: number?): any
	return Kit.new("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Kit.padding(x: number, y: number): any
	return Kit.new("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	})
end

function Kit.list(gap: number, horizontal: boolean?, align: Enum.HorizontalAlignment?): any
	return Kit.new("UIListLayout", {
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
	})
end

function Kit.label(props: { [string]: any }): any
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return Kit.new("TextLabel", props)
end

-- What the screen leaves free. Roblox's own buttons cover the top left corner, `bar` pixels deep.
export type View = {
	width: number,
	height: number,
	bar: number, -- first pixel below Roblox's buttons
	centre: number, -- top of the cards in the middle, which fit beside the buttons on all but narrow screens
}

-- Panels scale with the viewport so the same layout works on phones and monitors
-- `fit` is a panel's full height: tall panels shrink further rather than run off a short screen.
local scaled: { { scale: UIScale, fit: number? } } = {}
local resized: { (number, View) -> () } = {}
local function factor(fit: number?): number
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	-- phones are held close but text still needs a readable size, so they shrink less than a small window does
	local f = if Kit.touch then math.clamp(math.min(size.X / 1000, size.Y / 520), 0.72, 1.25) else math.clamp(math.min(size.X / 1180, size.Y / 700), 0.55, 1.25)
	return if fit then math.min(f, (size.Y - 20) / fit) else f
end

function Kit.scale(fit: number?): any
	local s = Kit.new("UIScale", { Scale = factor(fit) })
	table.insert(scaled, { scale = s, fit = fit })
	return s
end

local CARD = 410 -- the widest card in the middle
local function view(f: number): View
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local free = GuiService.TopbarInset
	local bar = math.max(GuiService:GetGuiInset().Y, free.Height)
	return {
		width = size.X,
		height = size.Y,
		bar = bar,
		centre = if size.X / 2 - CARD / 2 * f - 8 >= free.Min.X then 12 else bar + 6,
	}
end

-- Calls back with the current factor and free space, now and whenever either changes.
-- Roblox reports its top bar a moment after the game starts, so nothing may read it only once.
function Kit.onResize(callback: (number, View) -> ())
	table.insert(resized, callback)
	local f = factor()
	callback(f, view(f))
end

function Kit.watchViewport()
	local function apply()
		for _, entry in scaled do
			entry.scale.Scale = factor(entry.fit)
		end
		local f = factor()
		local free = view(f)
		for _, callback in resized do
			callback(f, free)
		end
	end
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(apply)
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

function Kit.tween(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local tween = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal)
	tween:Play()
	return tween
end

-- Button with press feedback. Returns the button; its text can be changed freely.
function Kit.button(props: { [string]: any }, onClick: () -> ()): TextButton
	local color = props.BackgroundColor3 or Kit.Color.accent
	props.BackgroundColor3 = color
	props.TextColor3 = props.TextColor3 or (if color == Kit.Color.accent or color == Kit.Color.amber then Kit.Color.ink else Kit.Color.text)
	local radius = props.Radius or 10
	props.Radius = nil
	local button = Kit.new("TextButton", props, { Kit.corner(radius) }) :: TextButton
	button.MouseEnter:Connect(function()
		Kit.tween(button, 0.12, { BackgroundTransparency = 0.14 })
	end)
	button.MouseLeave:Connect(function()
		Kit.tween(button, 0.18, { BackgroundTransparency = 0 })
	end)
	local busy = false
	button.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		Audio.play("Click")
		button.BackgroundTransparency = 0.35
		Kit.tween(button, 0.25, { BackgroundTransparency = 0 })
		onClick()
		busy = false
	end)
	return button
end

function Kit.bar(props: { [string]: any }, color: Color3): (Frame, Frame)
	props.BackgroundColor3 = props.BackgroundColor3 or Kit.Color.raised
	local fill = Kit.new("Frame", { Name = "Fill", BackgroundColor3 = color, Size = UDim2.fromScale(0, 1) }, { Kit.corner(6) })
	return Kit.new("Frame", props, { Kit.corner(6), fill }), fill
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
	props.ScrollBarThickness = 3
	props.ScrollBarImageColor3 = Kit.Color.line
	props.CanvasSize = UDim2.new()
	props.AutomaticCanvasSize = Enum.AutomaticSize.Y
	props.ScrollingDirection = Enum.ScrollingDirection.Y
	return Kit.new("ScrollingFrame", props, { Kit.list(gap), Kit.new("UIPadding", { PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 8) }) })
end

return Kit
