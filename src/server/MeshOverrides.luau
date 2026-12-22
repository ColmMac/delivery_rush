--!strict
--[[
	Optional upgrade path from native parts to the Blender meshes.

	Import assets/fbx/**/<Name>.fbx with Studio's 3D Importer and drop the resulting Model, still
	called <Name>, into ServerStorage/MeshAssets. Every <Name> in the city, and the vehicle or prop
	template of that name, then uses the mesh. Signs and collisions keep their original parts.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local MeshOverrides = {}

local function style(part: BasePart)
	if part.Name:find("Glass") then
		part.Material = Enum.Material.Glass
		part.Transparency = 0.25
	elseif part.Name:find("Glow") then
		part.Material = Enum.Material.Neon
	else
		part.Material = Enum.Material.SmoothPlastic
	end
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
end

local function meshParts(mesh: Instance): { MeshPart }
	local parts = {}
	for _, item in mesh:GetDescendants() do
		if item:IsA("MeshPart") then
			table.insert(parts, item)
		end
	end
	return parts
end

local function visible(part: Instance): boolean
	return part:IsA("BasePart") and part.Transparency < 1 and not part:FindFirstChildWhichIsA("SurfaceGui")
end

local function swap(target: Model, source: Model, into: Instance)
	local mesh = source:Clone()
	-- match the original's footprint whatever unit the importer was set to
	local ground = target:GetPivot()
	local size = target:GetExtentsSize()
	local meshSize = mesh:GetExtentsSize()
	mesh:ScaleTo(mesh:GetScale() * size.Y / meshSize.Y)
	local box, extents = target:GetBoundingBox()
	local meshBox = mesh:GetBoundingBox()
	local _ = extents
	-- importers disagree about pivots, so line the bounding boxes up instead
	local yawOnly = CFrame.new(box.Position) * ground.Rotation
	mesh:PivotTo(yawOnly * CFrame.new(meshBox.Position):Inverse() * mesh:GetPivot())
	for _, part in meshParts(mesh) do
		style(part)
		part.Parent = into
	end
	mesh:Destroy()
end

function MeshOverrides.apply()
	local library = ServerStorage:FindFirstChild("MeshAssets")
	if not library or #library:GetChildren() == 0 then
		return
	end
	local count = 0
	local city = Workspace:WaitForChild("City")
	for _, group in city:GetChildren() do
		for _, model in group:GetChildren() do
			local source = model:IsA("Model") and library:FindFirstChild(model:GetAttribute("Asset") or "")
			if source and source:IsA("Model") then
				local old = model:GetDescendants()
				swap(model, source, model)
				for _, part in old do
					if visible(part) then
						if (part :: BasePart).CanCollide then
							(part :: BasePart).Transparency = 1 -- stays as a cheap collider
						else
							part:Destroy()
						end
					end
				end
				count += 1
			end
		end
	end
	-- vehicle bodies (wheels keep their parts so they can still spin)
	for _, template in ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Vehicles"):GetChildren() do
		local source = library:FindFirstChild(template.Name)
		local body = template:FindFirstChild("Body")
		if source and source:IsA("Model") and body then
			local old = body:GetChildren()
			swap(template :: Model, source, body)
			for _, part in body:GetChildren() do
				if part:IsA("MeshPart") and part.Name:find("Wheel_") then
					part:Destroy()
				end
			end
			for _, part in old do
				if visible(part) then
					part:Destroy()
				end
			end
			count += 1
		end
	end
	print(`[MeshOverrides] {count} models now use Blender meshes`)
end

return MeshOverrides
