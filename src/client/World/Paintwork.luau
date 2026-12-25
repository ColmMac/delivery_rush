--!strict
--[[
	Draws car wraps on this player's device.

	The server only notes on a car's paint which wrap it has (StyleConfig). Here the wrap's picture is unpacked, given its
	colours and laid over the paint as a SurfaceAppearance, so the paint shows through its gaps and any paint colour goes with
	any wrap. A finished picture is shared by every car that wears it.

	Animated wraps have a second, small picture of when each spot lights up. A few times a second that is turned into a picture
	of how bright each spot is now, which the engine multiplies with the wrap. The wrap itself is never drawn again, and all
	cars with the same one share the lights, so this costs about a millisecond per design in sight. Menus show them still.

	A published game needs "Allow Mesh / Image APIs" in Experience Settings > Security. Without it cars show plain paint.
]]
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Quality = require(script.Parent.Quality)
local StyleConfig = require(ReplicatedStorage:WaitForChild("Shared").StyleConfig)

local Paintwork = {}

local WIDTH, HEIGHT = 1024, 512
-- Finished skins to remember. The pictures stay editable, which is the only kind a game may use for this, and a device only has
-- so much room for those: 2 MB for a car on the road, a quarter of that in the menus.
local KEEP, KEEP_SMALL = 6, 26

local GLOW_WIDTH, GLOW_HEIGHT = 256, 128
local DIM, STRENGTH = 0.4, 9 -- how dark the lights are drawn when out, and how far the glow lifts them
local FAR = 260 -- studs from the camera at which the lights stop moving

type Glow = { image: EditableImage, content: Content, when: buffer, moves: any, drawn: number }
local glows: { [string]: Glow } = {} -- by drawing
local stills: { [string]: Content } = {}
local wearing: { [BasePart]: string } = {} -- cars out in the world with an animated wrap, by drawing

type Skin = { made: SurfaceAppearance?, failed: boolean, at: number }
local skins: { [string]: Skin } = {} -- by wrap and its colours
local solids: { [number]: Content } = {}
local waiting: { [BasePart]: boolean } = {}
local working = 0
local warned = false

local function editable(size: Vector2, pixels: buffer): EditableImage
	local made = AssetService:CreateEditableImage({ Size = size })
	assert(made, "no room for another picture")
	made:WritePixelsBuffer(Vector2.zero, size, pixels)
	return made
end

local function image(size: Vector2, pixels: buffer): Content
	return Content.fromObject(editable(size, pixels))
end

local function unpack(name: string): buffer
	local store = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Wraps"):WaitForChild(name) :: StringValue
	return EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(store.Value)), Enum.CompressionAlgorithm.Zstd)
end

local function pack(color: Color3, alpha: number): number
	return bit32.bor(
		math.round(color.R * 255),
		bit32.lshift(math.round(color.G * 255), 8),
		bit32.lshift(math.round(color.B * 255), 16),
		bit32.lshift(math.round(alpha * 255), 24)
	)
end

local function solid(value: number): Content -- one colour all over
	local pixels = buffer.create(8 * 8 * 4)
	for i = 0, 63 do
		buffer.writeu32(pixels, i * 4, value)
	end
	return image(Vector2.new(8, 8), pixels)
end

