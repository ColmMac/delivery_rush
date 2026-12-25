--!strict
--[[
	The game's own two icon sets (tools/icons):

	"car"   a small coloured model, rendered in Blender. For pictures of things: parcels, rewards, shop items.
	"@car"  a flat white silhouette, tinted with ImageColor3. For menus, buttons, the garage and prompts.

	Each set is one sheet that travels inside the place file and is unpacked once, so nothing has to be uploaded. In a
	published game that needs "Allow Mesh / Image APIs" in Experience Settings > Security, or Icons.png and Glyphs.png
	(in assets/roblox) uploaded and their ids put below. Without either, a flat icon falls back to the coloured one,
	and a coloured one to a plain symbol.
]]
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = {}

local SHEET_ID = 99823121740364
local GLYPHS_ID = 0
local CELL, COLUMNS, WIDTH = 128, 8, 1024
local STAND_IN: { [string]: string } = {
	cash = "💵",
	coin = "💵",
	gold = "💵",
	box = "📦",
	multi = "📦",
	express = "⏱️",
	truck = "🚚",
	crown = "👑",
	fragile = "🏺",
	safe = "🔒",
	lock = "🔒",
	car = "🚗",
	ev = "🚗",
	monster = "🛻",
	gift = "🎁",
	trophy = "🏆",
	medal = "🏅",
	depot = "🏢",
	cart = "🛒",
	refresh = "🔄",
	check = "✅",
	cross = "❌",
	warn = "⚠️",
	star = "⭐",
	heart = "❤️",
	letter = "💌",
	friends = "👥",
	courier = "🛵",
	double = "💵",
	flame = "🔥",
	nitro = "🔥",
	wrench = "🔧",
	spray = "🎨",
	book = "📖",
	tag = "🏷️",
	siren = "🚨",
	flag = "🏁",
	rain = "🌧️",
	chart = "📈",
	bulb = "💡",
	raider = "😈",
	lunch = "🍱",
	burger = "🍔",
	dinner = "🍜",
	platter = "🍽️",
	coffee = "☕",
	grocery = "🛒",
	hamper = "🎁",
	shoes = "👟",
	ufo = "🛸",
}

type Sheet = { value: string, id: number, height: number, channels: number, places: { [string]: Vector2 }, content: Content?, failed: boolean }
local coloured: Sheet = { value = "Icons", id = SHEET_ID, height = 1024, channels = 4, places = {}, content = nil, failed = false }
local flat: Sheet = { value = "Glyphs", id = GLYPHS_ID, height = 768, channels = 1, places = {}, content = nil, failed = false }
-- Drawn since Icons.png was last uploaded, so these come from the copy in the place file. After uploading it again and
-- putting the new id in SHEET_ID, empty this list.
local LATER: { [string]: boolean } = { ufo = true, double = true }
local later: Sheet = { value = "Icons", id = 0, height = 1024, channels = 4, places = {}, content = nil, failed = false }
local waiting: { [ImageLabel]: boolean } = {}

-- True once the picture is as good as it is going to get
local function apply(image: ImageLabel): boolean
	local name = image:GetAttribute("Icon") :: string
	local old = image:FindFirstChild("StandIn")
	if old then
		old:Destroy()
	end
	local sheet = coloured
	if name:sub(1, 1) == "@" then
		name = name:sub(2)
		sheet = if flat.failed then coloured else flat
	elseif SHEET_ID > 0 and LATER[name] then
		sheet = later
	end
	if sheet.failed then
		local symbol = Instance.new("TextLabel")
		symbol.Name = "StandIn"
		symbol.BackgroundTransparency = 1
		symbol.Size = UDim2.fromScale(1, 1)
		symbol.TextScaled = true
		symbol.TextColor3 = Color3.new(1, 1, 1)
		symbol.Text = STAND_IN[name] or "•"
		symbol.Parent = image
		return true
	elseif not sheet.content then
		return false
	elseif sheet.places[name] then
		image.ImageContent = sheet.content
		image.ImageRectOffset = sheet.places[name]
		image.ImageRectSize = Vector2.new(CELL, CELL)
	end
	return true
end

function Icons.set(image: ImageLabel, name: string)
	if image:GetAttribute("Icon") ~= name then
		image:SetAttribute("Icon", name)
		waiting[image] = if apply(image) then nil else true
	end
end

-- An empty picture box holding one icon; the caller sets Position, Size and Parent
function Icons.new(name: string): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Picture"
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.ScaleType = Enum.ScaleType.Fit
	Icons.set(image, name)
	return image
end

-- The sheet holds each colour channel in turn, every pixel as the difference from the one to its left
local function unpack(value: StringValue, height: number, channels: number): Content
	local packed = EncodingService:Base64Decode(buffer.fromstring(value.Value))
	local data = EncodingService:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	local pixels = buffer.create(WIDTH * height * 4)
	if channels == 1 then
		buffer.fill(pixels, 0, 255) -- white, and only the opacity comes from the sheet
	end
	local at, started = 0, os.clock()
	for channel = 4 - channels, 3 do
		for y = 0, height - 1 do
			local v, out = 0, y * WIDTH * 4 + channel
			for _ = 1, WIDTH do
				v = (v + buffer.readu8(data, at)) % 256
				buffer.writeu8(pixels, out, v)
				at += 1
				out += 4
			end
			if os.clock() - started > 0.012 then
				task.wait()
				started = os.clock()
			end
		end
	end
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(WIDTH, height) })
	assert(image, "no memory for the icon sheet")
	image:WritePixelsBuffer(Vector2.zero, image.Size, pixels)
	-- a fixed copy takes far less of a phone's memory budget
	local ok, result, content = pcall(function()
		return AssetService:CreateDataModelContentAsync(Content.fromObject(image))
	end)
	if ok and result == Enum.CreateContentResult.Success then
		image:Destroy()
		return content
	end
	return Content.fromObject(image)
end

-- The flat version of an icon where there is one
function Icons.flat(name: string): string
	local names = `\32{ReplicatedStorage.Assets.Glyphs:GetAttribute("Names")} `
	return if names:find(` {name} `, 1, true) then `@{name}` else name
end

-- Every icon there is; the flat ones start with "@"
function Icons.names(): { string }
	local names = (ReplicatedStorage.Assets.Icons:GetAttribute("Names") :: string):split(" ")
	for _, name in (ReplicatedStorage.Assets.Glyphs:GetAttribute("Names") :: string):split(" ") do
		table.insert(names, `@{name}`)
	end
	return names
end

local function load(sheet: Sheet)
	local value = ReplicatedStorage:WaitForChild("Assets"):WaitForChild(sheet.value) :: StringValue
	for i, name in (value:GetAttribute("Names") :: string):split(" ") do
		sheet.places[name] = Vector2.new((i - 1) % COLUMNS * CELL, (i - 1) // COLUMNS * CELL)
	end
	if sheet.id > 0 then
		sheet.content = Content.fromAssetId(sheet.id)
	else
		local ok, result = pcall(unpack, value, sheet.height, sheet.channels)
		if ok then
			sheet.content = result
		else
			sheet.failed = true
			warn(`[Icons] {sheet.value} replaced by plainer ones. In a published game, turn on "Allow Mesh / Image APIs". ({result})`)
		end
	end
	for image in table.clone(waiting) do
		if apply(image) then
			waiting[image] = nil
		end
	end
end

function Icons.start()
	task.spawn(load, coloured)
	task.spawn(load, flat)
	if SHEET_ID > 0 and next(LATER) then
		task.spawn(load, later)
	end
end

return Icons
