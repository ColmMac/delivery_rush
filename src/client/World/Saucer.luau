--!strict
--[[
	The flying saucer: a flat navy disc with raised seams, six lit windows, a glass dome and a glowing rim.

	Its shapes are worked out here, one face at a time so that they stay crisp, and turned into four meshes on this device
	the first time a saucer is wanted. In a published game that needs "Allow Mesh / Image APIs", like the cars; without it
	a plainer saucer made of ordinary parts is used.
]]
local AssetService = game:GetService("AssetService")

local Saucer = {}
Saucer.Radius = 17 -- studs

local NAVY, SEAM, GLOW, GLASS = Color3.fromRGB(44, 58, 104), Color3.fromRGB(17, 21, 38), Color3.fromRGB(64, 208, 255), Color3.fromRGB(176, 222, 255)
local SIDES, SECTORS = 24, 6
-- the outline from the middle of the underside, round the rim and up to the dome: distance out, height. The rim is 1.
local RIM_LOW, RIM_HIGH = { 0.95, -0.075 }, { 1, 0 }
local TOP = { 0.44, 0.225 }

type Shape = { corners: { Vector3 }, low: Vector3, high: Vector3 }

local function newShape(): Shape
	return { corners = {}, low = Vector3.one * math.huge, high = -Vector3.one * math.huge }
end

-- One flat triangle, facing away from `inside`
local function triangle(shape: Shape, a: Vector3, b: Vector3, c: Vector3, inside: Vector3)
	local normal = (b - a):Cross(c - a)
	if normal.Magnitude < 1e-7 then
		return
	end
	if normal:Dot((a + b + c) / 3 - inside) < 0 then
		b, c = c, b
	end
	for _, p in { a, b, c } do
		table.insert(shape.corners, p)
		shape.low, shape.high = shape.low:Min(p), shape.high:Max(p)
	end
end

local function quad(shape: Shape, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3)
	triangle(shape, a, b, c, inside)
	triangle(shape, a, c, d, inside)
end

local function around(out: number, y: number, angle: number): Vector3
	return Vector3.new(math.cos(angle) * out, y, math.sin(angle) * out)
end

-- Turns an outline round the middle. `solid` false: a thin band, whose inside is the middle of the band itself.
local function turn(shape: Shape, outline: { { number } }, sides: number, solid: boolean)
	local midOut, midY = 0, 0
	for _, p in outline do
		midOut += p[1] / #outline
		midY += p[2] / #outline
	end
	for i = 0, sides - 1 do
		local a, b = i / sides * math.pi * 2, (i + 1) / sides * math.pi * 2
		local inside = if solid then Vector3.new(0, 0.02, 0) else around(midOut, midY, (a + b) / 2)
		for k = 1, #outline - 1 do
			local p, q = outline[k], outline[k + 1]
			quad(shape, around(p[1], p[2], a), around(q[1], q[2], a), around(q[1], q[2], b), around(p[1], p[2], b), inside)
		end
	end
end

-- A flat six-sided plate lying on the slope of the disc
local function plate(shape: Shape, angle: number, size: number, low: number, high: number)
	local slope = math.atan2(TOP[2] - RIM_HIGH[2], RIM_HIGH[1] - TOP[1])
	local out = 0.73
	local y = TOP[2] * (RIM_HIGH[1] - out) / (RIM_HIGH[1] - TOP[1])
	local at = CFrame.new(around(out, y, angle)) * CFrame.Angles(0, -angle, 0) * CFrame.Angles(0, 0, -slope)
	local function corner(k: number, height: number): Vector3
		local a = k / 6 * math.pi * 2
		return at * Vector3.new(math.cos(a) * size, height, math.sin(a) * size * 0.92)
	end
	local inside = at * Vector3.new(0, low, 0)
	for k = 0, 5 do
		quad(shape, corner(k, low), corner(k, high), corner(k + 1, high), corner(k + 1, low), inside)
		triangle(shape, at * Vector3.new(0, high, 0), corner(k, high), corner(k + 1, high), inside)
	end
end

-- The raised strip between two panels, from the dome down to the rim
local function seam(shape: Shape, angle: number)
	local wide, tall = 0.013, 0.014
	local across = Vector3.new(-math.sin(angle), 0, math.cos(angle)) * wide
	local top, foot = around(TOP[1], TOP[2], angle), around(RIM_HIGH[1], RIM_HIGH[2], angle)
	local up = Vector3.new(0, tall, 0)
	local inside = (top + foot) / 2 - up
	quad(shape, top - across + up, top + across + up, foot + across + up, foot - across + up, inside)
	quad(shape, top - across + up, foot - across + up, foot - across - up, top - across - up, inside)
	quad(shape, top + across + up, foot + across + up, foot + across - up, top + across - up, inside)
end

