--!strict
--[[
	Builds the game's own meshes when the server starts.

	The shapes are made in Blender (tools/cars, tools/nature) and travel inside the place file as compressed
	geometry: a folder in ServerStorage with one StringValue per group of meshes. Each mesh is made once and
	copied from then on, so all players share it. A mesh that has been uploaded is listed in MeshIds and is
	loaded from Roblox instead; the copy in the place file is used if that fails.

	In a published game the first route needs "Allow Mesh / Image APIs" in Experience Settings > Security.
	If a mesh cannot be made, MeshStore.get returns nil and the caller puts plain parts in its place.
]]
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ServerStorage = game:GetService("ServerStorage")

local CarSkin = require(script.Parent.CarSkin)
local MeshIds = require(script.Parent.MeshIds) :: { [string]: number }

local MeshStore = {}

local COPIED =
	{ "Name", "Anchored", "CanCollide", "CanTouch", "CanQuery", "Massless", "Size", "CFrame", "Color", "Material", "Reflectance", "Transparency", "CastShadow" }
local FRAME_BUDGET = 0.03
local AT_ONCE = 4 -- meshes being turned into parts at the same time; a flood of them is hard on the engine
local DOWNLOADS = 16 -- uploaded meshes being fetched at the same time; each spends most of its time waiting

type Group = { folder: string, wanted: { [string]: Enum.CollisionFidelity }, prototypes: { [string]: BasePart }, state: "waiting" | "busy" | "done" }
local groups: { [string]: Group } = {}
local problems: { [string]: string } = {}
local building, downloading = { count = 0 }, { count = 0 }

local lastYield = os.clock()
local function breathe()
	if os.clock() - lastYield > FRAME_BUDGET then
		task.wait()
		lastYield = os.clock()
	end
end

-- Optional shading painted on the corners: a table of colours, then one index per vertex. It multiplies the part's colour.
local function paint(mesh: EditableMesh, data: buffer, at: number, vertices: number, faceIds: { any }, faces: number)
	local count = buffer.readu8(data, at)
	local colours = table.create(count)
	for i = 0, count - 1 do
		local c = at + 1 + i * 3
		colours[i + 1] = mesh:AddColor(Color3.fromRGB(buffer.readu8(data, c), buffer.readu8(data, c + 1), buffer.readu8(data, c + 2)), 1)
	end
	local first = at + 1 + count * 3
	local function colourOf(corner: number): number
		return colours[buffer.readu8(data, first + buffer.readu16(data, corner)) + 1]
	end
	assert(buffer.len(data) >= first + vertices, "colours cut short")
	local corners = table.create(#faceIds)
	for i = 1, #faceIds do
		local f = faces + (i - 1) * 6
		corners[i] = { colourOf(f), colourOf(f + 2), colourOf(f + 4) }
	end
	mesh:BatchSetFaceAttributes(faceIds, corners)
end

-- One mesh: vertex and triangle counts, centre, size, then positions (u16), normals (i8), corners (u16) and, if there
-- is anything left, colours. Meshes are built in unit space around the origin; the part's Size does the scaling.
-- `skin` lays it out for car wraps as well.
local function build(data: buffer, at: number, length: number, skin: boolean): Content
	local vertices, triangles = buffer.readu32(data, at), buffer.readu32(data, at + 4)
	local size = Vector3.new(buffer.readf32(data, at + 20), buffer.readf32(data, at + 24), buffer.readf32(data, at + 28))
	local p, n = at + 32, at + 32 + vertices * 6
	local f = n + vertices * 3
	local firstFace, colours = f, f + triangles * 6
	local positions, normals, faces = table.create(vertices), table.create(vertices), table.create(triangles)
	for i = 1, vertices do
		positions[i] = Vector3.new(buffer.readu16(data, p) / 65535 - 0.5, buffer.readu16(data, p + 2) / 65535 - 0.5, buffer.readu16(data, p + 4) / 65535 - 0.5)
			* size
		normals[i] = Vector3.new(buffer.readi8(data, n), buffer.readi8(data, n + 1), buffer.readi8(data, n + 2)).Unit
		p += 6
		n += 3
	end
	local mesh = AssetService:CreateEditableMesh()
	local triangle: { { number } }, uvs, uvCorners = table.create(triangles), nil :: { Vector2 }?, nil :: { { number } }?
	for i = 1, triangles do
		triangle[i] = { buffer.readu16(data, f) + 1, buffer.readu16(data, f + 2) + 1, buffer.readu16(data, f + 4) + 1 }
		f += 6
	end
	if skin then
		triangle, uvs, uvCorners = CarSkin.lay(positions, normals, triangle, size)
	end
	local vertexIds = mesh:BatchAdd(Enum.MeshAttribute.Vertex, positions)
	local normalIds = mesh:BatchAdd(Enum.MeshAttribute.Normal, normals)
	local corners = table.create(triangles)
	for i, t in triangle do
		faces[i] = { vertexIds[t[1]], vertexIds[t[2]], vertexIds[t[3]] }
		corners[i] = { normalIds[t[1]], normalIds[t[2]], normalIds[t[3]] }
	end
	local faceIds = mesh:BatchAdd(Enum.MeshAttribute.Face, faces)
	mesh:BatchSetFaceAttributes(faceIds, corners)
	if uvs and uvCorners then
		local uvIds = mesh:BatchAdd(Enum.MeshAttribute.UV, uvs)
		local places = table.create(#uvCorners)
		for i, t in uvCorners do
			places[i] = { uvIds[t[1]], uvIds[t[2]], uvIds[t[3]] }
		end
		mesh:BatchSetFaceAttributes(faceIds, places)
	end
	if colours < at + length then
		local ok, message = pcall(paint, mesh, data, colours, vertices, faceIds, firstFace)
		if not ok then -- the shape is still good without its shading
			warn(`[MeshStore] No vertex colours: {message}`)
		end
	end
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	mesh:Destroy()
	assert(result == Enum.CreateContentResult.Success, tostring(result))
	return content
end

-- Name -> mesh for everything packed under one StringValue
local function unpack(folder: string, name: string): { [string]: Content }
	local store = ServerStorage:FindFirstChild(folder)
	local value = store and store:FindFirstChild(name)
	local out = {}
	if value then
		local packed = EncodingService:Base64Decode(buffer.fromstring((value :: StringValue).Value))
		local data = EncodingService:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
		local at = 4
		for _ = 1, buffer.readu32(data, 0) do
			local length = buffer.readu8(data, at)
			local key = buffer.readstring(data, at + 1, length)
			at += 1 + length
			local bytes = buffer.readu32(data, at)
			local skin = folder == "CarMeshes" and key == "Paint"
			local ok, content = pcall(build, data, at + 4, bytes, skin)
			if not ok then -- one bad moment should not cost the whole group its shapes
				task.wait(0.5)
				ok, content = pcall(build, data, at + 4, bytes, skin)
			end
			if ok then
				out[`{name}/{key}`] = content
			else
				problems[folder] = tostring(content)
			end
			at += 4 + bytes
			breathe()
		end
	end
	return out
end

-- Asks for a mesh by its "Group/Name" key. folder: where in ServerStorage the group's geometry is.
function MeshStore.want(key: string, folder: string, collision: Enum.CollisionFidelity?)
	local name = key:split("/")[1]
	groups[name] = groups[name] or { folder = folder, wanted = {}, prototypes = {}, state = "waiting" }
	groups[name].wanted[key] = collision or Enum.CollisionFidelity.Box
end

-- Turns contents into parts, a few at a time across all groups, and waits for them. Returns what went wrong, if anything.
local function makeAll(group: Group, contents: { [string]: Content }, running: { count: number }, limit: number): string?
	local left, problem = 0, nil :: string?
	-- "Automatic" swaps in a coarse copy for anything small on screen, which smears door lines, spokes and lettering in the
	-- garage's pictures. Only the scenery, seen by the hundred, is worth that.
	local fidelity = if group.folder == "NatureMeshes" then Enum.RenderFidelity.Automatic else Enum.RenderFidelity.Precise
	for key, content in contents do
		while running.count >= limit do
			task.wait()
		end
		left += 1
		running.count += 1
		task.spawn(function()
			local made, part = pcall(function()
				return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = group.wanted[key], RenderFidelity = fidelity })
			end)
			if made then
				group.prototypes[key] = part
			else
				problem = tostring(part)
			end
			running.count -= 1
			left -= 1
		end)
	end
	while left > 0 do
		task.wait()
	end
	return problem
