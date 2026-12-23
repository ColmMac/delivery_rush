--!strict
--[[
	The game's own icon set: small models made and rendered in Blender (tools/icons), packed on one sheet.

	The sheet travels inside the place file and is unpacked once, so nothing has to be uploaded. In a published game
	that needs "Allow Mesh / Image APIs" in Experience Settings > Security, or assets/roblox/Icons.png uploaded and its
	id put in SHEET_ID below. If neither is there, a plain symbol stands in.
]]
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = {}

local SHEET_ID = 99823121740364
local CELL, COLUMNS, WIDTH, HEIGHT = 128, 8, 1024, 1024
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
	rocket = "🚀",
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
}

local places: { [string]: Vector2 } = {}
local waiting: { [ImageLabel]: boolean } = {}
local sheet: Content? = nil
local failed = false

local function apply(image: ImageLabel)
	local name = image:GetAttribute("Icon") :: string
	local old = image:FindFirstChild("StandIn")
	if old then
		old:Destroy()
	end
	if failed then
		local symbol = Instance.new("TextLabel")
		symbol.Name = "StandIn"
		symbol.BackgroundTransparency = 1
		symbol.Size = UDim2.fromScale(1, 1)
		symbol.TextScaled = true
		symbol.TextColor3 = Color3.new(1, 1, 1)
		symbol.Text = STAND_IN[name] or "•"
		symbol.Parent = image
	elseif sheet and places[name] then
		image.ImageContent = sheet
		image.ImageRectOffset = places[name]
		image.ImageRectSize = Vector2.new(CELL, CELL)
	end
end

function Icons.set(image: ImageLabel, name: string)
	if image:GetAttribute("Icon") ~= name then
		image:SetAttribute("Icon", name)
		if sheet or failed then
			apply(image)
		end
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
	if not sheet and not failed then
		waiting[image] = true
	end
	return image
end

-- The sheet holds each colour channel in turn, every pixel as the difference from the one to its left
local function unpack(value: StringValue): Content
	local packed = EncodingService:Base64Decode(buffer.fromstring(value.Value))
	local data = EncodingService:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	local pixels = buffer.create(WIDTH * HEIGHT * 4)
	local at, started = 0, os.clock()
	for channel = 0, 3 do
		for y = 0, HEIGHT - 1 do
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
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(WIDTH, HEIGHT) })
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

-- Every icon there is
function Icons.names(): { string }
	return (ReplicatedStorage.Assets.Icons:GetAttribute("Names") :: string):split(" ")
end

function Icons.start()
	task.spawn(function()
		local value = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Icons") :: StringValue
		for i, name in (value:GetAttribute("Names") :: string):split(" ") do
			places[name] = Vector2.new((i - 1) % COLUMNS * CELL, (i - 1) // COLUMNS * CELL)
		end
		if SHEET_ID > 0 then
			sheet = Content.fromAssetId(SHEET_ID)
		else
			local ok, result = pcall(unpack, value)
			if ok then
				sheet = result
			else
				failed = true
				warn(`[Icons] Using plain symbols. In a published game, turn on "Allow Mesh / Image APIs". ({result})`)
			end
		end
		for image in waiting do
			apply(image)
		end
		table.clear(waiting)
	end)
end

return Icons
