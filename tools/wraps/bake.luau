--[[ lune run tools/wraps/bake
	Packs the pictures from build.py into assets/roblox/Wraps.rbxm, one StringValue each. src/client/World/Paintwork.luau
	unpacks and colours them.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local base64 = require("../cars/base64")

local folder = roblox.Instance.new("Folder")
folder.Name = "Wraps"
local files, bytes = {}, 0
for _, file in fs.readDir("build/wraps") do
	if file:match("%.raw$") or file:match("%.glow$") then
		table.insert(files, file)
	end
end
table.sort(files)
for _, file in files do
	local raw = fs.readFile(`build/wraps/{file}`)
	local glow = file:match("^(.+)%.glow$")
	assert(#raw == if glow then 256 * 128 else 1024 * 512)
	-- Roblox only unpacks zstd frames that state their unpacked size; lune leaves it out, so add it to the header
	local packed = serde.compress("zstd", raw, 19)
	local flags = packed:byte(5)
	assert(bit32.band(flags, 0xE3) == 0, "unexpected zstd header")
	local value = roblox.Instance.new("StringValue")
	value.Name = if glow then `{glow}Glow` else file:match("^(.+)%.raw$") :: string
	value.Value =
		base64(packed:sub(1, 4) .. string.char(bit32.bor(flags, 0x80)) .. packed:sub(6, 6) .. string.pack("<I4", #raw) .. packed:sub(7))
	bytes += #value.Value
	value.Parent = folder
end
fs.writeFile("assets/roblox/Wraps.rbxm", roblox.serializeModel({ folder }))
print(`Wraps.rbxm: {#files} pictures, {bytes // 1024} KB`)
