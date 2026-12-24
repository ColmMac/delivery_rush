--!strict
--[[
	The settings cog: an open white outline with eight teeth and a ring in the middle, and a dark line round it so it shows
	against any sky. Drawn here because neither icon sheet has one. Like the plates, it needs "Allow Mesh / Image APIs" in a
	published game; without that a plain symbol takes its place.
]]
local AssetService = game:GetService("AssetService")

local Cog = {}

-- Half of one tooth, from its middle to the middle of the gap beside it. x points outwards, and 1000 is about the radius.
local TIP, TIP_HALF = 926, 189
local OUTLINE = { Vector2.new(TIP, 0), Vector2.new(TIP, TIP_HALF), Vector2.new(653, 236), Vector2.new(641, 266) }
local LINE, HUB, DARK = 125, 343, 75 -- thickness of the white line, outside of the ring, thickness of the dark edge
local REACH = 1040 -- from the middle of the picture to its side
local TOOTH = math.pi / 4

-- How far a point is inside the cog's outline; below 0 is outside
local function depth(x: number, y: number): number
	local angle = math.atan2(y, x)
	angle = math.abs((angle + TOOTH / 2) % TOOTH - TOOTH / 2) -- every half tooth is the same
	local radius = math.sqrt(x * x + y * y)
	local p = Vector2.new(math.cos(angle), math.sin(angle)) * radius
	local nearest, edge = math.huge, 0 -- edge: how far out the outline is, level with the point
	for i = 1, #OUTLINE - 1 do
		local a, b = OUTLINE[i], OUTLINE[i + 1]
		local along = b - a
		local t = math.clamp((p - a):Dot(along) / along:Dot(along), 0, 1)
		nearest = math.min(nearest, (p - a - along * t).Magnitude)
		if p.Y >= a.Y and p.Y <= b.Y then
			edge = a.X + along.X * (p.Y - a.Y) / along.Y
		end
	end
	return if p.X < edge then nearest else -nearest
end

-- The picture, `side` pixels square
function Cog.pixels(side: number): buffer
	local pixels = buffer.create(side * side * 4)
	local step = 2 * REACH / side
	for row = 0, side - 1 do
		for column = 0, side - 1 do
			local x, y = (column + 0.5) * step - REACH, (row + 0.5) * step - REACH
			-- the picture has a gap at the top, so turn it by half a tooth
			local turn = TOOTH / 2
			local tx, ty = x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn)
			local rim = math.abs(depth(tx, ty) - LINE / 2) - LINE / 2
			local ring = math.abs(math.sqrt(x * x + y * y) - HUB + LINE / 2) - LINE / 2
			local outside = math.min(rim, ring) -- from the white line
			local white = math.clamp(0.5 - outside / step, 0, 1)
			local alpha = math.clamp(0.5 - (outside - DARK) / step, 0, 1)
			local shade = math.floor(white * 249 + 6)
			buffer.writeu32(pixels, (row * side + column) * 4, shade * 0x10101 + math.floor(alpha * 255 + 0.5) * 0x1000000)
		end
	end
	return pixels
end

Cog.kept = {} :: { any } -- the pictures live as long as something holds on to them

function Cog.new(size: number, props: { [string]: any }): GuiObject
	local cog: any
	local ok, problem = pcall(function()
		local side = size * 2 -- sharp on a dense screen too
		local image = AssetService:CreateEditableImage({ Size = Vector2.new(side, side) })
		assert(image, "no memory for the cog")
		image:WritePixelsBuffer(Vector2.zero, image.Size, Cog.pixels(side))
		table.insert(Cog.kept, image)
		cog = Instance.new("ImageLabel")
		cog.ImageContent = Content.fromObject(image)
	end)
	if not ok then
		warn(`[Cog] plain symbol instead: {problem}`)
		cog = Instance.new("TextLabel")
		cog.Text, cog.TextScaled, cog.TextColor3 = "⚙", true, Color3.new(1, 1, 1)
	end
	cog.Name = "Cog"
	cog.BackgroundTransparency = 1
	cog.Size = UDim2.fromOffset(size, size)
	for name, value in props do
		cog[name] = value
	end
	return cog
end

return Cog
