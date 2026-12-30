--[[
	lune run tools/link_uploads prepare   copies the game file to build/UploadAssets.rbxl with the uploader inside
	lune run tools/link_uploads prepare build/UploadAssets.rbxl everything   the same, but sends what was uploaded before again
	lune run tools/link_uploads           copies the uploaded ids from that file into the source
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local FILE = process.args[2] or "build/UploadAssets.rbxl"

if process.args[1] == "prepare" then
	assert(not fs.isFile(FILE), `{FILE} already exists and may hold upload records; link or move it first`)
	local game = roblox.deserializePlace(fs.readFile("build/DeliveryRush.rbxl"))
	local module = roblox.Instance.new("ModuleScript")
	module.Name = "UploadAssets"
	module.Source = fs.readFile("tools/upload_assets.luau")
	module.Parent = game:GetService("ServerStorage")
	-- what was uploaded before counts as done, so only new meshes are sent
	local log, known = roblox.Instance.new("Folder"), 0
	log.Name = "UploadLog"
	local function note(key: string, id: string)
		local entry = roblox.Instance.new("StringValue")
		entry.Name, entry.Value = key, `rbxassetid://{id}`
		entry.Parent = log
		known += 1
	end
	local again = process.args[3] == "everything"
	for key, id in (if again then "" else fs.readFile("src/server/MeshIds.luau")):gmatch('%["([^"]+)"%] = (%d+)') do
		note(key, id)
	end
	local sheet = fs.readFile("src/client/UI/Icons.luau"):match("local SHEET_ID = (%d+)")
	if sheet and sheet ~= "0" and not again then
		note("Icons", sheet)
	end
	local glyphs = fs.readFile("src/client/UI/Icons.luau"):match("local GLYPHS_ID = (%d+)")
	if glyphs and glyphs ~= "0" and not again then
		note("Glyphs", glyphs)
	end
	log.Parent = module.Parent
	fs.writeFile(FILE, roblox.serializePlace(game))
	print(`made {FILE}, {known} uploaded before`)
	return
end

local game = roblox.deserializePlace(fs.readFile(FILE))
local log = game:GetService("ServerStorage"):FindFirstChild("UploadLog")
assert(log, "no uploads noted in this file; was it saved after uploading?")
local lines, sheet, glyphs, seen = {}, nil, nil, {}
for _, entry in log:GetChildren() do
	local id = entry.Value:match("^rbxassetid://(%d+)")
	assert(id, `bad entry {entry.Name}`)
	if seen[entry.Name] then
		continue -- an extra copy: the first one is used
	end
	seen[entry.Name] = true
	if entry.Name == "Icons" then
		sheet = id
	elseif entry.Name == "Glyphs" then
		glyphs = id
	else
		table.insert(lines, `\t["{entry.Name}"] = {id},`)
	end
end
table.sort(lines)
fs.writeFile(
	"src/server/MeshIds.luau",
	`--!strict\n-- Uploaded meshes, "Car/Part" -> asset id. Anything missing here is built from the data in ServerStorage.\nreturn \{\n{table.concat(
		lines,
		"\n"
	)}\n} :: \{ [string]: number }\n`
)
if sheet then
	local source, count = fs.readFile("src/client/UI/Icons.luau"):gsub("local SHEET_ID = %d+", `local SHEET_ID = {sheet}`)
	assert(count == 1, "SHEET_ID line not found")
	fs.writeFile("src/client/UI/Icons.luau", source)
end
if glyphs then
	local source, count = fs.readFile("src/client/UI/Icons.luau"):gsub("local GLYPHS_ID = %d+", `local GLYPHS_ID = {glyphs}`)
	assert(count == 1, "GLYPHS_ID line not found")
	fs.writeFile("src/client/UI/Icons.luau", source)
end
print(`linked {#lines} meshes, icon sheet {if sheet then "linked" else "missing"}`)
