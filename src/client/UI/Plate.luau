--!strict
--[[
	The race look: near-black plates with two cut corners, a bright rim and a black outer line, heavy slanted lettering
	with a dark outline, and coloured pictures. Every screen but the garage is made of these.

	It answers to the same names as Kit, so a screen changes its look by requiring this instead. Anything not
	redefined here (layout, tweens, icons, scaling) comes straight from Kit.

	The cut corners are two tiny pictures drawn here once and stretched as 9-slices. A published game needs "Allow Mesh /
	Image APIs" for that, like the icons; without it plates fall back to plain rounded panels.
]]
local AssetService = game:GetService("AssetService")

local Kit = require(script.Parent.Kit)
local Prompts = require(script.Parent.Prompts)

local Plate = setmetatable({}, { __index = Kit }) :: any

Plate.Color = setmetatable({
	bg = Color3.fromRGB(26, 27, 32),
	card = Color3.fromRGB(43, 45, 54),
	raised = Color3.fromRGB(84, 88, 100), -- quiet or unavailable buttons
	line = Color3.fromRGB(13, 14, 17), -- empty part of bars, slots
	edge = Color3.fromRGB(92, 96, 108), -- rim of a quiet plate
	text = Color3.fromRGB(250, 250, 252),
	muted = Color3.fromRGB(170, 174, 186),
	accent = Color3.fromRGB(74, 196, 84), -- go
	accentDark = Color3.fromRGB(35, 84, 50),
	bright = Color3.fromRGB(112, 230, 122),
	cash = Color3.fromRGB(112, 230, 122),
	amber = Color3.fromRGB(255, 200, 58), -- best, special, rewards
	orange = Color3.fromRGB(255, 134, 30), -- the house colour: rims, chosen things, main buttons
	red = Color3.fromRGB(222, 56, 58),
	blue = Color3.fromRGB(72, 132, 246),
	purple = Color3.fromRGB(176, 108, 255),
	night = Color3.fromRGB(18, 19, 23),
	slate = Color3.fromRGB(58, 61, 72),
	black = Color3.fromRGB(6, 6, 8),
}, { __index = Kit.Color }) :: any
local C = Plate.Color
Plate.Glass = 0.06

-- Lettering --------------------------------------------------------------------------------------
local FAMILY = "rbxasset://fonts/families/Montserrat.json"
local ITALIC = Enum.FontStyle.Italic
Plate.Heavy = Font.new(FAMILY, Enum.FontWeight.Heavy, ITALIC)
Plate.Strong = Font.new(FAMILY, Enum.FontWeight.ExtraBold, ITALIC)
Plate.Quiet = Font.new(FAMILY, Enum.FontWeight.Bold, ITALIC)
local RATIO = 0.84 -- this lettering is wider than Kit's, so the same TextSize comes out the same length

local function face(font: any, color: Color3?): Font
	return if font == Kit.Black then Plate.Heavy elseif font == Kit.Medium or color == C.muted then Plate.Quiet else Plate.Strong
end

-- A dark line round the letters
function Plate.outline(label: Instance, thickness: number?): UIStroke
	local line = Kit.outline(label, thickness or 2)
	line.Color, line.Transparency, line.LineJoinMode = C.black, 0, Enum.LineJoinMode.Round
	return line
end

-- Outline = true for words straight over the game or on a bright plate
function Plate.label(props: { [string]: any }): TextLabel
	props = table.clone(props)
	local font, outlined = props.Font, props.Outline
	props.Font, props.Outline = nil, nil
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextSize = (props.TextSize or 14) * RATIO
	local label = Kit.new("TextLabel", props)
	label.FontFace = face(font, props.TextColor3)
	label.TextColor3 = props.TextColor3 or C.text
	if outlined then
		Plate.outline(label, if type(outlined) == "number" then outlined else math.clamp(label.TextSize / 11, 1.2, 3))
	end
	return label
end

-- Plates -----------------------------------------------------------------------------------------
local SIDE, CUT, RIM = 128, 36, 5 -- pixels in the drawn pictures; both top left and bottom right are cut
local shape: { fill: Content, rim: Content, keep: { any } }? = nil
local plain = false -- the pictures could not be made