-- One byte a pixel: how much it covers the paint in the low four bits, which colour in the high four.
-- step 2 makes a picture half as wide and high.
local function compose(art: string, ramp: { Color3 }, step: number, dim: number): Content
	local data = unpack(art)
	local lookup = buffer.create(256 * 4)
	for byte = 0, 255 do
		local at = byte // 16 / 15 * (#ramp - 1)
		local i = math.min(math.floor(at), #ramp - 2)
		local color = ramp[i + 1]:Lerp(ramp[i + 2], at - i)
		color = color:Lerp(Color3.new(), (1 - dim) * math.min(1, byte // 16 / 4)) -- all but the dark body waits for its light
		buffer.writeu32(lookup, byte * 4, pack(color, byte % 16 / 15))
	end
	local size = Vector2.new(WIDTH // step, HEIGHT // step)
	local pixels = buffer.create(size.X * size.Y * 4)
	local started, out = os.clock(), 0
	for y = 0, HEIGHT - 1, step do
		for i = y * WIDTH, y * WIDTH + WIDTH - 1, step do
			local byte = buffer.readu8(data, i)
			if step == 2 then -- the colour that covers most, and how much all four cover
				local b, c, d = buffer.readu8(data, i + 1), buffer.readu8(data, i + WIDTH), buffer.readu8(data, i + WIDTH + 1)
				local cover = (byte % 16 + b % 16 + c % 16 + d % 16 + 2) // 4
				local most = if b % 16 > byte % 16 then b else byte
				most = if c % 16 > most % 16 then c else most
				most = if d % 16 > most % 16 then d else most
				byte = most - most % 16 + cover
			end
			buffer.writeu32(pixels, out, buffer.readu32(lookup, byte * 4))
			out += 4
		end
		if os.clock() - started > 0.008 then
			task.wait()
			started = os.clock()
		end
	end
	return image(size, pixels)
end

local function solidOnce(value: number): Content
	solids[value] = solids[value] or solid(value)
	return solids[value]
end

local function grey(value: number): Content
	local v = math.round(value * 255)
	return solidOnce(bit32.bor(v, v * 256, v * 65536, 0xFF000000))
end

-- How bright a spot is, 0 to 1. `spot` is its byte in the glow picture, see tools/wraps/build.py
local function brightness(moves: any, spot: number, now: number): number
	if spot == 0 then
		return 0
	elseif moves.moves == "chase" then -- a bright front with a tail behind it
		return math.exp(-moves.tail * ((now * moves.speed - (spot - 1) / 254) % 1))
	elseif moves.moves == "flow" then -- slow waves
		return moves.rest + (1 - moves.rest) * (0.5 + 0.5 * math.cos((now * moves.speed - (spot - 1) / 254) * math.pi * 2)) ^ 2
	elseif moves.moves == "bars" then -- sixteen columns that jump up and down
		local column, height = (spot - 1) // 16, (spot - 1) % 16
		local level = 0.5 + 0.28 * math.sin(now * 5.1 + column * 2.4) + 0.22 * math.sin(now * 8.3 + column * 1.3)
		return if height < 1 + level * 13 then 0.85 else 0.03
	end
	-- "strike": four bolts in turn, each racing along the car and then fading out
	local bolt, along = (spot - 1) // 64, (spot - 1) % 64 / 63
	local since = (now + bolt * 0.71) % 2.6
	if along > since / 0.18 then
		return 0
	end
	return math.exp(-since * 2.2) -- no flicker: fast flashing can make some people ill
end

local lights, frame = buffer.create(256 * 4), buffer.create(GLOW_WIDTH * GLOW_HEIGHT * 4)
local function light(moves: any, when: buffer, now: number): buffer
	for spot = 0, 255 do
		local v = math.round(math.clamp(brightness(moves, spot, now), 0, 1) * 255)
		buffer.writeu32(lights, spot * 4, bit32.bor(v, v * 256, v * 65536, 0xFF000000))
	end
	for i = 0, GLOW_WIDTH * GLOW_HEIGHT - 1 do
		buffer.writeu32(frame, i * 4, buffer.readu32(lights, buffer.readu8(when, i) * 4))
	end
	return frame
end

local GLOW_SIZE = Vector2.new(GLOW_WIDTH, GLOW_HEIGHT)
local function glowFor(wrap: any, still: boolean): Content
	local art = wrap.art
	if still then
		stills[art] = stills[art] or image(GLOW_SIZE, light(wrap.glow, unpack(`{art}Glow`), 0.3))
		return stills[art]
	end
	if not glows[art] then
		local when = unpack(`{art}Glow`)
		local made = editable(GLOW_SIZE, light(wrap.glow, when, 0))
		glows[art] = { image = made, content = Content.fromObject(made), when = when, moves = wrap.glow, drawn = 0 }
	end
	return glows[art].content
end

-- Redraws the lights that have waited longest, at most one design a frame
local function animate()
	local now = os.clock()
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	local due: Glow? = nil
	for part, art in wearing do
		local glow = glows[art]
		if not part:IsDescendantOf(Workspace) then
			if not part:IsDescendantOf(game) then
				wearing[part] = nil
			end
		elseif glow and (not due or glow.drawn < due.drawn) and (part.Position - eye).Magnitude < FAR then
			due = glow
		end
	end
	if due and now - due.drawn >= (if Quality.level > 1 then 0.12 else 0.06) then
		due.drawn = now
		due.image:WritePixelsBuffer(Vector2.zero, GLOW_SIZE, light(due.moves, due.when, now))
	end
end

local function keyOf(part: BasePart): string
	return `{if part:GetAttribute("Small") then "small" else "full"}/{part:GetAttribute("Wrap")}`
end

local function wrapOf(part: BasePart): any
	local wrap = part:GetAttribute("Wrap")
	return if type(wrap) == "string" then StyleConfig.choice("wrap", tonumber(wrap:split("/")[1])) else nil
end

local function make(key: string): SurfaceAppearance
	local names = key:split("/") -- "full/wrap/colours"
	local still = names[1] == "small"
	local wrap = StyleConfig.choice("wrap", tonumber(names[2]))
	local tone = StyleConfig.choice("wrapTone", tonumber(names[3]))
	local ramp = if tone then tone.ramp else wrap.ramp
	if tone and wrap.glow then -- the darkest colour is the body, whatever order they come in
		ramp = table.clone(ramp)
		table.sort(ramp, function(a, b)
			return a.R * 0.3 + a.G * 0.6 + a.B * 0.1 < b.R * 0.3 + b.G * 0.6 + b.B * 0.1
		end)
	end
	-- the maps of a SurfaceAppearance can only be given while making it
	local maps: { [string]: Content } = {
		ColorMap = compose(wrap.art, ramp, if still then 2 else 1, if wrap.glow then wrap.glow.dim or DIM else 1),
		MetalnessMap = grey(0),
		RoughnessMap = grey(0.18),
	}
	if wrap.glow then
		maps.EmissiveMask = glowFor(wrap, still)
	end
	local skin = AssetService:CreateSurfaceAppearanceAsync(maps)
	skin.EmissiveStrength = if wrap.glow then wrap.glow.strength or STRENGTH else 1
	skin.Name = "Paintwork"
	skin.AlphaMode = Enum.AlphaMode.Overlay
	return skin
end

-- The skin not asked for the longest goes; cars that wear it have their own hold on the picture
local function forget(kind: string)
	local oldest, count = nil :: string?, 0
	for key, skin in skins do
		if skin.made and key:sub(1, #kind) == kind then
			count += 1
			if not oldest or skin.at < skins[oldest].at then
				oldest = key
			end
		end
	end
	if oldest and count > (if kind == "small" then KEEP_SMALL else KEEP) then
		skins[oldest] = nil
	end
end

local apply: (BasePart) -> boolean

local function begin(key: string): Skin
	local skin: Skin = { made = nil, failed = false, at = os.clock() }
	skins[key] = skin
	working += 1
	task.spawn(function()
		local ok, result = pcall(make, key)
		if ok then
			skin.made = result
		else
			skin.failed = true
			task.delay(20, function() -- there may be room again by then
				skins[key] = nil
			end)
			if not warned then
				warned = true
				warn(`[Paintwork] No wraps. In a published game, turn on "Allow Mesh / Image APIs". ({result})`)
			end
		end
		working -= 1
		for part in waiting do
			if apply(part) then
				waiting[part] = nil
			end
		end
		forget("small")
		forget("full")
	end)
	return skin
end

-- Returns true once the part looks the way it should
apply = function(part: BasePart): boolean
	local old = part:FindFirstChild("Paintwork")
	local wrap = wrapOf(part)
	wearing[part] = if wrap and wrap.glow and not part:GetAttribute("Small") then wrap.art else nil
	if wrap then
		local key = keyOf(part)
		local skin = skins[key] or begin(key)
		skin.at = os.clock()
		if skin.made then
			(skin.made:Clone() :: Instance).Parent = part
		elseif not skin.failed then
			return false -- keeps what it has until then, so a car never flashes bare
		end
	end
	if old then
		old:Destroy()
	end
	return true
end

-- Everything dressed while `work` runs is for a small picture. It must not yield.
local small = false
function Paintwork.small(work: () -> ())
	small = true
	work()
	small = false
end

function Paintwork.dress(part: BasePart)
	if small then
		part:SetAttribute("Small", true)
	end
	waiting[part] = if apply(part) then nil else true
end

-- Waits until every part of a model is finished, for a picture that is drawn once
function Paintwork.finished(model: Instance)
	local deadline = os.clock() + 4
	while os.clock() < deadline do
		local busy = false
		for part in waiting do
			busy = busy or part:IsDescendantOf(model)
		end
		if not busy then
			return
		end
		task.wait()
	end
end

-- A car dressed by the server: dress what is there now, and again whenever its look changes
function Paintwork.follow(model: Model): RBXScriptConnection
	local function dress()
		local body = model:FindFirstChild("Body")
		local paint = body and body:FindFirstChild("Paint")
		if paint and paint:IsA("BasePart") then
			Paintwork.dress(paint)
		end
	end
	dress()
	return model:GetAttributeChangedSignal("Look"):Connect(dress)
end

function Paintwork.start()
	StyleConfig.paintwork = Paintwork.dress
	RunService.Heartbeat:Connect(animate)
	task.spawn(function()
		while true do -- parts taken away while they waited
			task.wait(10)
			for part in waiting do
				if not part:IsDescendantOf(game) and working == 0 then
					waiting[part] = nil
				end
			end
		end
	end)
end

return Paintwork
