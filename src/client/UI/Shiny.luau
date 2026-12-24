--!strict
--[[
	The look of the shop and the season pass: bright cards with sun rays and studs, round heavy lettering with a black line
	round it, stickers, ribbons and fat glossy buttons. Built on Plate, which the rest of the menus wear.

	The rays, the studs and the soft light are three small white pictures drawn here once and tinted for each card. A
	published game needs "Allow Mesh / Image APIs" for them, like the plates; without it the cards are plain colours.
]]
local AssetService = game:GetService("AssetService")

local Kit = require(script.Parent.Plate)
local C = Kit.Color

local Shiny = {}
Shiny.Font = Font.new("rbxasset://fonts/families/FredokaOne.json")
Shiny.Robux = utf8.char(0xE002) -- Roblox's own sign, part of every font

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.fromRGB(16, 12, 22)
Shiny.Black = BLACK
Shiny.Green = { Color3.fromRGB(174, 255, 64), Color3.fromRGB(38, 206, 38) }
Shiny.Pink = { Color3.fromRGB(255, 140, 214), Color3.fromRGB(236, 46, 150) }
Shiny.Blue = { Color3.fromRGB(118, 208, 255), Color3.fromRGB(30, 124, 246) }
Shiny.Gold = { Color3.fromRGB(255, 238, 110), Color3.fromRGB(255, 158, 20) }
Shiny.Grey = { Color3.fromRGB(150, 154, 170), Color3.fromRGB(94, 98, 114) }
export type Pair = { Color3 }

-- Pictures ---------------------------------------------------------------------------------------
local PAINT: { [string]: { side: number, at: (x: number, y: number) -> number } } = {
	-- x and y run from -1 to 1; the answer is how solid the white is there
	rays = {
		side = 256,
		at = function(x, y)
			local far = math.sqrt(x * x + y * y)
			local wave = math.sin(math.atan2(y, x) * 11)
			return math.clamp(wave * far * 24 + 0.5, 0, 1) * math.clamp(1.25 - far * 0.85, 0, 1)
		end,
	},
	glow = {
		side = 96,
		at = function(x, y)
			local inside = math.clamp(1 - math.sqrt(x * x + y * y), 0, 1)
			return inside * inside * (3 - 2 * inside)
		end,
	},
	studs = {
		side = 32,
		at = function(x, y)
			local edge = math.max(math.abs(x), math.abs(y))
			if edge > 0.56 then
				return 0
			end
			return if edge > 0.44 then (if x + y < 0 then 1 else 0.25) else 0.45
		end,
	},
}
local drawn: { [string]: { content: Content, image: any } | false } = {} -- a drawing lives as long as something holds on to it

local function draw(name: string): Content?
	if drawn[name] == nil then
		local paint = PAINT[name]
		local side = paint.side
		local ok, problem = pcall(function()
			local pixels = buffer.create(side * side * 4)
			for y = 0, side - 1 do
				for x = 0, side - 1 do
					local solid = paint.at((x + 0.5) / side * 2 - 1, (y + 0.5) / side * 2 - 1)
					buffer.writeu32(pixels, (y * side + x) * 4, 0xFFFFFF + math.floor(solid * 255 + 0.5) * 0x1000000)
				end
			end
			local image = AssetService:CreateEditableImage({ Size = Vector2.new(side, side) })
			assert(image, "no memory for the shop's pictures")
			image:WritePixelsBuffer(Vector2.zero, image.Size, pixels)
			drawn[name] = { content = Content.fromObject(image), image = image }
		end)
		if not ok then
			drawn[name] = false
			warn(`[Shiny] plain cards. In a published game, turn on "Allow Mesh / Image APIs". ({problem})`)
		end
	end
	local made = drawn[name]
	return if made then made.content else nil
end

-- "rays", "glow" or "studs", in one colour
function Shiny.art(parent: Instance, name: string, tint: Color3, transparency: number, props: { [string]: any }?): ImageLabel?
	local content = draw(name)
	if not content then
		return nil
	end
	local p: { [string]: any } = {
		Name = name,
		Parent = parent,
		BackgroundTransparency = 1,
		ImageContent = content,
		ImageColor3 = tint,
		ImageTransparency = transparency,
		Size = UDim2.fromScale(1, 1),
		ScaleType = if name == "studs" then Enum.ScaleType.Tile else Enum.ScaleType.Crop,
	}
	if name == "studs" then
		p.TileSize = UDim2.fromOffset(26, 26)
	end
	for key, value in props or {} do
		p[key] = value
	end
	return Kit.new("ImageLabel", p)
