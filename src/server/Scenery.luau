--!strict
--[[
	Plants the town's trees, bushes and hedges when the server starts.

	The city file only holds markers: small invisible parts named "Plant" in Workspace.City.Plants whose "Plant"
	attribute names a kind ("TreeOak", "Hedge", ...) and "Scale", if there, its size. Each one is swapped for a copy of a template from
	ReplicatedStorage.Assets.Nature (made by tools/nature), chosen by position, so the town looks the same every time.
	Copies share a handful of meshes, which keeps hundreds of trees cheap to draw. The area around the spawn is
	planted first. If the meshes cannot be built, simple native parts are planted instead.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MeshStore = require(script.Parent.MeshStore)

local Scenery = {}

local FOLDER, GROUP = "NatureMeshes", "Nature"
local FRAME_BUDGET = 0.004
local MIN_SCALE, MAX_SCALE = 0.85, 1.2
-- grass, flowers and stones around some of the trees that stand on grass
local EXTRAS_MAX, EXTRAS_CHANCE = 360, 0.45
local EXTRAS_WITHIN = 750 -- not out on the verge by the sea
local SOFT_GROUND = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }
local PETALS = {
	Color3.fromRGB(255, 246, 248),
	Color3.fromRGB(255, 214, 92),
	Color3.fromRGB(255, 142, 160),
	Color3.fromRGB(190, 158, 255),
}
local FROST = Color3.fromRGB(188, 204, 204)
local SUN, SHADE = Color3.fromRGB(196, 178, 110), Color3.fromRGB(70, 100, 96)

type Piece = { source: BasePart, size: Vector3, offset: CFrame }
type Kit = { name: string, pieces: { Piece } }

local kits: { [string]: { Kit } } = {}

-- plain plants ----------------------------------------------------------------------------------------
local function native(shape: Enum.PartType, size: Vector3, offset: CFrame, color: Color3, solid: boolean): BasePart
	local part = Instance.new("Part")
	part.Name = if solid then "Trunk" else "Leaves"
	part.Shape = shape
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = solid, solid, false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size, part.CFrame = size, offset
	return part
end

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is X

local function plain(template: Model, kind: string): { BasePart }
	local leaves, trunk = template:FindFirstChild("Leaves") :: BasePart?, template:FindFirstChild("Trunk") :: BasePart?
	if not leaves then
		return {}
	end
	local color, top = leaves.Color, leaves.Position.Y + leaves.Size.Y / 2
	if kind == "Hedge" then
		return { native(Enum.PartType.Block, Vector3.new(10, 3, 2.2), CFrame.new(0, 1.5, 0), color, true) }
	elseif kind == "Bush" then
		return { native(Enum.PartType.Ball, Vector3.one * 3.6, CFrame.new(0, 0.9, 0), color, false) }
	elseif not trunk then
		return {}
	end
	local low = leaves.Position.Y - leaves.Size.Y / 2
	local parts = { native(Enum.PartType.Cylinder, Vector3.new(low + 2, 1.3, 1.3), CFrame.new(0, low / 2 + 1, 0) * UPRIGHT, trunk.Color, true) }
	if kind == "TreePine" or kind == "TreeSpruce" then
		for i = 0, 3 do
			local tier = (top - low) / 4
			table.insert(
				parts,
				native(Enum.PartType.Cylinder, Vector3.new(tier, 10 - i * 2.6, 10 - i * 2.6), CFrame.new(0, low + tier * (i + 0.5), 0) * UPRIGHT, color, false)
			)
		end
	else
		local width = math.min(leaves.Size.X, leaves.Size.Z) * 0.8
		for i = 0, 2 do
			local d = width * (1 - i * 0.2)
			table.insert(parts, native(Enum.PartType.Ball, Vector3.one * d, CFrame.new(0, low + d / 2 + (top - low - d) * i / 2, 0), color, false))
		end
	end
	return parts
end

-- templates -------------------------------------------------------------------------------------------
local function prepare(templates: { Model })
	for _, template in templates do
		for _, part in template:GetChildren() do
			local key = part:GetAttribute("Mesh")
			if type(key) == "string" then
				-- the box around a trunk would include its branches
				MeshStore.want(key, FOLDER, if part.Name == "Trunk" then Enum.CollisionFidelity.Default else Enum.CollisionFidelity.Box)
			end
		end
	end
	MeshStore.load(GROUP)
	for _, template in templates do
		local kind = template:GetAttribute("Kind") :: string
		local parts, complete = template:GetChildren() :: { any }, true
		for _, part in parts do
			complete = complete and MeshStore.get(part:GetAttribute("Mesh")) ~= nil
		end
		if complete then
			for _, part in parts do
				local mesh = (MeshStore.get(part:GetAttribute("Mesh")) :: BasePart):Clone()
				MeshStore.replace(part, mesh)
			end
			parts = template:GetChildren()
		else
			parts = plain(template, kind)
		end
		local pieces = {}
		for _, part: BasePart in parts do
			table.insert(pieces, { source = part, size = part.Size, offset = part.CFrame })
		end
		if #pieces > 0 then
			kits[kind] = kits[kind] or {}
			table.insert(kits[kind], { name = template.Name, pieces = pieces })
		end
	end
end

-- planting --------------------------------------------------------------------------------------------
local function plant(kind: string, ground: CFrame, scale: number, random: Random, parent: Instance)
	local choices = kits[kind]
	if not choices then
		return
	end
	local kit = choices[random:NextInteger(1, #choices)]
	local holder = parent
	if #kit.pieces > 1 then
		local model = Instance.new("Model")
		model.Name = kit.name
		holder = model
	end
	local toward, amount = if random:NextNumber() < 0.5 then SUN else SHADE, random:NextNumber() * 0.14
	if Workspace:GetAttribute("Winter") and kind:sub(1, 4) == "Tree" then
		toward, amount = FROST, random:NextNumber(0.12, 0.42)
	end
	for _, piece in kit.pieces do
		local part = piece.source:Clone()
		part:SetAttribute("Mesh", nil)
		part.Size = piece.size * scale
		part.CFrame = ground * CFrame.new(piece.offset.Position * scale) * piece.offset.Rotation
		if part.Name == "Petals" then
			part.Color = PETALS[random:NextInteger(1, #PETALS)]
		elseif part.Name == "Leaves" and kind ~= "Hedge" then -- no two trees quite the same green
			part.Color = part.Color:Lerp(toward, amount)
		end
		if holder == parent then
			part.Name = kit.name
		end
		part.Parent = holder
	end
	if holder ~= parent then
		(holder :: Model).WorldPivot = ground
		holder.Parent = parent
	end
end

local function decorate(tree: CFrame, random: Random, params: RaycastParams, parent: Instance): number
	local planted = 0
	local turn = random:NextNumber(0, math.pi * 2)
	for i = 1, random:NextInteger(1, 3) do
		local angle = turn + i * 2 + random:NextNumber(-0.5, 0.5)
		local out = random:NextNumber(1.6, 4.5)
		local from = tree.Position + Vector3.new(math.cos(angle) * out, 30, math.sin(angle) * out)
		local hit = Workspace:Raycast(from, Vector3.new(0, -34, 0), params)
		if hit and SOFT_GROUND[hit.Material] and hit.Normal.Y > 0.95 and math.abs(hit.Position.Y - tree.Position.Y) < 1 then
			local roll = random:NextNumber()
			local kind = if roll < 0.62 then "Grass" elseif roll < 0.72 then "Flowers" else "Rock"
			plant(kind, CFrame.new(hit.Position) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0), random:NextNumber(0.8, 1.25), random, parent)
			planted += 1
		end
	end
	return planted
end

local function run()
	local started = os.clock()
	local city = Workspace:FindFirstChild("City")
	local plants = city and city:FindFirstChild("Plants")
	local nature = (ReplicatedStorage:WaitForChild("Assets") :: any):FindFirstChild("Nature") :: Instance?
	if not city or not plants or not nature then
		warn("[Scenery] Nothing to plant: Workspace.City.Plants or Assets.Nature is missing")
		return
	end
	local templates = nature:GetChildren() :: { Model }
	table.sort(templates, function(a, b) -- the pick by position depends on the order
		return a.Name < b.Name
	end)
	prepare(templates)

	local spawnPad = city:FindFirstChild("Spawn") :: BasePart?
	local centre = if spawnPad then spawnPad.Position else Vector3.zero
	local markers: { { part: BasePart, distance: number } } = {}
	for _, item in plants:GetChildren() do
		if item:IsA("BasePart") and item:GetAttribute("Plant") then
			table.insert(markers, { part = item, distance = (item.Position - centre).Magnitude })
		end
	end
	table.sort(markers, function(a, b)
		return a.distance < b.distance
	end)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { plants }
	local extras, sliceStart = 0, os.clock()
	for _, marker in markers do
		local part = marker.part
		local kind = part:GetAttribute("Plant") :: string
		local at = part.CFrame
		local size = part:GetAttribute("Scale") :: number? -- given for street trees and shrubs that have to fit
		local random = Random.new(math.floor(at.X * 10) * 7919 + math.floor(at.Z * 10) * 104729)
		if kind == "Hedge" then
			plant(kind, at, 1, random, plants)
		else
			plant(kind, at * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0), size or random:NextNumber(MIN_SCALE, MAX_SCALE), random, plants)
			local inTown = math.max(math.abs(at.X), math.abs(at.Z)) < EXTRAS_WITHIN
			if inTown and extras < EXTRAS_MAX and kits.Grass and not size and kind:sub(1, 4) == "Tree" and random:NextNumber() < EXTRAS_CHANCE then
				extras += decorate(at, random, params, plants)
			end
		end
		part:Destroy()
		if os.clock() - sliceStart > FRAME_BUDGET then
			task.wait()
			sliceStart = os.clock()
		end
	end
	local problem = MeshStore.problem(FOLDER)
	if problem then
		warn(`[Scenery] Planting simple shapes. In a published game, turn on "Allow Mesh / Image APIs". ({problem})`)
	end
	print(string.format("[Scenery] %d plants and %d extras in %.1f s", #markers, extras, os.clock() - started))
end

-- Starts the work and returns straight away
function Scenery.start()
	task.spawn(run)
end

return Scenery
