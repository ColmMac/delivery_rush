--!strict
--[[
	Draws the whole map from CityData: land, water, fields, roads by size and the race track. Shared by the minimap
	and the full map. Everything is placed in fractions of the frame it is drawn on, so zooming only means resizing
	that frame.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityData = require(ReplicatedStorage:WaitForChild("Shared").CityData)
local Kit = require(script.Parent.Kit)

local MapDraw = {}

local B = CityData.Bounds
MapDraw.Width, MapDraw.Depth = B.x1 - B.x0, B.z1 - B.z0
local W, D = MapDraw.Width, MapDraw.Depth

local SEA, LAND = Color3.fromRGB(26, 42, 58), Color3.fromRGB(44, 52, 50)
MapDraw.Water = SEA
local AREAS: { [string]: Color3 } = {
	sea = SEA,
	lake = Color3.fromRGB(32, 52, 72),
	yard = Color3.fromRGB(58, 62, 70),
	town = Color3.fromRGB(60, 66, 70),
	field = Color3.fromRGB(66, 68, 50),
}
local ROAD, MOTORWAY, EDGE, TRACK = Color3.fromRGB(150, 156, 166), Color3.fromRGB(206, 210, 216), Color3.fromRGB(28, 32, 36), Color3.fromRGB(196, 92, 84)
MapDraw.Road, MapDraw.Motorway, MapDraw.Track = ROAD, MOTORWAY, TRACK

function MapDraw.place(x: number, z: number): UDim2
	return UDim2.fromScale((x - B.x0) / W, (z - B.z0) / D)
end

-- A line between two places, `width` in studs. Pass a frame to move it instead of making another.
function MapDraw.segment(parent: Instance, ax: number, az: number, bx: number, bz: number, width: number, color: Color3, z: number, existing: Frame?): Frame
	local dx, dz = bx - ax, bz - az
	local line = existing
		or Kit.new(
			"Frame",
			{ AnchorPoint = Vector2.new(0.5, 0.5), Parent = parent, ZIndex = z },
			{ Kit.new("UICorner", { CornerRadius = UDim.new(1, 0) }) }
		) :: Frame
	line.Position = MapDraw.place((ax + bx) / 2, (az + bz) / 2)
	line.Size = UDim2.fromScale((math.sqrt(dx * dx + dz * dz) + width) / W, width / D)
	line.Rotation = math.deg(math.atan2(dz, dx))
	line.BackgroundColor3 = color
	line.Visible = true
	return line
end

-- `bold` widens the roads so they still read when the map is small. ZIndex 1 to 5 are used.
function MapDraw.draw(world: Frame, bold: number, outline: boolean)
	world.BackgroundColor3 = LAND
	world.BackgroundTransparency = 0
	for _, area in CityData.Areas do
		local frame = Kit.new("Frame", {
			Name = area.kind,
			Parent = world,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = MapDraw.place(area.x, area.z),
			Size = UDim2.fromScale(area.w / W, area.d / D),
			BackgroundColor3 = AREAS[area.kind],
			ZIndex = 1,
		})
		if area.kind == "lake" or area.kind == "field" or area.kind == "town" then
			Kit.new("UICorner", { CornerRadius = UDim.new(if area.kind == "lake" then 0.5 else 0.06, 0), Parent = frame })
		end
	end
	local river = CityData.River
	for i = 2, #river.points do
		local p, q = river.points[i - 1], river.points[i]
		MapDraw.segment(world, p.x, p.z, q.x, q.z, river.half * 2, SEA, 1)
	end
	for _, edge in CityData.Edges do
		local a, b, half = CityData.Nodes[edge[1]], CityData.Nodes[edge[2]], edge[3]
		local fast = half >= 30
		local width = (if fast then half * 1.5 else half * 2) * bold
		if outline then
			MapDraw.segment(world, a.x, a.z, b.x, b.z, width + 12, EDGE, 2)
		end
		MapDraw.segment(world, a.x, a.z, b.x, b.z, width, if fast then MOTORWAY else ROAD, if fast then 4 else 3)
	end
	local track = CityData.Track
	for i, p in track.points do
		local q = track.points[i % #track.points + 1]
		if outline then
			MapDraw.segment(world, p.x, p.z, q.x, q.z, track.half * 2 * bold + 14, EDGE, 2)
		end
		MapDraw.segment(world, p.x, p.z, q.x, q.z, track.half * 2 * bold, TRACK, 3)
	end
end

-- The player's own arrow: two rounded strokes and a filled middle, pointing up the screen
function MapDraw.arrow(parent: Instance, size: number): Frame
	local arrow = Kit.new("Frame", {
		Name = "Me",
		Parent = parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 9,
	}) :: Frame
	for layer = 1, 2 do
		local grow = if layer == 1 then 0.16 else 0
		for side = -1, 1, 2 do
			Kit.new("Frame", {
				Parent = arrow,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + side * 0.17, 0.5),
				Size = UDim2.fromScale(0.3 + grow, 0.92 + grow),
				Rotation = side * -26,
				BackgroundColor3 = if layer == 1 then Color3.new(1, 1, 1) else Kit.Color.blue,
				ZIndex = 8 + layer,
			}, { Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		end
	end
	return arrow
end

return MapDraw