end

-- Makes every mesh wanted from one group; waits until they are there. Safe to call from several threads.
function MeshStore.load(name: string)
	local group = groups[name]
	if not group then
		return
	end
	if group.state ~= "waiting" then
		while group.state ~= "done" do
			task.wait()
		end
		return
	end
	group.state = "busy"
	local uploaded: { [string]: Content }, missing = {}, {}
	for key in group.wanted do
		if MeshIds[key] then
			uploaded[key] = Content.fromAssetId(MeshIds[key])
		else
			table.insert(missing, key)
		end
	end
	makeAll(group, uploaded, downloading, DOWNLOADS)
	for key in uploaded do
		if not group.prototypes[key] then
			table.insert(missing, key) -- did not arrive: use the copy in the place file
		end
	end
	if #missing > 0 then
		local ok, built = pcall(unpack, group.folder, name)
		if ok then
			local contents = {}
			for _, key in missing do
				contents[key] = built[key]
			end
			problems[group.folder] = makeAll(group, contents, building, AT_ONCE) or problems[group.folder]
		else
			problems[group.folder] = tostring(built)
		end
	end
	group.state = "done"
end

-- The finished mesh, or nil if it could not be made
function MeshStore.get(key: string): BasePart?
	local group = groups[key:split("/")[1]]
	return group and group.prototypes[key]
end

-- What went wrong with the meshes of one ServerStorage folder, if anything
function MeshStore.problem(folder: string): string?
	return problems[folder]
end

-- Puts `new` where the placeholder is, with the placeholder's looks and attributes
function MeshStore.replace(part: BasePart, new: BasePart)
	for _, property in COPIED do
		(new :: any)[property] = (part :: any)[property]
	end
	for name, value in part:GetAttributes() do
		new:SetAttribute(name, value)
	end
	new.Parent = part.Parent
	part:Destroy()
end

return MeshStore