local function draw(rim: number?): (Content, any)
	local pixels = buffer.create(SIDE * SIDE * 4)
	for y = 0, SIDE - 1 do
		for x = 0, SIDE - 1 do
			local px, py = x + 0.5, y + 0.5
			local inside = math.min(px, py, SIDE - px, SIDE - py, (px + py - CUT) / math.sqrt(2), (2 * SIDE - px - py - CUT) / math.sqrt(2))
			local alpha = math.clamp(inside, 0, 1)
			if rim then
				alpha = math.min(alpha, math.clamp(rim - inside + 0.5, 0, 1))
			end
			buffer.writeu32(pixels, (y * SIDE + x) * 4, 0xFFFFFF + math.floor(alpha * 255 + 0.5) * 0x1000000)
		end
	end
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(SIDE, SIDE) })
	assert(image, "no memory for the plates")
	image:WritePixelsBuffer(Vector2.zero, image.Size, pixels)
	return Content.fromObject(image), image
end

local function shapes()
	if not shape and not plain then
		local ok, problem = pcall(function()
			local fill, a = draw()
			local rim, b = draw(RIM)
			shape = { fill = fill, rim = rim, keep = { a, b } }
		end)
		if not ok then
			plain = true
			warn(`[Plate] plain panels instead of cut ones. In a published game, turn on "Allow Mesh / Image APIs". ({problem})`)
		end
	end
	return shape
end

local function bright(color: Color3): boolean
	return math.max(color.R, color.G, color.B) > 0.5
end

local function rimFor(color: Color3): Color3
	return if bright(color) then color:Lerp(Color3.new(1, 1, 1), 0.38) else C.edge
end

type Skin = { rim: any, fill: any, fixed: boolean }
local skins: { [Instance]: Skin } = setmetatable({}, { __mode = "k" }) :: any
type Look = {
	rim: Color3?, -- a colour of its own instead of one that goes with the plate
	cut: number?, -- size of the cut corners
	bare: boolean?, -- no black outer line
}

--[[
	Dresses a Frame or button as a plate in its own BackgroundColor3, which can be changed freely afterwards.
	Not for something that holds a UIListLayout: that would lay out the plate's own pictures as well.
]]
function Plate.skin(object: any, look: Look?)
	local o: Look = look or {}
	local color = object.BackgroundColor3
	local seen = object.BackgroundTransparency
	local pictures = shapes()
	if not pictures then
		Kit.corner(8).Parent = object
		local line = Kit.stroke(o.rim or rimFor(color), 2)
		line.Parent = object
		skins[object] = { rim = line, fill = object, fixed = o.rim ~= nil }
	else
		local cut = o.cut or math.clamp((if object.Size.Y.Offset > 0 then object.Size.Y.Offset else 200) * 0.24, 7, 22)
		local grow = if o.bare then 0 else math.clamp(cut / 6, 2, 3)
		object.BackgroundTransparency = 1
		local function layer(name: string, content: Content, tint: Color3, out: number, z: number): any
			return Kit.new("ImageLabel", {
				Name = name,
				Parent = object,
				BackgroundTransparency = 1,
				ImageContent = content,
				ImageColor3 = tint,
				ImageTransparency = seen,
				ScaleType = Enum.ScaleType.Slice,
				SliceCenter = Rect.new(CUT + 6, CUT + 6, SIDE - CUT - 6, SIDE - CUT - 6),
				SliceScale = cut / CUT,
				Position = UDim2.fromOffset(-out, -out),
				Size = UDim2.new(1, out * 2, 1, out * 2),
				ZIndex = z,
			})
		end
		if not o.bare then
			layer("PlateBack", pictures.fill, C.black, grow, -3)
		end
		local fill = layer("PlateFill", pictures.fill, color, 0, -2)
		Kit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 196, 200)), Parent = fill })
		skins[object] = { rim = layer("PlateRim", pictures.rim, o.rim or rimFor(color), 0, -1), fill = fill, fixed = o.rim ~= nil }
		(skins[object].rim :: ImageLabel).ImageTransparency = 0
	end
	object:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		local skin = skins[object]
		if skin.fill ~= object then
			skin.fill.ImageColor3 = object.BackgroundColor3
		end
		if not skin.fixed then
			Plate.rim(object, rimFor(object.BackgroundColor3))
		end
	end)
	return object
end

