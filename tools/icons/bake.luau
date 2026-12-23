--[[ lune run tools/icons/bake [glyphs]
	Turns build/icons/sheet.raw (written by pack.py) into assets/roblox/Icons.rbxm: one StringValue holding the
	compressed sheet, with the icon names in order. src/client/UI/Icons.luau unpacks it.
	With "glyphs" it does the same for the flat icons: glyphs.raw (written by glyphs.js) into Glyphs.rbxm. Those have
	one channel, the opacity.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local base64 = require("../cars/base64")

local flat = process.args[1] == "glyphs"
local NAME = if flat then "Glyphs" else "Icons"
local WIDTH, HEIGHT, CHANNELS = 1024, if flat then 768 else 1024, if flat then 1 else 4
local pixels = fs.readFile(if flat then "build/icons/glyphs.raw" else "build/icons/sheet.raw")
assert(#pixels == WIDTH * HEIGHT * CHANNELS)
local source = buffer.fromstring(pixels)
-- each channel on its own, as the difference from the pixel to the left: packs far smaller
local out = buffer.create(#pixels)
local at = 0
for channel = 0, CHANNELS - 1 do
	for y = 0, HEIGHT - 1 do
		local before = 0
		for x = 0, WIDTH - 1 do
			local v = buffer.readu8(source, (y * WIDTH + x) * CHANNELS + channel)
			buffer.writeu8(out, at, (v - before) % 256)
			before = v
			at += 1
		end
	end
end
local raw = buffer.tostring(out)
-- Roblox only unpacks zstd frames that state their unpacked size; lune leaves it out, so add it to the header
local packed = serde.compress("zstd", raw, 22)
local flags = packed:byte(5)
assert(bit32.band(flags, 0xE3) == 0, "unexpected zstd header")
packed = packed:sub(1, 4) .. string.char(bit32.bor(flags, 0x80)) .. packed:sub(6, 6) .. string.pack("<I4", #raw) .. packed:sub(7)

local value = roblox.Instance.new("StringValue")
value.Name = NAME
value.Value = base64(packed)
value:SetAttribute("Names", table.concat(serde.decode("json", fs.readFile(if flat then "build/icons/glyphs.json" else "build/icons/names.json")), " "))
fs.writeFile(`assets/roblox/{NAME}.rbxm`, roblox.serializeModel({ value }))
print(`{NAME}.rbxm`, #value.Value // 1024, "KB")
