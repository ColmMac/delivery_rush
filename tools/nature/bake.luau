--[[ lune run tools/nature/bake
	Turns build/nature (written by build.py) into:
		assets/roblox/Nature.rbxm        template models in ReplicatedStorage.Assets.Nature
		assets/roblox/NatureMeshes.rbxm  compressed geometry in ServerStorage.NatureMeshes

	Every MeshPart carries a "Mesh" attribute such as "Nature/OakA_Leaves"; src/server/Scenery.luau has the meshes
	built when the server starts and plants copies of the templates on the city's markers.
	A template's "Kind" attribute is the marker name it answers to.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local base64 = require("../cars/base64")
local Instance, CFrame, Vector3, Color3, Enum = roblox.Instance, roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.Enum

local data = serde.decode("json", fs.readFile("build/nature/nature.json"))

-- Roblox only unpacks zstd frames that state their unpacked size; lune leaves it out, so add it to the header
local function packZstd(raw: string): string
	local packed = serde.compress("zstd", raw)
	local flags = packed:byte(5)
	assert(bit32.band(flags, 0xE3) == 0, "unexpected zstd header")
	return packed:sub(1, 4) .. string.char(bit32.bor(flags, 0x80)) .. packed:sub(6, 6) .. string.pack("<I4", #raw) .. packed:sub(7)
end

local function hex(h: string)
	return Color3.fromRGB(tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16))
end

local function v3(t)
	return Vector3.new(t[1], t[2], t[3])
end

local nature = Instance.new("Folder")
nature.Name = "Nature"
local names, triangles = {}, 0
for name in data do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	local plant = data[name]
	local model = Instance.new("Model")
	model.Name = name
	model.WorldPivot = CFrame.new() -- on the ground, under the trunk
	model:SetAttribute("Kind", plant.kind)
	local tree = plant.kind:sub(1, 4) == "Tree"
	local parts = {}
	for part in plant.parts do
		table.insert(parts, part)
	end
	table.sort(parts)
	for _, partName in parts do
		local info = plant.parts[partName]
		local solid = partName == "Trunk" or plant.kind == "Hedge"
		local part = Instance.new("MeshPart")
		part.Name = partName
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = solid, solid, false, true
		part.Size, part.CFrame = v3(info.size), CFrame.new(v3(info.centre))
		part.Color = hex(info.color)
		part.Material = Enum.Material.SmoothPlastic
		part.CastShadow = tree
		part:SetAttribute("Mesh", `Nature/{name}_{partName}`)
		part.Parent = model
		triangles += info.tris
	end
	model.Parent = nature
end
fs.writeFile("assets/roblox/Nature.rbxm", roblox.serializeModel({ nature }))

local store = Instance.new("Folder")
store.Name = "NatureMeshes"
local value = Instance.new("StringValue")
value.Name = "Nature"
value.Value = base64(packZstd(fs.readFile("build/nature/Nature.bin")))
value.Parent = store
fs.writeFile("assets/roblox/NatureMeshes.rbxm", roblox.serializeModel({ store }))
print(`baked {#names} plants, {triangles} triangles in all; {#value.Value // 1024} KB of geometry`)
