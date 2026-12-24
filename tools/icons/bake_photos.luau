--[[ lune run tools/icons/bake_photos
	Turns build/photos/*.raw (written by photos.py) into assets/roblox/MapPhotos.rbxm, one compressed StringValue per map.
	src/client/UI/Maps.luau unpacks them.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local base64 = require("../cars/base64")

local WIDTH, HEIGHT = 448, 252
local folder = roblox.Instance.new("Folder")
folder.Name = "MapPhotos"
for _, file in fs.readDir("build/photos") do
	local name = file:match("^(.+)%.raw$")
	if name then
		local source = buffer.fromstring(fs.readFile(`build/photos/{file}`))
		assert(buffer.len(source) == WIDTH * HEIGHT * 3)
		local out = buffer.create(buffer.len(source))
		for i = 0, buffer.len(source) - 1 do
			local before = if i % WIDTH == 0 then 0 else buffer.readu8(source, i - 1)
			buffer.writeu8(out, i, (buffer.readu8(source, i) - before) % 64)
		end
		local raw = buffer.tostring(out)
		-- as in bake.luau: Roblox wants the unpacked size stated in the header
		local packed = serde.compress("zstd", raw, 22)
		local flags = packed:byte(5)
		assert(bit32.band(flags, 0xE3) == 0, "unexpected zstd header")
		packed = packed:sub(1, 4) .. string.char(bit32.bor(flags, 0x80)) .. packed:sub(6, 6) .. string.pack("<I4", #raw) .. packed:sub(7)
		local value = roblox.Instance.new("StringValue")
		value.Name = name
		value.Value = base64(packed)
		value:SetAttribute("Size", roblox.Vector2.new(WIDTH, HEIGHT))
		value.Parent = folder
		print(name, #value.Value // 1024, "KB")
	end
end
fs.writeFile("assets/roblox/MapPhotos.rbxm", roblox.serializeModel({ folder }))