-- Recolours the rim of a plate
function Plate.rim(object: Instance, color: Color3)
	local rim = skins[object] and skins[object].rim
	if rim then
		rim[if rim:IsA("UIStroke") then "Color" else "ImageColor3"] = color
	end
end

function Plate.block(props: { [string]: any }, look: any): Frame
	props.BackgroundColor3 = props.BackgroundColor3 or C.card
	return Plate.skin(Kit.new("Frame", props), if type(look) == "table" then look else nil)
end

-- A small bright tab with dark words, such as EASY or JACKPOT
function Plate.badge(props: { [string]: any }, color: Color3, size: number?): Frame
	local words = props.Text
	props.Text = nil
	props.BackgroundColor3 = color
	local tab = Plate.block(props, { cut = 6 })
	Plate.label({
		Parent = tab,
		Name = "Words",
		Text = words,
		Size = UDim2.fromScale(1, 1),
		TextSize = size or 16,
		TextColor3 = C.black,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
	})
	return tab
end

-- A key cap: white on black with a white line round it
function Plate.key(parent: Instance, text: string, size: number, props: { [string]: any }?): Frame
	local cap = Kit.new("Frame", {
		Name = "Key",
		Parent = parent,
		Size = UDim2.fromOffset(math.max(size, 12 + #text * size * 0.5), size),
		BackgroundColor3 = C.black,
		ZIndex = 5,
	}, { Kit.corner(math.ceil(size * 0.3)), Kit.stroke(C.text, 1.5, 0.15) })
	Plate.label({
		Parent = cap,
		Text = text:upper(),
		TextSize = size * 0.74,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 6,
	})
	for name, value in props or {} do
		cap[name] = value
	end
	return cap
end

-- The same for a key the player should press now: it turns into the controller's button for it, and is gone on a touch screen
function Plate.prompt(parent: Instance, key: string, size: number, props: { [string]: any }?, pad: string?): Frame
	local cap = Plate.key(parent, key, size, props)
	local label = cap:FindFirstChildOfClass("TextLabel") :: TextLabel
	Prompts.follow(cap, key, function(words)
		label.Text = words:upper()
		cap.Size = UDim2.fromOffset(math.max(size, 12 + #words * size * 0.5), size)
	end, pad)
	return cap
end

-- Hover, press and click feel, shared by every kind of button here
function Plate.press(button: any, onClick: () -> ())
	button.MouseEnter:Connect(function()
		if not Kit.touch then
			Kit.pop(button, nil, 1.035, 0.15)
		end
	end)
	button.MouseLeave:Connect(function()
		Kit.pop(button, nil, 1, 0.15)
	end)
	button.MouseButton1Down:Connect(function()
		Kit.pop(button, nil, 0.94, 0.08)
	end)
	button.MouseButton1Up:Connect(function()
		Kit.pop(button, nil, 1, 0.3)
	end)
	Kit.release(button)
	button.Activated:Connect(Kit.once(onClick))
end

--[[
	A plate to press. Text, BackgroundColor3 and Visible can be changed freely afterwards; words are set in capitals.
	Icon puts a picture before the words, Key a key cap on the corner (Plate.prompt).
]]
function Plate.button(props: { [string]: any }, onClick: () -> ()): TextButton
	props = table.clone(props)
	props.BackgroundColor3 = props.BackgroundColor3 or C.accent
	local textColor, look = props.TextColor3, { rim = props.Rim, cut = props.Cut }
	local icon, key, size = props.Icon, props.Key, props.TextSize or 18
	props.Radius, props.TextColor3, props.Icon, props.Key, props.Rim, props.Cut, props.Font = nil, nil, nil, nil, nil, nil, nil
	props.TextTransparency = 1 -- the label below shows it
	local button = Kit.new("TextButton", props) :: TextButton
	Plate.skin(button, look)
	local label = Plate.label({
		Name = "Label",
		Parent = button,
		Text = button.Text:upper(),
		TextSize = size,
		Font = Kit.Black,
		TextColor3 = textColor or C.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(9, 0),
		Size = UDim2.new(1, -18, 1, 0),
		ZIndex = 2,
		Outline = math.clamp(size / 11, 1.2, 3),
	})
	Kit.fit(label, button, size * RATIO)
	if icon then
		Kit.tag(label, icon, math.ceil(size * 1.4))
	end
	if key then
		local cap = math.clamp(math.floor(button.Size.Y.Offset * 0.5), 18, 26)
		Plate.prompt(button, key, cap, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(6, 4) })
	end
	button:GetPropertyChangedSignal("Text"):Connect(function()
		label.Text = button.Text:upper()
	end)
	Plate.press(button, onClick)
	return button
end

function Plate.bar(props: { [string]: any }, color: Color3): (Frame, Frame)
	props.BackgroundColor3 = props.BackgroundColor3 or C.line
	local fill = Kit.new("Frame", { Name = "Fill", BackgroundColor3 = color, Size = UDim2.fromScale(0, 1) }, {
		Kit.corner(12),
		Kit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 205)) }),
	})
	return Kit.new("Frame", props, { Kit.corner(12), Kit.stroke(C.edge, 1.5), fill }), fill
