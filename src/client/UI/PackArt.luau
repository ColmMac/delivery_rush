--!strict
--[[
	The bright cartoon backgrounds behind the packs in the shop: sun rays over a rainbow, and a storm with two bolts. The rays
	come from behind the big car, which stands on the right of one and on the left of the other.

	Drawn here once per theme. A published game needs "Allow Mesh / Image APIs" for that, like the plates; without it the
	pack keeps the plain colour it is given.
]]
local AssetService = game:GetService("AssetService")

local PackArt = {}
local W, H = 740, 172
local MIDDLE = { Rainbow = Vector2.new(W * 0.76, H * 0.5), Thunder = Vector2.new(W * 0.24, H * 0.5) }

type Theme = "Rainbow" | "Thunder"
type Picture = { content: Content, image: any } -- the drawing lives as long as something holds on to it
local made: { [string]: Picture } = {}

-- Corners of the two bolts, from the top down
local BOLTS = {
	{ Vector2.new(372, -6), Vector2.new(346, 48), Vector2.new(374, 56), Vector2.new(334, 114), Vector2.new(358, 120), Vector2.new(322, 180) },
	{ Vector2.new(706, -6), Vector2.new(724, 50), Vector2.new(698, 60), Vector2.new(728, 116), Vector2.new(704, 124), Vector2.new(736, 180) },
}

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function fromLine(p: Vector2, a: Vector2, b: Vector2): number
	local way = b - a
	return (p - a - way * math.clamp((p - a):Dot(way) / way:Dot(way), 0, 1)).Magnitude
end

local function rainbow(at: Vector2, ray: number, away: number): Color3
	local hue = (at.X / W * 0.78 + at.Y / H * 0.2 + 0.96) % 1
	local base = Color3.fromHSV(hue, 0.82 - ray * 0.2, 0.86 + ray * 0.14)
	return base:Lerp(Color3.new(1, 1, 1), 0.45 * (1 - smooth(0, 150, away)))
end

local function thunder(at: Vector2, ray: number, away: number): Color3
	local base = Color3.fromRGB(28, 24, 92):Lerp(Color3.fromRGB(22, 104, 232), smooth(0, 1, at.Y / H))
	base = base:Lerp(Color3.fromRGB(96, 214, 255), ray * 0.32 + 0.4 * (1 - smooth(0, 170, away)))
	local near = 1e9
	if (at.X > 290 and at.X < 408) or at.X > W - 78 then
		for _, bolt in BOLTS do
			for i = 1, #bolt - 1 do
				near = math.min(near, fromLine(at, bolt[i], bolt[i + 1]))
			end
		end
	end
	base = base:Lerp(Color3.fromRGB(150, 235, 255), 0.6 * (1 - smooth(5, 30, near)))
	base = base:Lerp(Color3.fromRGB(14, 16, 48), 1 - smooth(6.5, 8, near)) -- a dark outline, like a sticker
	return base:Lerp(Color3.fromRGB(255, 232, 92), 1 - smooth(3.8, 5.2, near))
end

local function draw(theme: Theme): Picture
	local pixels = buffer.create(W * H * 4)
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local at = Vector2.new(x + 0.5, y + 0.5)
			local out = at - MIDDLE[theme]
			local wave = math.sin(math.atan2(out.Y, out.X) * 12)
			local ray = math.clamp(wave * out.Magnitude / 14 + 0.5, 0, 1)
			local color = if theme == "Rainbow" then rainbow(at, ray, out.Magnitude) else thunder(at, ray, out.Magnitude)
			local spot = (y * W + x) * 4
			buffer.writeu8(pixels, spot, math.floor(color.R * 255 + 0.5))
			buffer.writeu8(pixels, spot + 1, math.floor(color.G * 255 + 0.5))
			buffer.writeu8(pixels, spot + 2, math.floor(color.B * 255 + 0.5))
			buffer.writeu8(pixels, spot + 3, 255)
		end
		if y % 10 == 9 then
			task.wait() -- spread over a few frames
		end
	end
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(W, H) })
	assert(image, "no memory for the pack picture")
	image:WritePixelsBuffer(Vector2.zero, image.Size, pixels)
	return { content = Content.fromObject(image), image = image }
end

local waiting: { [string]: { ImageLabel } } = {}

-- Fills `parent` with the picture. The first time it appears a moment later
function PackArt.fill(parent: Instance, theme: Theme, round: number)
	local label = Instance.new("ImageLabel")
	label.Name = "Art"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.ScaleType = Enum.ScaleType.Crop
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, round)
	corner.Parent = label
	label.Parent = parent
	if made[theme] then
		label.ImageContent = made[theme].content
	elseif waiting[theme] then
		table.insert(waiting[theme], label)
	else
		waiting[theme] = { label }
		task.spawn(function()
			local ok, picture = pcall(draw, theme)
			if ok then
				made[theme] = picture
				for _, each in waiting[theme] do
					each.ImageContent = picture.content
				end
			end
			table.clear(waiting[theme])
		end)
	end
end

return PackArt
