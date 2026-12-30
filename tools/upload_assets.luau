--[[
	Uploads the car, wheel, plant and tuning part meshes and the icon sheets to the group that owns the game.

	`lune run tools/link_uploads prepare` puts this in build/UploadAssets.rbxl. Open that file in Studio and run
	this in the command bar:
		require(game.ServerStorage.UploadAssets:Clone())("upload")
	With anything but "upload" it is a rehearsal: everything is built and nothing is sent.

	Each finished upload is noted at once in ServerStorage.UploadLog, and anything noted there is skipped, so it can
	be stopped and run again without making copies. Save the file afterwards; `lune run tools/link_uploads` then
	copies the ids into src/server/MeshIds.luau and src/client/UI/Icons.luau.
]]

local AssetService = game:GetService("AssetService")
local CarSkin = require(game:GetService("ServerScriptService").Server.CarSkin)
local EncodingService = game:GetService("EncodingService")
local ServerStorage = game:GetService("ServerStorage")

local log = ServerStorage:FindFirstChild("UploadLog")
if not log then
	log = Instance.new("Folder")
	log.Name = "UploadLog"
	log.Parent = ServerStorage
end
local FOLDERS = { ServerStorage.CarMeshes, ServerStorage.NatureMeshes, ServerStorage.PartMeshes }
local GROUP = 403036413 -- the owner of the game, so it may always use what is uploaded
local TOTAL = 2 -- the two icon sheets; the meshes are added when it starts
local DRY = true
local started, built, uploaded, failed = os.clock(), 0, 0, 0

-- Different items uploaded so far
local function count(): number
	local seen, total = {}, 0
	for _, entry in log:GetChildren() do
		if not seen[entry.Name] then
			seen[entry.Name] = true
			total += 1
		end
	end
	return total
end

-- Shows other copies of this script that an upload is under way. Kept on the log, because every Clone() of this
-- module has its own variables: runs side by side each upload their own copy of everything.
local function busy()
	log:SetAttribute("Busy", os.time())
end

-- Returns false when the whole run should stop
local function publish(key: string, object: any, kind: Enum.AssetType): boolean
	built += 1
	if DRY then
		return true
	end
	for _ = 1, 12 do
		busy()
		local ok, result = pcall(function()
			return AssetService:CreatePlatformContentAsync(
				object,
				kind,
				{
					Name = `Deliver or Get Robbed {(key:gsub("/", " "))}`,
					Description = "Made for Deliver or Get Robbed!",
					CreatorId = GROUP,
					CreatorType = Enum.AssetCreatorType.Group,
				}
			)
		end)
		if ok then
			local entry = Instance.new("StringValue")
			entry.Name, entry.Value = key, result.Uri
			entry.Parent = log
			uploaded += 1
			local done = count()
			if done % 10 == 0 or done == TOTAL then
				print(`[Upload] {done} of {TOTAL}`)
			end
			return true
		end
		local code = if type(result) == "table" then result.Code else nil
		if code == "RateLimited" then
			local pause = (result.RetryAfter or 60) + 1
			print(`[Upload] Roblox asked for a pause of {math.ceil(pause)} s, carrying on by itself after that`)
			task.wait(pause)
		elseif code == "UploadFailed" and result.Retryable then
			task.wait(5)
		else
			failed += 1
			warn(`[Upload] {key}: {if code then `{code} {result.Message}` else result}`)
			-- One rejected model does not hold up the rest. Anything else would fail for all of them, or may have
			-- gone through after all, where trying again could make a copy.
			return code == "ContentRejected" or code == "TooLarge"
		end
	end
	failed += 1
	warn(`[Upload] {key}: gave up after several tries`)
	return false
end

local function unpackValue(value: StringValue): buffer
	return EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(value.Value)), Enum.CompressionAlgorithm.Zstd)
end