end

-- Lettering --------------------------------------------------------------------------------------
function Shiny.text(parent: Instance, words: string, x: number, y: number, w: number, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = {
		Parent = parent,
		Text = words,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, size + 6),
		TextSize = size,
		TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
	}
	local line = math.clamp(size / 9, 1.6, 4)
	for key, value in props or {} do
		if key == "Line" then
			line = value
		else
			p[key] = value
		end
	end
	local label = Kit.new("TextLabel", p) :: TextLabel
	label.FontFace = Shiny.Font
	if line > 0 then
		Kit.outline(label, line).Color = BLACK
	end
	return label
end

function Shiny.blend(colors: Pair, rotation: number?): UIGradient
	local keys = {}
	for i, color in colors do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color)
	end
	return Kit.new("UIGradient", { Rotation = rotation or 90, Color = ColorSequence.new(keys) })
end

Shiny.Rainbow = {
	Color3.fromRGB(255, 84, 70),
	Color3.fromRGB(255, 176, 40),
	Color3.fromRGB(120, 224, 70),
	Color3.fromRGB(70, 180, 255),
	Color3.fromRGB(206, 96, 255),
}

-- Big slanted "x2" over the corner of a picture
function Shiny.sticker(parent: Instance, words: string, x: number, y: number, size: number, colors: Pair?): TextLabel
	local label = Shiny.text(parent, words, x, y, 150, size, {
		Name = "Sticker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextXAlignment = Enum.TextXAlignment.Center,
		Rotation = -7,
		ZIndex = 7,
		Line = 4,
	})
	Shiny.blend(colors or Shiny.Gold).Parent = label
	return label
end