local function shapes(): { [string]: Shape }
	local hull, dark, light, dome = newShape(), newShape(), newShape(), newShape()
	turn(hull, { { 0, -0.2 }, { 0.42, -0.19 }, RIM_LOW, RIM_HIGH, TOP, { 0, TOP[2] } }, SIDES, true)
	turn(light, { { 0.93, -0.088 }, { 0.985, -0.05 }, { 1.012, -0.012 }, { 0.97, -0.05 } }, SIDES, false)
	turn(light, { { 0.3, -0.2 }, { 0.32, -0.225 }, { 0.38, -0.225 }, { 0.41, -0.18 } }, SIDES, false)
	turn(light, { { 0.46, 0.21 }, { 0.45, 0.255 }, { 0.4, 0.255 }, { 0.385, 0.2 } }, SIDES, false)
	turn(dark, { { 0.5, 0.195 }, { 0.49, 0.235 }, { 0.45, 0.235 } }, SIDES, false)
	for i = 0, SECTORS - 1 do
		seam(dark, i / SECTORS * math.pi * 2)
		local middle = (i + 0.5) / SECTORS * math.pi * 2
		plate(dark, middle, 0.155, -0.02, 0.022)
		plate(light, middle, 0.112, 0, 0.032)
	end
	local curve = {}
	for k = 0, 7 do
		local a = k / 7 * math.pi / 2
		table.insert(curve, { math.cos(a) * 0.395, 0.225 + math.sin(a) * 0.245 })
	end
	turn(dome, curve, SIDES, true)
	return { Hull = hull, Seams = dark, Lights = light, Dome = dome }
end

local function build(shape: Shape): MeshPart
	local mesh = AssetService:CreateEditableMesh()
	local corners = shape.corners
	local middle, size = (shape.low + shape.high) / 2, shape.high - shape.low
	for i = 1, #corners, 3 do
		local a, b, c = corners[i], corners[i + 1], corners[i + 2]
		local face = mesh:AddTriangle(mesh:AddVertex(a - middle), mesh:AddVertex(b - middle), mesh:AddVertex(c - middle))
		local normal = mesh:AddNormal((b - a):Cross(c - a).Unit)
		mesh:SetFaceNormals(face, { normal, normal, normal })
	end
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	mesh:Destroy()
	assert(result == Enum.CreateContentResult.Success, tostring(result))
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	part.Size = size * Saucer.Radius
	part.CFrame = CFrame.new(middle * Saucer.Radius)
	return part
end

local function dress(part: BasePart, name: string)
	part.Name = name
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	if name == "Hull" then
		part.Color, part.Material, part.Reflectance = NAVY, Enum.Material.Metal, 0.06
	elseif name == "Seams" then
		part.Color, part.Material = SEAM, Enum.Material.SmoothPlastic
	elseif name == "Lights" then
		part.Color, part.Material, part.CastShadow = GLOW, Enum.Material.Neon, false
	else
		part.Color, part.Material, part.Transparency, part.Reflectance = GLASS, Enum.Material.Glass, 0.35, 0.15
	end
end

local function disc(name: string, out: number, tall: number, y: number, parent: Instance)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(tall, out * 2, out * 2) * Saucer.Radius
	part.CFrame = CFrame.new(0, y * Saucer.Radius, 0) * CFrame.Angles(0, 0, math.pi / 2)
	dress(part, name)
	part.Parent = parent
end

local template: Model? = nil
local making = false
local function make(): Model
	local model = Instance.new("Model")
	model.Name = "Saucer"
	local ok, problem = pcall(function()
		for name, shape in shapes() do
			local part = build(shape)
			dress(part, name)
			part.Parent = model
		end
	end)
	if not ok then
		warn(`[Saucer] plain saucers instead of the real ones. In a published game, turn on "Allow Mesh / Image APIs". ({problem})`)
		model:ClearAllChildren()
		disc("Hull", 1, 0.1, 0, model)
		disc("Lights", 1.01, 0.03, -0.03, model)
		disc("Hull", 0.7, 0.2, 0.06, model)
		disc("Lights", 0.45, 0.24, 0.06, model)
		local dome = Instance.new("Part")
		dome.Shape = Enum.PartType.Ball
		dome.Size = Vector3.one * 0.7 * Saucer.Radius
		dome.CFrame = CFrame.new(0, 0.12 * Saucer.Radius, 0)
		dress(dome, "Dome")
		dome.Parent = model
	end
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = GLOW, 40, 2
	lamp.Parent = model:FindFirstChild("Hull")
	model.WorldPivot = CFrame.identity
	return model
end

-- A new saucer, with its pivot in the middle of the disc. May yield the first time.
function Saucer.new(): Model
	while making do
		task.wait()
	end
	if not template then
		making = true
		template = make()
		making = false
	end
	return (template :: Model):Clone()
end

Saucer.Glow = GLOW
return Saucer
