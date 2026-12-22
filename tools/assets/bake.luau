--[[ Step 3: lune run tools/assets/bake
	Turns build/assets.json into native Roblox models:
		assets/roblox/City.rbxm      (Workspace.City)
		assets/roblox/Vehicles.rbxm  (ReplicatedStorage.Assets.Vehicles)
		assets/roblox/Props.rbxm     (ReplicatedStorage.Assets.Props)
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Instance, CFrame, Vector3, Vector2, Color3, UDim2, Enum =
	roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Vector2, roblox.Color3, roblox.UDim2, roblox.Enum

local data = serde.decode("json", fs.readFile("build/assets.json"))
local count = 0

local function cframe(p, base)
	local r = p.rot
	local cf = CFrame.new(p.pos[1], p.pos[2], p.pos[3], r[1][1], r[1][2], r[1][3], r[2][1], r[2][2], r[2][3], r[3][1], r[3][2], r[3][3])
	return if base then base * cf else cf
end

local function partFrom(p, base, sign, sign2)
	count += 1
	local part = Instance.new(if p.shape == "wedge" then "WedgePart" else "Part")
	if p.shape == "cyl" then
		part.Shape = Enum.PartType.Cylinder
	elseif p.shape == "ball" then
		part.Shape = Enum.PartType.Ball
	end
	part.Name = p.name or (if p.glass then "Glass" elseif p.glow then "Glow" else "Part")
	part.Anchored = true
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Size = Vector3.new(math.max(0.05, p.size[1]), math.max(0.05, p.size[2]), math.max(0.05, p.size[3]))
	part.CFrame = cframe(p, base)
	part.Color = Color3.fromRGB(p.rgb[1], p.rgb[2], p.rgb[3])
	part.Material = Enum.Material[if p.mat == "Rubber" then "SmoothPlastic" else p.mat]
	if p.collide == false then
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
	end
	local transp = p.transp or (if p.glass then 0.15 else 0)
	if transp > 0 then
		part.Transparency = transp
	end
	if p.glass then
		part.Reflectance = 0.08
	end
	-- thin detail does not need to cast shadows; big saving on mobile
	if math.min(p.size[1], p.size[2], p.size[3]) < 0.7 or p.glow then
		part.CastShadow = false
	end
	if p.text then
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Sign"
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = if p.size[1] < 5 then 60 else 24
		gui.LightInfluence = 0.6
		gui.MaxDistance = if p.size[1] < 12 then 220 else 700 -- small print is unreadable from far away
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(0.94, 0.86)
		label.Position = UDim2.fromScale(0.03, 0.07)
		label.FontFace = roblox.Font.fromEnum(Enum.Font.GothamBlack)
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(p.fgrgb[1], p.fgrgb[2], p.fgrgb[3])
		label.Text = if sign and p.key == "sign" then sign elseif sign2 and p.key == "sign2" then sign2 else p.text
		label.Parent = gui
		gui.Parent = part
	end
	return part
end

local function newModel(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function fill(parent, asset, base, sign, sign2)
	for _, p in asset.prims do
		if not p.wheel then
			partFrom(p, base, sign, sign2).Parent = parent
		end
	end
end

-- city ----------------------------------------------------------------------------------------
local city = newModel("City", nil)
local ground = newModel("Ground", city)
fill(ground, data.ground, nil, nil)
local groups = {}
local ANIMATED = { StreetLamp = true, FerrisWheel = true, Lighthouse = true, Fountain = true }
for _, place in data.city.placements do
	local asset = data.assets[place.asset]
	local category = if place.display then "Display" else asset.category
	groups[category] = groups[category] or newModel(category, city)
	local model = newModel(place.asset, groups[category])
	model:SetAttribute("Asset", place.asset)
	local base = CFrame.new(place.x, place.y, place.z) * CFrame.Angles(0, math.rad(place.ry), 0)
	-- Lune does not save WorldPivot, so models the client animates carry their origin as an attribute
	if ANIMATED[place.asset] then
		model:SetAttribute("Base", base)
	end
	for name, value in place.attrs or {} do
		model:SetAttribute(name, value)
	end
	fill(model, asset, base, place.sign, place.sign2)
	if place.display then
		for _, p in asset.prims do
			if p.wheel then
				partFrom(p, base).Parent = model
			end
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

-- vehicles ------------------------------------------------------------------------------------
local vehicles = Instance.new("Folder")
vehicles.Name = "Vehicles"
local props = Instance.new("Folder")
props.Name = "Props"
for name, asset in data.assets do
	if asset.category == "Vehicles" then
		local g = asset.meta
		local model = newModel(name, vehicles)
		local bottom, top = g.clearance, math.min(g.bodyTop, g.clearance + 3)
		local chassis = Instance.new("Part")
		chassis.Name = "Chassis"
		chassis.Anchored = true
		chassis.Transparency = 1
		chassis.CastShadow = false
		chassis.Size = Vector3.new(g.width - 0.2, top - bottom, g.length - 0.4)
		local centre = Vector3.new(0, (bottom + top) / 2, (g.front + g.back) / 2)
		chassis.CFrame = CFrame.new(centre)
		chassis.PivotOffset = CFrame.new(-centre) -- model pivot = ground level under the car
		chassis.Parent = model
		model.PrimaryPart = chassis
		local seat = Instance.new("Seat")
		seat.Name = "Seat"
		seat.Anchored = true
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanTouch = false
		seat.Size = Vector3.new(2, 0.4, 2)
		seat.CFrame = CFrame.new(g.seat[1], g.seat[2], g.seat[3]) * CFrame.Angles(math.rad(g.seat[4]), 0, 0)
		seat.Parent = model
		local body = newModel("Body", model)
		local wheels = newModel("Wheels", model)
		fill(body, asset, nil, nil)
		for _, part in body:GetChildren() do
			part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
		end
		local index = 0
		for _, p in asset.prims do
			if not p.wheel then
				index += 1
				if p.paint then
					body:GetChildren()[index]:SetAttribute("Paint", true)
				end
			else
				local w = wheels:FindFirstChild(p.wheel) or newModel(p.wheel, wheels)
				local part = partFrom(p)
				part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
				part.Parent = w
			end
		end
	elseif asset.category == "Props" or asset.category == "ParkedCars" then
		local model = newModel(name, props)
		fill(model, asset, nil, nil)
		-- pivot at the model's origin (ground level); without this Roblox would use the middle of the model
		local first = model:GetChildren()[1]
		first.PivotOffset = first.CFrame:Inverse()
		model.PrimaryPart = first
	end
end

fs.writeDir("assets/roblox")
fs.writeFile("assets/roblox/City.rbxm", roblox.serializeModel({ city }))
fs.writeFile("assets/roblox/Vehicles.rbxm", roblox.serializeModel({ vehicles }))
fs.writeFile("assets/roblox/Props.rbxm", roblox.serializeModel({ props }))
print(`baked city: {cityParts} parts, {#city:GetChildren()} groups; total {count}`)
