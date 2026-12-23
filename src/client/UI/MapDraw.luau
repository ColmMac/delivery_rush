--!strict
--[[
	Draws a whole map (one of MapConfig.List) from CityData: land, water, fields, roads by size and the race track. Shared by the minimap
	and the full map. Everything is placed in fractions of the frame it is drawn on, so zooming only means resizing
	that frame.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityData = require(Shared.CityData)
local MapConfig = require(Shared.MapConfig)
local Kit = require(script.Parent.Kit)

local MapDraw = {}

-- In studs: from west to east, and from north to south
function MapDraw.size(map: MapConfig.Map): Vector2
	local b = map.bounds
	return Vector2.new(b.x1 - b.x0, b.z1 - b.z0)
end

local SEA, LAND = Color3.fromRGB(26, 42, 58), Color3.fromRGB(44, 52, 50)
MapDraw.Water = SEA
local AREAS: { [string]: Color3 } = {
	sea = SEA,
	lake = Color3.fromRGB(32, 52, 72),
	yard = Color3.fromRGB(58, 62, 70),
	park = Color3.fromRGB(52, 72, 56),
	town = Color3.fromRGB(60, 66, 70),
	field = Color3.fromRGB(66, 68, 50),
}
local ROAD, MOTORWAY, EDGE, TRACK = Color3.fromRGB(150, 156, 166), Color3.fromRGB(206, 210, 216), Color3.fromRGB(28, 32, 36), Color3.fromRGB(196, 92, 84)
MapDraw.Road, MapDraw.Motorway, MapDraw.Track = ROAD, MOTORWAY, TRACK

function MapDraw.place(map: MapConfig.Map, x: number, z: number): UDim2
	local size = MapDraw.size(map)
	return UDim2.fromScale((x - map.bounds.x0) / size.X, (z - map.bounds.z0) / size.Y)
end

-- A line between two places, `width` in studs. Pass a frame to move it instead of making another.
function MapDraw.segment(
	map: MapConfig.Map,
	parent: Instance,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	width: number,
	color: Color3,
	z: number,
	existing: Frame?
): Frame
	local dx, dz = bx - ax, bz - az
	local size = MapDraw.size(map)
	local line = existing
		or Kit.new(
			"Frame",
			{ AnchorPoint = Vector2.new(0.5, 0.5), Parent = parent, ZIndex = z },
			{ Kit.new("UICorner", { CornerRadius = UDim.new(1, 0) }) }
		) :: Frame
	line.Parent = parent
	line.Position = MapDraw.place(map, (ax + bx) / 2, (az + bz) / 2)
	line.Size = UDim2.fromScale((math.sqrt(dx * dx + dz * dz) + width) / size.X, width / size.Y)
	line.Rotation = math.deg(math.atan2(dz, dx))
	line.BackgroundColor3 = color
	line.Visible = true
	return line
end

-- `bold` widens the roads so they still read when the map is small. ZIndex 1 to 5 are used.
function MapDraw.draw(map: MapConfig.Map, world: Frame, bold: number, outline: boolean)
	local home, size = map == MapConfig.Home, MapDraw.size(map)
	local function segment(ax: number, az: number, bx: number, bz: number, width: number, color: Color3, z: number)
		MapDraw.segment(map, world, ax, az, bx, bz, width, color, z)
	end
	world.BackgroundColor3 = if home then LAND else SEA -- the city is an island
	world.BackgroundTransparency = 0
	for _, area in map.areas do
		local frame = Kit.new("Frame", {
			Name = area.kind,
			Parent = world,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = MapDraw.place(map, area.x, area.z),
			Size = UDim2.fromScale(area.w / size.X, area.d / size.Y),
			BackgroundColor3 = AREAS[area.kind],
			ZIndex = 1,
		})
		if area.kind == "lake" or area.kind == "field" or area.kind == "town" then
			Kit.new("UICorner", { CornerRadius = UDim.new(if area.kind == "lake" then 0.5 elseif home then 0.06 else 0.01, 0), Parent = frame })
		end
	end
	local river = CityData.River
	for i = 2, if home then #river.points else 0 do
		local p, q = river.points[i - 1], river.points[i]
		segment(p.x, p.z, q.x, q.z, river.half * 2, SEA, 1)
	end
	for _, edge in CityData.Edges do
		local a, b, half = CityData.Nodes[edge[1]], CityData.Nodes[edge[2]], edge[3]
		if MapConfig.at(a.x) ~= map then
			continue
		end
		local fast = half >= 30
		local width = (if fast then half * 1.5 else half * 2) * bold
		if outline then
			segment(a.x, a.z, b.x, b.z, width + 12, EDGE, 2)
		end
		segment(a.x, a.z, b.x, b.z, width, if fast then MOTORWAY else ROAD, if fast then 4 else 3)
	end
	local track = CityData.Track
	for i, p in if home then track.points else {} do
		local q = track.points[i % #track.points + 1]
		if outline then
			segment(p.x, p.z, q.x, q.z, track.half * 2 * bold + 14, EDGE, 2)
		end
		segment(p.x, p.z, q.x, q.z, track.half * 2 * bold, TRACK, 3)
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