-- The same layout MeshStore reads
local function buildMesh(data: buffer, at: number, length: number, skin: boolean): any
	local vertices, triangles = buffer.readu32(data, at), buffer.readu32(data, at + 4)
	local size = Vector3.new(buffer.readf32(data, at + 20), buffer.readf32(data, at + 24), buffer.readf32(data, at + 28))
	local p, n = at + 32, at + 32 + vertices * 6
	local f = n + vertices * 3
	local first, colours = f, f + triangles * 6
	local positions, normals, faces, corners = {}, {}, {}, {}
	for i = 1, vertices do
		positions[i] = Vector3.new(buffer.readu16(data, p) / 65535 - 0.5, buffer.readu16(data, p + 2) / 65535 - 0.5, buffer.readu16(data, p + 4) / 65535 - 0.5)
			* size
		normals[i] = Vector3.new(buffer.readi8(data, n), buffer.readi8(data, n + 1), buffer.readi8(data, n + 2)).Unit
		p += 6
		n += 3
	end
	local mesh = AssetService:CreateEditableMesh()
	local triangle, uvs, uvCorners = {}, nil, nil
	for i = 1, triangles do
		triangle[i] = { buffer.readu16(data, f) + 1, buffer.readu16(data, f + 2) + 1, buffer.readu16(data, f + 4) + 1 }
		f += 6
	end
	if skin then -- where a wrap goes on it
		triangle, uvs, uvCorners = CarSkin.lay(positions, normals, triangle, size)
	end
	local vertexIds = mesh:BatchAdd(Enum.MeshAttribute.Vertex, positions)
	local normalIds = mesh:BatchAdd(Enum.MeshAttribute.Normal, normals)
	for i, t in triangle do
		faces[i] = { vertexIds[t[1]], vertexIds[t[2]], vertexIds[t[3]] }
		corners[i] = { normalIds[t[1]], normalIds[t[2]], normalIds[t[3]] }
	end
	local faceIds = mesh:BatchAdd(Enum.MeshAttribute.Face, faces)
	mesh:BatchSetFaceAttributes(faceIds, corners)
	if uvs then
		local uvIds, places = mesh:BatchAdd(Enum.MeshAttribute.UV, uvs), {}
		for i, t in uvCorners do
			places[i] = { uvIds[t[1]], uvIds[t[2]], uvIds[t[3]] }
		end
		mesh:BatchSetFaceAttributes(faceIds, places)
	end
	if colours < at + length then
		local palette, count = {}, buffer.readu8(data, colours)
		for i = 0, count - 1 do
			local c = colours + 1 + i * 3
			palette[i + 1] = mesh:AddColor(Color3.fromRGB(buffer.readu8(data, c), buffer.readu8(data, c + 1), buffer.readu8(data, c + 2)), 1)
		end
		local list, paint = colours + 1 + count * 3, {}
		local function colourOf(corner: number)
			return palette[buffer.readu8(data, list + buffer.readu16(data, corner)) + 1]
		end
		for i = 1, triangles do
			local c = first + (i - 1) * 6
			paint[i] = { colourOf(c), colourOf(c + 2), colourOf(c + 4) }
		end
		mesh:BatchSetFaceAttributes(faceIds, paint)
	end
	return mesh
end

local function icons(name: string, height: number, channels: number): boolean
	if log:FindFirstChild(name) then
		return true
	end
	local side = 1024
	local data = unpackValue(game:GetService("ReplicatedStorage").Assets[name])
	local pixels, at = buffer.create(side * height * 4), 0
	if channels == 1 then
		buffer.fill(pixels, 0, 255) -- white, and only the opacity comes from the sheet
	end
	for channel = 4 - channels, 3 do
		for y = 0, height - 1 do
			local v, out = 0, y * side * 4 + channel
			for _ = 1, side do
				v = (v + buffer.readu8(data, at)) % 256
				buffer.writeu8(pixels, out, v)
				at += 1
				out += 4
			end
		end
		task.wait()
	end
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(side, height) })
	image:WritePixelsBuffer(Vector2.zero, image.Size, pixels)
	local ok = publish(name, image, Enum.AssetType.Image)
	image:Destroy()
	return ok
end

local function meshes(): boolean
	for _, folder in FOLDERS do
		for _, value in folder:GetChildren() do
			local data = unpackValue(value)
			local at = 4
			for _ = 1, buffer.readu32(data, 0) do
				local letters = buffer.readu8(data, at)
				local name = buffer.readstring(data, at + 1, letters)
				local key = `{value.Name}/{name}`
				at += 1 + letters
				local length = buffer.readu32(data, at)
				if not log:FindFirstChild(key) then
					local mesh = buildMesh(data, at + 4, length, folder.Name == "CarMeshes" and name == "Paint") -- as in MeshStore
					local ok = publish(key, mesh, Enum.AssetType.Mesh)
					mesh:Destroy()
					if not ok then
						return false
					end
					task.wait()
				end
				at += 4 + length
			end
		end
	end
	return true
end

return function(mode: string?): string
	assert(os.time() - (log:GetAttribute("Busy") or 0) > 180, "An upload is already running here. Let it finish; there is no need to run this again.")
	DRY = mode ~= "upload"
	busy()
	TOTAL = 2
	for _, folder in FOLDERS do
		for _, value in folder:GetChildren() do
			TOTAL += buffer.readu32(unpackValue(value), 0)
		end
	end
	local finished = icons("Icons", 1024, 4) and icons("Glyphs", 768, 1) and meshes()
	log:SetAttribute("Busy", nil)
	local noted = count()
	local summary = if DRY
		then `[Upload] Rehearsal only, nothing sent. Built {built}, {math.floor(os.clock() - started)} s`
		elseif noted == TOTAL then `[Upload] ALL DONE: {noted} of {TOTAL}. Now save this file with Ctrl+S.`
		else `[Upload] STOPPED at {noted} of {TOTAL} (failed {failed}, went through the whole list: {finished}). Save this file with Ctrl+S.`
	print(summary)
	return summary
end
