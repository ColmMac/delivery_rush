--[[ Step 3: lune run tools/assets/bake
	Turns build/assets.json and build/terrain.bin into native Roblox models:
		assets/roblox/City.rbxm      (Workspace.City)
	(cars have their own pipeline: tools/cars)
		assets/roblox/Props.rbxm     (ReplicatedStorage.Assets.Props)
		assets/roblox/Terrain.rbxm   (Workspace.Terrain)
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Instance, CFrame, Vector3, Vector2, Color3, UDim2, Enum =
	roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Vector2, roblox.Color3, roblox.UDim2, roblox.Enum

-- optional: another input file and output folder, to look at models on their own (tools/assets/gallery.py)
local input, output = process.args[1] or "build/assets.json", process.args[2] or "assets/roblox"
local data = serde.decode("json", fs.readFile(input))
local count = 0

local function cframe(p, base)
	local r = p.rot
	local cf = CFrame.new(p.pos[1], p.pos[2], p.pos[3], r[1][1], r[1][2], r[1][3], r[2][1], r[2][2], r[2][3], r[3][1], r[3][2], r[3][3])
	return if base then base * cf else cf
end

local CLASS = { wedge = "WedgePart", corner = "CornerWedgePart" }
-- the server grows these (see the Plants group below)
local PLANTS = { TreeOak = true, TreeMaple = true, TreeBirch = true, TreePine = true, TreeSpruce = true, Bush = true, Hedge = true }

-- cars knock these flying (src/client/World/Breakables.luau), so they never stop anyone
local BREAKS = {}
for _, name in
	{
		"StreetLamp",
		"Signal",
		"SignSpeed30",
		"SignParking",
		"SignStop",
		"SignPost",
		"BrakeBoard",
		"Bench",
		"Bin",
		"PostBox",
		"Mailbox",
		"Bollard",
		"TrafficCone",
		"CafeTable",
		"Planter",
		"Fence",
		"RailFence",
		"ParkingBarrier",
		"Dumpster",
		"PicnicTable",
		"PicketFence",
		"GuardRail",
		"HydrantRed",
		"TownLamp",
		"WoodPile",
		"Pallet",
		"BusShelter",
		"TyreWall",
		"HayBale",
		"FlowerBed",
		"SignalCity",
		"CrowdBarrier",
		"SteamStack",
		"FoodCart",
		"NewsStand",
		"Flagpole",
	}
do
	BREAKS[name] = true
end

-- Lettering: one of Roblox's own fonts, or the slanted capitals of the game's menus
local MENU = roblox.Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local function lettering(name)
	return if name == "Montserrat" then MENU else roblox.Font.fromEnum(Enum.Font[name])
end

-- An advert: shapes measured in heights of the board, and words. The designs are ADS in tools/assets/metro.py and
-- BRANDS in tools/assets/speedway.py. A screen shines; a printed board is lit by the world, like the wall it hangs on.
local function screenOn(part, design, printed)
	local fine = if printed then 20 else 12 -- pixels per stud
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Screen"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = fine
	gui.LightInfluence = if printed then 1 else 0
	gui.Brightness = if printed then 1 else 1.5
	gui.MaxDistance = if printed then 420 else 900
	local board = Instance.new("Frame")
	board.Name = "Board"
	board.Size = UDim2.fromScale(1, 1)
	board.BorderSizePixel = 0
	board.BackgroundColor3 = part.Color
	board.ClipsDescendants = true
	local tall = part.Size.Y * fine
	for i, item in design do
		local thing = Instance.new(if item.text then "TextLabel" else "Frame")
		thing.AnchorPoint = Vector2.new(0.5, 0.5)
		thing.Position = UDim2.fromScale(item.x, item.y)
		thing.BorderSizePixel = 0
		thing.ZIndex = i
		if item.text then
			thing.Name = item.name or "Words"
			thing.Size = UDim2.fromScale(item.w, item.h)
			thing.BackgroundTransparency = 1
			thing.FontFace = lettering(item.font)
			if item.left then
				thing.TextXAlignment = Enum.TextXAlignment.Left
			end
			thing.TextScaled = true
			thing.TextColor3 = Color3.fromHex(item.color)
			thing.Text = item.text
		else
			thing.Name = "Shape"
			thing.Size = UDim2.fromOffset(item.w * tall, item.h * tall)
			thing.Rotation = item.turn
			thing.BackgroundColor3 = Color3.fromHex(item.color)
			if item.round > 0 then
				local corner = Instance.new("UICorner")
				corner.CornerRadius = roblox.UDim.new(item.round, 0)
				corner.Parent = thing
			end
		end
		thing.Parent = board
	end
	board.Parent = gui
	gui.Parent = part
end

local function partFrom(p, base, sign, paint)
	count += 1
	local part = Instance.new(CLASS[p.shape] or "Part")
	if p.shape == "cyl" then
		part.Shape = Enum.PartType.Cylinder
	elseif p.shape == "ball" then
		part.Shape = Enum.PartType.Ball
	elseif p.shape == "ell" then
		local mesh = Instance.new("SpecialMesh") -- stretches a sphere to the size of the part
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Name = p.name or (if p.glass then "Glass" elseif p.glow then "Glow" else "Part")
	part.Anchored = true
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Size = Vector3.new(math.max(0.05, p.size[1]), math.max(0.05, p.size[2]), math.max(0.05, p.size[3]))
	part.CFrame = cframe(p, base)
	local rgb = if paint and p.slot and paint[p.slot] then paint[p.slot] else p.rgb
	part.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	part.Material = Enum.Material[if p.mat == "Rubber" then "SmoothPlastic" else p.mat]
	if p.collide == false then
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
	end
	local transp = p.transp or 0
	if transp > 0 then
		part.Transparency = transp
	end
	if p.glass then
		part.Reflectance = if transp > 0 then 0.05 else 0.16 -- mostly opaque panes that pick up the sky
	end
	-- thin detail does not need to cast shadows; big saving on mobile
	if math.min(p.size[1], p.size[2], p.size[3]) < 0.7 or p.glow or p.shadow == false then
		part.CastShadow = false
	end
	if p.text then
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Sign"
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = if p.size[1] < 5 then 60 else 24
		gui.LightInfluence = 0.6
		gui.MaxDistance = 700
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(0.94, 0.86)
		label.Position = UDim2.fromScale(0.03, 0.07)
		label.FontFace = lettering(p.font or "GothamBlack")
		label.TextScaled = true
		local ink = if paint and p.fgslot and paint[p.fgslot] then paint[p.fgslot] else p.fgrgb
		label.TextColor3 = Color3.fromRGB(ink[1], ink[2], ink[3])
		label.Text = if sign and p.key == "sign" then sign else p.text
		label.Parent = gui
		gui.Parent = part
	end
	if p.screen then
		screenOn(part, p.screen, p.printed)
	end
	return part
end

local function newModel(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function fill(parent, asset, base, sign, paint)
	for _, p in asset.prims do
		if not p.wheel then
			partFrom(p, base, sign, paint).Parent = parent
		end
	end
end

-- city ----------------------------------------------------------------------------------------
local city = newModel("City", nil)
local ground = newModel("Ground", city)
fill(ground, data.ground, nil, nil)
-- far away hills, clouds and boats: always loaded, whatever the streaming radius
local backdrop = newModel("Backdrop", city)
backdrop.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
fill(backdrop, data.backdrop, nil, nil)
local groups = {}
local heights = if #process.args == 0 then serde.decode("json", fs.readFile("build/heights.json")) else {}
local standing = 0
for _, place in data.city.placements do
	local asset = data.assets[place.asset]
	if not place.y then -- stands on the terrain
		standing += 1
		place.y = heights[standing] or 0
	end
	local base = CFrame.new(place.x, place.y, place.z) * CFrame.Angles(0, math.rad(place.ry), 0)
	if place.display or asset.category == "ParkedCars" then
		-- only a marker: the server stands the real car model here (CarMeshes)
		local spot = Instance.new("Part")
		spot.Name = "CarSpot"
		spot.Anchored = true
		spot.Transparency = 1
		spot.CastShadow = false
		spot.Size = Vector3.new(6.4, 4.6, 14)
		spot.CFrame = base * CFrame.new(0, 2.5, 0)
		spot:SetAttribute("Car", place.asset)
		groups.Cars = groups.Cars or newModel("Cars", city)
		spot.Parent = groups.Cars
		continue
	end
	if PLANTS[place.asset] then
		-- only a marker as well: the server puts the plant here, standing on the marker's CFrame
		local spot = Instance.new("Part")
		spot.Name = "Plant"
		spot.Anchored = true
		spot.Transparency = 1
		spot.CanCollide, spot.CanTouch, spot.CanQuery, spot.CastShadow = false, false, false, false
		spot.Size = Vector3.one
		spot.CFrame = base
		spot:SetAttribute("Plant", place.asset)
		if place.scale then
			spot:SetAttribute("Scale", place.scale)
		end
		groups.Plants = groups.Plants or newModel("Plants", city)
		spot.Parent = groups.Plants
		count += 1
		continue
	end
	local category = asset.category
	groups[category] = groups[category] or newModel(category, city)
	local model = newModel(place.asset, groups[category])
	model:SetAttribute("Asset", place.asset)
	model.WorldPivot = base
	if BREAKS[place.asset] then
		-- models stream in before their parts and forget their pivot, so what scripts look for says where it stands
		model:SetAttribute("Base", base)
	end
	fill(model, if place.look then data.assets[place.look] else asset, base, place.sign, place.paint)
	if BREAKS[place.asset] then
		model:SetAttribute("Break", true)
		for _, part in model:GetChildren() do
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		end
	end
end
local pad
for _, p in data.city.spawns do
	if p.kind == "player" then
		pad = Instance.new("SpawnLocation")
		pad.Name = "Spawn"
		pad.Anchored = true
		pad.Neutral = true
		pad.Transparency = 1
		pad.CanCollide = false
		pad.Duration = 0
		pad.Size = Vector3.new(12, 1, 12)
		pad.CFrame = CFrame.new(p.x, 0.4, p.z) * CFrame.Angles(0, math.pi, 0)
		pad.Parent = city
	end
end
local cityParts = count

-- props ---------------------------------------------------------------------------------------
local props = Instance.new("Folder")
props.Name = "Props"
for name, asset in data.assets do
	if asset.category == "Props" and not PLANTS[name] then
		fill(newModel(name, props), asset, nil, nil)
	end
end

fs.writeDir(output)
fs.writeFile(output .. "/City.rbxm", roblox.serializeModel({ city }))
fs.writeFile(output .. "/Props.rbxm", roblox.serializeModel({ props }))
if #process.args == 0 then
	local terrain = Instance.new("Terrain")
	terrain.SmoothGrid = fs.readFile("build/terrain.bin")
	terrain.Decoration, terrain.GrassLength = true, 0.38
	for name, rgb in
		{
			Grass = { 124, 128, 82 },
			LeafyGrass = { 116, 124, 78 },
			Ground = { 128, 94, 74 },
			Mud = { 88, 66, 52 },
			Sand = { 168, 152, 122 },
			Rock = { 104, 102, 98 },
		}
	do
		terrain:SetMaterialColor(Enum.Material[name], Color3.fromRGB(rgb[1], rgb[2], rgb[3]))
	end
	terrain.WaterColor, terrain.WaterTransparency = Color3.fromRGB(58, 84, 92), 0.35
	terrain.WaterReflectance, terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.6, 0.12, 8
	fs.writeFile(output .. "/Terrain.rbxm", roblox.serializeModel({ terrain }))
end
print(`baked city: {cityParts} parts, {#city:GetChildren()} groups; total {count}`)
