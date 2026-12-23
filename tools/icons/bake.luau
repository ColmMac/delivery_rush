--[[ lune run tools/icons/bake
	Turns build/icons/sheet.raw (written by pack.py) into assets/roblox/Icons.rbxm: one StringValue holding the
	compressed sheet, with the icon names in order. src/client/UI/Icons.luau unpacks it.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local base64 = require("../cars/base64")

local WIDTH, HEIGHT = 1024, 1024
local pixels = fs.readFile("build/icons/sheet.raw")
assert(#pixels == WIDTH * HEIGHT * 4)
local source = buffer.fromstring(pixels)
-- each channel on its own, as the difference from the pixel to the left: packs far smaller
local out = buffer.create(#pixels)
local at = 0
for channel = 0, 3 do
	for y = 0, HEIGHT - 1 do
		local before = 0
		for x = 0, WIDTH - 1 do
			local v = buffer.readu8(source, (y * WIDTH + x) * 4 + channel)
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
value.Name = "Icons"
value.Value = base64(packed)
value:SetAttribute("Names", table.concat(serde.decode("json", fs.readFile("build/icons/names.json")), " "))
fs.writeFile("assets/roblox/Icons.rbxm", roblox.serializeModel({ value }))
print("Icons.rbxm", #value.Value // 1024, "KB")