end

-- The red X
function Plate.close(props: { [string]: any }, onClick: () -> ()): TextButton
	props.Name, props.BackgroundColor3, props.Text = "Close", C.red, "X"
	props.TextSize = props.Size.Y.Offset * 0.72
	return Plate.button(props, onClick)
end

-- Darkens the game behind a panel and keeps clicks off it
function Plate.shade(gui: ScreenGui, transparency: number?): TextButton
	return Kit.new("TextButton", {
		Name = "Shade",
		Parent = gui,
		Position = UDim2.fromOffset(-Kit.Bleed, 0),
		Size = UDim2.new(1, Kit.Bleed * 2, 1, 0),
		BackgroundColor3 = Color3.fromRGB(8, 10, 14),
		BackgroundTransparency = transparency or 0.4,
		Selectable = false,
		ZIndex = 0,
	})
end

-- The top of a panel: picture, name, orange line and the X
function Plate.header(panel: Frame, icon: string, words: string, height: number, onClose: () -> ()): (TextLabel, ImageLabel)
	local side = math.floor(height * 0.72)
	local picture = Kit.icon(panel, icon, 24, (height - side) / 2, side, { ZIndex = 3 })
	local title = Plate.label({
		Name = "Title",
		Parent = panel,
		Text = words:upper(),
		Position = UDim2.fromOffset(24 + side + 20, 0),
		Size = UDim2.new(1, -side - 150, 0, height),
		TextSize = height * 0.62,
		Font = Kit.Black,
		Outline = 2.5,
		ZIndex = 3,
	})
	Kit.new("Frame", {
		Name = "Line",
		Parent = panel,
		Position = UDim2.fromOffset(1, height),
		Size = UDim2.new(1, -2, 0, 4),
		BackgroundColor3 = C.orange,
		ZIndex = 2,
	})
	local x = math.floor(height * 0.74)
	Plate.close({
		Parent = panel,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, (height - x) / 2),
		Size = UDim2.fromOffset(x + 2, x),
		ZIndex = 6,
	}, onClose)
	return title, picture
end

export type Window = { frame: Frame, body: Frame, title: TextLabel, icon: ImageLabel, open: () -> (), close: () -> () }

-- A big centred window with a header and room for a page
function Plate.window(gui: ScreenGui, name: string, onClose: () -> ()): Window
	local shade = Plate.shade(gui)
	shade.Visible = false
	local frame = Kit.new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Kit.Window.X, Kit.Window.Y),
		BackgroundColor3 = C.bg,
		Visible = false,
		Active = true,
		Parent = gui,
	}, { Kit.windowScale() })
	Plate.skin(frame, { rim = C.orange })
	local title, picture = Plate.header(frame, "box", name, 64, onClose)
	local body = Kit.new("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(26, 82),
		Size = UDim2.new(1, -42, 1, -98),
		Parent = frame,
	})
	return {
		frame = frame,
		body = body,
		title = title,
		icon = picture,
		open = function()
			if not frame.Visible then
				frame.Visible, shade.Visible = true, true
				shade.BackgroundTransparency = 1
				Kit.tween(shade, 0.25, { BackgroundTransparency = 0.4 })
				Kit.pop(frame, 0.9, 1, 0.3)
			end
		end,
		close = function()
			frame.Visible, shade.Visible = false, false
		end,
	}
end

function Plate.scroller(props: { [string]: any }, gap: number): ScrollingFrame
	local list = Kit.scroller(props, gap)
	list.ScrollBarImageColor3 = C.orange
	return list
end

return Plate