-- A short label on a coloured pill, such as BEST VALUE
function Shiny.ribbon(parent: Instance, words: string, colors: Pair, props: { [string]: any }): Frame
	props.Name = props.Name or "Ribbon"
	props.Parent = parent
	props.BackgroundColor3 = WHITE
	props.ZIndex = props.ZIndex or 6
	local pill = Kit.new("Frame", props, { Kit.corner(10), Kit.stroke(BLACK, 3), Shiny.blend(colors, if #colors > 2 then 0 else 90) })
	Shiny.text(pill, words, 0, 0, 0, math.floor(pill.Size.Y.Offset * 0.62), {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = pill.ZIndex + 1,
	})
	return pill
end

-- A light streak across something, always the same way
local function sheen(parent: Instance, corner: number, z: number)
	Kit.new("Frame", { Name = "Sheen", Parent = parent, Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, ZIndex = z }, {
		Kit.corner(corner),
		Kit.new("UIGradient", {
			Rotation = 24,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.56, 1),
				NumberSequenceKeypoint.new(0.565, 0.88),
				NumberSequenceKeypoint.new(0.68, 0.88),
				NumberSequenceKeypoint.new(0.685, 1),
				NumberSequenceKeypoint.new(0.71, 1),
				NumberSequenceKeypoint.new(0.715, 0.9),
				NumberSequenceKeypoint.new(0.75, 0.9),
				NumberSequenceKeypoint.new(0.755, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
end
Shiny.sheen = sheen

-- Cards ------------------------------------------------------------------------------------------
-- rim: colours of the line just inside the edge; art: a function that paints the back instead of the rays
type Look = { rim: Pair?, rays: Color3?, plain: boolean?, corner: number?, art: ((Frame) -> ())? }
function Shiny.card(props: { [string]: any }, colors: Pair, look: Look?): Frame
	local o: Look = look or {}
	local round = o.corner or 16
	props.BackgroundColor3 = WHITE
	local f = Kit.new("Frame", props, { Kit.corner(round), Kit.stroke(BLACK, 3), Shiny.blend(colors) }) :: Frame
	if o.art then
		o.art(f)
	elseif not o.plain then
		local rays = Shiny.art(f, "rays", o.rays or WHITE, 0.82, { ZIndex = 1 })
		if rays then
			Kit.corner(round).Parent = rays
		end
		local studs = Shiny.art(f, "studs", WHITE, 0.93, { ZIndex = 1 })
		if studs then
			Kit.corner(round).Parent = studs
		end
	end
	sheen(f, round, 1)
	local rim = Kit.stroke(WHITE, 2, if o.rim then 0 else 0.62)
	Shiny.blend(o.rim or { WHITE, WHITE }, 0).Parent = rim
	Kit.new("Frame", {
		Name = "Rim",
		Parent = f,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -6),
		ZIndex = 2,
	}, { Kit.corner(round - 3), rim })
	return f
end

-- A fat glossy button. `icon` is any icon name, put before the words
function Shiny.button(props: { [string]: any }, words: string, colors: Pair, size: number, onClick: () -> (), icon: string?): TextButton
	props.BackgroundColor3 = WHITE
	props.ZIndex = props.ZIndex or 6
	local z = props.ZIndex
	local button = Kit.new("TextButton", props, {
		Kit.corner(12),
		Kit.stroke(BLACK, 3),
		Kit.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, colors[1]),
				ColorSequenceKeypoint.new(0.84, colors[2]),
				ColorSequenceKeypoint.new(0.85, colors[2]:Lerp(BLACK, 0.34)),
				ColorSequenceKeypoint.new(1, colors[2]:Lerp(BLACK, 0.34)),
			}),
		}),
	}) :: TextButton
	-- the light on the upper half, and a thin bright line just inside the edge
	Kit.new("Frame", {
		Name = "Gloss",
		Parent = button,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.74,
		Position = UDim2.fromOffset(5, 4),
		Size = UDim2.new(1, -10, 0.36, 0),
		ZIndex = z,
	}, { Kit.corner(8) })
	local label = Shiny.text(button, words, 8, 0, 0, size, {
		Name = "Label",
		Size = UDim2.new(1, -16, 0.9, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = z + 1,
		Line = math.clamp(size / 8, 2, 3.5),
	})
	Kit.fit(label, button, size)
	if icon then
		Kit.tag(label, icon, math.ceil(size * 1.15))
	end
	Kit.press(button, onClick)
	return button
end

-- The name of a part of the shop on a pill, with a line fading away at both sides
function Shiny.heading(parent: Instance, name: string, words: string, order: number, width: number): Frame
	local row = Kit.new("Frame", { Name = name, Parent = parent, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(width, 46) })
	for side = 0, 1 do
		Kit.new("Frame", {
			Parent = row,
			AnchorPoint = Vector2.new(side, 0.5),
			Position = UDim2.new(side, 0, 0, 24),
			Size = UDim2.new(0.5, -170, 0, 3),
			BackgroundColor3 = Color3.fromRGB(150, 170, 210),
		}, { Kit.new("UIGradient", { Rotation = side * 180, Transparency = NumberSequence.new(1, 0.2) }) })
	end
	local pill = Kit.new("Frame", {
		Parent = row,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 5),
		Size = UDim2.fromOffset(310, 38),
		BackgroundColor3 = WHITE,
	}, { Kit.corner(17), Kit.stroke(BLACK, 3), Shiny.blend({ Color3.fromRGB(84, 100, 142), Color3.fromRGB(44, 54, 84) }) })
	sheen(pill, 17, 1)
	Shiny.text(pill, words, 0, 0, 0, 24, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
	return row
end

-- A coloured band behind the title of a window
function Shiny.band(frame: Frame, colors: Pair, height: number): Frame
	local clip = Kit.new("Frame", {
		Name = "Band",
		Parent = frame,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 0, height - 4),
		ZIndex = 1,
	})
	-- taller than what shows, so only the cut corner at the top is seen
	local back = Kit.new("Frame", { Parent = clip, BackgroundColor3 = colors[1], Size = UDim2.new(1, 0, 0, height + 40) })
	Kit.skin(back, { bare = true, cut = 20, rim = colors[1] })
	Kit.new("Frame", {
		Parent = clip,
		BackgroundColor3 = colors[2],
		Position = UDim2.fromOffset(22, 0),
		Size = UDim2.new(1, -22, 1, 0),
	}, { Kit.new("UIGradient", { Transparency = NumberSequence.new(1, 0) }) })
	Shiny.art(clip, "studs", WHITE, 0.92, { Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -22, 1, 0) })
	sheen(clip, 0, 1)
	return clip
end

Shiny.Color = C
return Shiny
