--!strict
--[[
	Gives every car template its smooth bodywork when the server starts (see MeshStore for how).
	The templates are cloned from then on. If a mesh cannot be made, plain blocks stand in, so a car is never invisible.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeshStore = require(script.Parent.MeshStore)

local CarMeshes = {}

local FOLDER = "CarMeshes"
local WORKERS = 4
local FIRST = { "Hatchback", "SportsSedan", "DeliveryVan" }

local function standIn(part: BasePart): BasePart
	local block = Instance.new("Part")
	block.TopSurface, block.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if part.Name == "Tyre" or part.Name == "Rim" then
		block.Shape = Enum.PartType.Cylinder
	end
	return block
end

local function replace(part: BasePart)
	local source = MeshStore.get(part:GetAttribute("Mesh") :: string)
	local new = if source then source:Clone() else standIn(part)
	local size, cframe = part.Size, part.CFrame
	local blocky = not source and part.Name == "Paint"
	MeshStore.replace(part, new)
	if blocky then -- a body-height block, not the full outline
		new.Size = Vector3.new(size.X, size.Y * 0.6, size.Z)
		new.CFrame = cframe * CFrame.new(0, -size.Y * 0.2, 0)
	end
end

-- Starts the work and returns straight away. VehicleTemplates.clone waits for the car it wants.
function CarMeshes.start()
	local started = os.clock()
	local templates = (ReplicatedStorage:WaitForChild("Assets") :: any).Vehicles:GetChildren() :: { Model }
	-- the cars a new player meets first: their own, the raiders' and the first upgrades
	table.sort(templates, function(a, b)
		local pa, pb = table.find(FIRST, a.Name) or 99, table.find(FIRST, b.Name) or 99
		return if pa == pb then a.Name < b.Name else pa < pb
	end)
	local parts: { [Model]: { BasePart } } = {}
	local rims = (ReplicatedStorage :: any).Assets.Rims:GetChildren() :: { BasePart }
	for _, template in templates do
		parts[template] = {}
		for _, item in template:GetDescendants() do
			local key = item:GetAttribute("Mesh")
			if type(key) == "string" and item:IsA("BasePart") then
				MeshStore.want(key, FOLDER)
				table.insert(parts[template], item)
			end
		end
	end
	for _, rim in rims do -- some designs are only sold in the garage, and no car starts with them
		MeshStore.want(rim:GetAttribute("Mesh") :: string, FOLDER)
	end
	local nextIndex, finished = 1, 0
	for _ = 1, WORKERS do
		task.spawn(function()
			MeshStore.load("Wheels")
			while #rims > 0 do
				replace(table.remove(rims) :: BasePart)
			end
			while nextIndex <= #templates do
				local template = templates[nextIndex]
				nextIndex += 1
				MeshStore.load(template.Name)
				for _, part in parts[template] do
					replace(part)
				end
				template:SetAttribute("Ready", true)
				finished += 1
				if finished == #templates then
					local problem = MeshStore.problem(FOLDER)
					if problem then
						warn(`[CarMeshes] Some cars are using plain blocks. In a published game, turn on "Allow Mesh / Image APIs". ({problem})`)
					else
						print(string.format("[CarMeshes] %d cars ready in %.1f s", finished, os.clock() - started))
					end
				end
			end
		end)
	end
end

return CarMeshes
