--!strict
--[[
	Everything a player can change about how a car looks, and the code that puts it on a model.

	A style is a small table saved per car, e.g. { paint = "d63430", finish = 2, wheels = "Wire" }. Colours are
	six hex digits so any custom colour can be stored; missing entries mean "as it left the factory".
	The server uses `clean` on whatever a client sends, then `apply` on the car. Previews use `apply` too.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KitFits = require(script.Parent.KitFits)
local PaintConfig = require(script.Parent.PaintConfig)
local VehicleGeometry = require(script.Parent.VehicleGeometry)

export type Style = { [string]: string | number }
export type Slot = { key: string, name: string, cost: number, kind: "color" | "choice", choices: { any }? }

local StyleConfig = {}

StyleConfig.Slots = {
	{ key = "paint", name = "Paint", cost = 250, kind = "color" },
	{
		key = "finish",
		name = "Finish",
		cost = 400,
		kind = "choice",
		choices = {
			{ name = "Gloss", reflect = 0.06, material = Enum.Material.SmoothPlastic },
			{ name = "Matte", reflect = 0, material = Enum.Material.Plastic },
			{ name = "Metallic", reflect = 0.16, material = Enum.Material.SmoothPlastic },
			{ name = "Chrome", reflect = 0.42, material = Enum.Material.Metal },
			-- earned, see UnlockConfig; saves store the position in this list, so only ever add at the end
			{ name = "Foil", reflect = 0.12, material = Enum.Material.Foil },
			{ name = "Tread", reflect = 0.08, material = Enum.Material.DiamondPlate },
			{ name = "Frosted", reflect = 0.2, material = Enum.Material.Glass },
		},
	},
	{ key = "accent", name = "Second colour", cost = 200, kind = "color" }, -- only on cars that have one
	{
		key = "wheels",
		name = "Wheels",
		cost = 600,
		kind = "choice",
		choices = {
			{ name = "Steel" },
			{ name = "Five" },
			{ name = "Multi" },
			{ name = "Twin" },
			{ name = "Dish" },
			{ name = "Turbine" },
			{ name = "Wire" },
			{ name = "Disc" },
			{ name = "Rugged" },
		},
	},
	{ key = "rim", name = "Wheel colour", cost = 200, kind = "color" },
	{
		key = "tint",
		name = "Windows",
		cost = 300,
		kind = "choice",
		choices = {
			{ name = "Smoke", color = Color3.fromRGB(22, 29, 40), clear = 0.4 },
			{ name = "Limo", color = Color3.fromRGB(6, 7, 9), clear = 0.1 },
			{ name = "Ice", color = Color3.fromRGB(120, 168, 200), clear = 0.5 },
			{ name = "Gold", color = Color3.fromRGB(150, 108, 38), clear = 0.35 },
			{ name = "Ember", color = Color3.fromRGB(120, 34, 30), clear = 0.35 },
			{ name = "Violet", color = Color3.fromRGB(74, 44, 130), clear = 0.35 },
			{ name = "Emerald", color = Color3.fromRGB(18, 92, 66), clear = 0.35 },
			{ name = "Amber", color = Color3.fromRGB(214, 128, 20), clear = 0.4 }, -- earned, as above
			{ name = "Neon pink", color = Color3.fromRGB(226, 48, 150), clear = 0.4 },
			{ name = "Aqua", color = Color3.fromRGB(30, 190, 200), clear = 0.4 },
		},
	},
	{ key = "glow", name = "Underglow", cost = 1500, kind = "color" },
	-- body kits: `model` is a template in ReplicatedStorage.Assets.Parts, made by tools/parts
	{
		key = "spoiler",
		name = "Spoiler",
		cost = 800,
		kind = "choice",
		choices = {
			{ name = "Lip", model = "SpoilerLip", cost = 400 },
			{ name = "Ducktail", model = "SpoilerDucktail", cost = 900 },
			{ name = "Street wing", model = "SpoilerStreet", cost = 1600 },
			{ name = "GT wing", model = "SpoilerGT", cost = 3500 },
			{ name = "Swan neck", model = "SpoilerSwan", cost = 6000 },
		},
	},
	{
		key = "bumper",
		name = "Bumper",
		cost = 800,
		kind = "choice",
		choices = {
			{ name = "Street lip", model = "BumperStreet", cost = 700 },
			{ name = "Race splitter", model = "BumperRace", cost = 1800 },
			{ name = "Time attack", model = "BumperAttack", cost = 4000 },
		},
	},
	{
		key = "skirts",
		name = "Skirts",
		cost = 800,
		kind = "choice",
		choices = {
			{ name = "Street", model = "SkirtsStreet", cost = 600 },
			{ name = "Race", model = "SkirtsRace", cost = 1500 },
			{ name = "Vented", model = "SkirtsVented", cost = 3200 },
		},
	},
	{
		key = "topper",
		name = "Hats",
		cost = 800,
		kind = "choice",
		choices = {
			{ name = "Traffic cone", model = "TopperCone", cost = 300 },
			{ name = "Taxi sign", model = "TopperTaxi", cost = 600 },
			{ name = "Party hat", model = "TopperParty", cost = 900 },
			{ name = "Cat ears", model = "TopperCat", cost = 1400 },
			{ name = "Propeller cap", model = "TopperPropeller", cost = 2200 },
			{ name = "Rubber duck", model = "TopperDuck", cost = 3500 },
			{ name = "Halo", model = "TopperHalo", cost = 7500 },
			{ name = "Crown", model = "TopperCrown", cost = 15000 },
		},
	},
} :: { Slot }

StyleConfig.ByKey = {} :: { [string]: Slot }
for _, slot in StyleConfig.Slots do
	StyleConfig.ByKey[slot.key] = slot
end

-- The bright colours that suit a neon tube
StyleConfig.GlowColors = {
	Color3.fromRGB(60, 225, 255),
	Color3.fromRGB(40, 90, 255),
	Color3.fromRGB(160, 60, 255),
	Color3.fromRGB(255, 50, 170),
	Color3.fromRGB(255, 45, 45),
	Color3.fromRGB(255, 130, 30),
	Color3.fromRGB(255, 225, 60),
	Color3.fromRGB(70, 255, 90),
	Color3.fromRGB(25, 235, 160),
	Color3.fromRGB(255, 255, 255),
}

-- A value this slot accepts, or nil. "" always means "back to factory".
function StyleConfig.clean(key: unknown, value: unknown): (string | number)?
	local slot = if type(key) == "string" then StyleConfig.ByKey[key] else nil
	if not slot then
		return nil
	end
	if value == "" then
		return ""
	elseif slot.kind == "color" then
		return if type(value) == "string" and #value == 6 and value:match("^%x+$") then value:lower() else nil
	end
	local choices = slot.choices :: { any }
	return if type(value) == "number" and value == value and value % 1 == 0 and choices[value] then value else nil
end

-- Rebuilds a stored style, dropping anything unknown
function StyleConfig.cleanAll(raw: unknown): Style
	local out: Style = {}
	if type(raw) == "table" then
		for key, value in raw :: any do
			local good = StyleConfig.clean(key, value)
			if good and good ~= "" then
				out[key] = good
			end
		end
	end
	return out
end

-- What one value of a slot costs. Taking something off is free.
function StyleConfig.cost(key: string, value: (string | number)?): number
	local slot = StyleConfig.ByKey[key]
	if not value or value == "" then
		return 0
	end
	local option = if type(value) == "number" and slot.choices then slot.choices[value] else nil
	return if option and option.cost then option.cost else slot.cost
end

-- What changing `current` into `wanted` costs, and the slots that differ
function StyleConfig.price(current: Style, wanted: Style): (number, { string })
	local cost, changed = 0, {}
	for _, slot in StyleConfig.Slots do
		if (current[slot.key] or "") ~= (wanted[slot.key] or "") then
			table.insert(changed, slot.key)
			cost += StyleConfig.cost(slot.key, wanted[slot.key])
		end
	end
	return cost, changed
end

function StyleConfig.has(id: string, key: string): boolean
	if key == "accent" then
		return VehicleGeometry[id].accent
	elseif key == "spoiler" then
		return not KitFits[id].wing -- some cars leave the factory with one
	elseif key == "topper" then
		return not VehicleGeometry[id].open -- needs a roof to sit on
	end
	return true
end

function StyleConfig.fromPaintIndex(index: unknown): string?
	local paint = if type(index) == "number" then PaintConfig[index] else nil
	return if paint then paint.color:ToHex() else nil
end

local function color(value: (string | number)?): Color3?
	if type(value) ~= "string" then
		return nil
	end
	local ok, result = pcall(Color3.fromHex, value)
	return if ok then result else nil
end

local function choice(key: string, value: (string | number)?): any
	return if type(value) == "number" then (StyleConfig.ByKey[key].choices :: { any })[value] else nil
end

-- Swaps the rims for another design, keeping each one fixed to its tyre
local function fitWheels(model: Model, id: string, name: string)
	local rims = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Rims")
	local source = rims and rims:FindFirstChild(name)
	local wheels = model:FindFirstChild("Wheels")
	if not source or not source:IsA("BasePart") or not wheels then
		return
	end
	local g = VehicleGeometry[id]
	local scale = Vector3.new(g.tyre, g.wheel, g.wheel)
	for _, wheel in wheels:GetChildren() do
		local tyre, old = wheel:FindFirstChild("Tyre") :: BasePart?, wheel:FindFirstChild("Rim") :: BasePart?
		if tyre and old and old:GetAttribute("Design") ~= name then
			local new = source:Clone()
			new.Name = "Rim"
			new.Size = source.Size * scale
			new.CFrame = tyre.CFrame * CFrame.new(source.Position * scale)
			new.Color, new.Material, new.Reflectance = old.Color, old.Material, old.Reflectance
			new.Anchored = old.Anchored
			new:SetAttribute("Design", name)
			new:SetAttribute("Factory", old:GetAttribute("Factory"))
			old:Destroy()
			new.Parent = wheel
			if tyre:FindFirstChild("Hub") then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = tyre, new
				weld.Parent = new
			end
		end
	end
end

-- Neon tubes along the sills and a soft pool of light on the road
local function fitGlow(model: Model, id: string, tone: Color3?)
	local old = model:FindFirstChild("Underglow")
	if old and tone and old:GetAttribute("Tone") == tone then
		return
	elseif old then
		old:Destroy()
	end
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	if not tone or not chassis then
		return
	end
	local g = VehicleGeometry[id]
	local folder = Instance.new("Model")
	folder.Name = "Underglow"
	folder:SetAttribute("Tone", tone)
	local pivot = model:GetPivot()
	local function part(size: Vector3, at: Vector3): Part
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = pivot * CFrame.new(at)
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, true, false
		p.Material, p.Color = Enum.Material.Neon, tone
		p.Anchored = false
		p.Parent = folder
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = chassis, p
		weld.Parent = p
		return p
	end
	local from, to = g.axles[1] + g.wheel / 2 + 0.7, g.axles[2] - g.wheel / 2 - 0.7
	local y, x = g.clearance - 0.02, g.width / 2 - 0.75
	for _, side in { -1, 1 } do
		part(Vector3.new(0.14, 0.14, to - from), Vector3.new(side * x, y, (from + to) / 2))
	end
	part(Vector3.new(x * 1.5, 0.14, 0.14), Vector3.new(0, y, g.front + 1.1))
	part(Vector3.new(x * 1.5, 0.14, 0.14), Vector3.new(0, y, g.back - 1.1))

	local reach = 2.4
	local pool = part(Vector3.new(g.width + reach * 2, 0.05, g.length + reach * 2), Vector3.new(0, 0.2, (g.front + g.back) / 2))
	pool.Transparency = 1
	pool.Name = "Pool"
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 10
	gui.LightInfluence = 0
	gui.Brightness = 2.5
	gui.MaxDistance = 260
	local rings = 7
	for i = 1, rings do -- stacked rounded sheets fade out towards the edge
		local sheet = Instance.new("Frame")
		local inset = (i - 1) / rings * reach * 20
		sheet.AnchorPoint = Vector2.new(0.5, 0.5)
		sheet.Position = UDim2.fromScale(0.5, 0.5)
		sheet.Size = UDim2.new(1, -inset, 1, -inset)
		sheet.BackgroundColor3 = tone
		sheet.BackgroundTransparency = 0.88
		sheet.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 34)
		corner.Parent = sheet
		sheet.Parent = gui
	end
	gui.Parent = pool
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows = tone, 2.5, 14, false
	light.Parent = pool
	folder.Parent = model
end

-- Where a kit goes on this car, as frames relative to the model's pivot, and how it is stretched to fit
local function kitPlaces(id: string, key: string): ({ CFrame }, Vector3)
	local g, fit = VehicleGeometry[id], KitFits[id]
	if key == "spoiler" then
		return { CFrame.new(fit.tail) }, Vector3.new(g.width * 0.84, 1, 1)
	elseif key == "bumper" then
		return { CFrame.new(0, g.clearance - 0.02, g.front - 0.12) }, Vector3.new(fit.nose, 1, 1)
	elseif key == "skirts" then
		local from, to = g.axles[1] + g.wheel / 2 + 0.35, g.axles[2] - g.wheel / 2 - 0.35
		local x, y, z = g.width / 2 - 0.45, g.clearance, (from + to) / 2
		return { CFrame.new(x, y, z), CFrame.new(-x, y, z) * CFrame.Angles(0, math.pi, 0) }, Vector3.new(1, 1, to - from)
	end
	return { CFrame.new(0, fit.roof.Y - 0.06, math.min(fit.roof.Z, 2)) }, Vector3.one * (g.width / 7)
end

-- Bolts a spoiler, bumper, skirts or hat on, in the car's own colours
local function fitKit(model: Model, id: string, key: string, option: any)
	local label = `Kit_{key}`
	local old = model:FindFirstChild(label)
	if old and (not option or old:GetAttribute("Design") ~= option.model) then
		old:Destroy()
		old = nil
	end
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	local body = model:FindFirstChild("Body")
	local templates = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Parts")
	local source = option and templates and templates:FindFirstChild(option.model)
	if not option or not chassis or not body or not source then
		return
	end
	local kit = old
	if not kit then
		local folder = Instance.new("Model")
		folder.Name = label
		folder:SetAttribute("Design", option.model)
		local places, scale = kitPlaces(id, key)
		local pivot = model:GetPivot()
		for _, place in places do
			for _, piece in source:GetChildren() do
				if piece:IsA("BasePart") then
					local part = piece:Clone()
					part.Size = piece.Size * scale
					part.CFrame = pivot * place * CFrame.new(piece.Position * scale)
					part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
					local weld = Instance.new("WeldConstraint")
					weld.Part0, weld.Part1 = chassis, part
					weld.Parent = part
					part.Parent = folder
				end
			end
		end
		folder.Parent = model
		kit = folder
	end
	local paint = body:FindFirstChild("Paint") :: BasePart?
	local accent = (body:FindFirstChild("Accent") or paint) :: BasePart?
	for _, part in (kit :: Instance):GetChildren() do
		local like = if part.Name == "Paint" then paint elseif part.Name == "Accent" then accent else nil
		if like and part:IsA("BasePart") then
			part.Color, part.Material, part.Reflectance = like.Color, like.Material, like.Reflectance
		end
	end
end

-- Dresses a model cloned from the templates. Calling it again with a changed style is fine.
function StyleConfig.apply(model: Model, id: string, style: Style?)
	local s: Style = style or {}
	local body = model:FindFirstChild("Body")
	local finish, tint = choice("finish", s.finish), choice("tint", s.tint)
	local paints = { Paint = color(s.paint), Accent = color(s.accent), Glass = tint and tint.color }
	for _, item in if body then body:GetChildren() else {} do
		if item:IsA("BasePart") and (item.Name == "Paint" or item.Name == "Accent" or item.Name == "Glass") then
			-- remember how it left the factory, so every part of a style can be taken off again
			if not item:GetAttribute("Factory") then
				item:SetAttribute("Factory", item.Color)
				item:SetAttribute("FactoryShine", item.Reflectance)
				item:SetAttribute("FactoryClear", item.Transparency)
			end
			item.Color = paints[item.Name] or item:GetAttribute("Factory") :: Color3
			if item.Name == "Glass" then
				item.Transparency = if tint then tint.clear else item:GetAttribute("FactoryClear") :: number
			else
				item.Material = if finish then finish.material else Enum.Material.SmoothPlastic
				item.Reflectance = if finish then finish.reflect else item:GetAttribute("FactoryShine") :: number
			end
		end
	end
	local wheels = choice("wheels", s.wheels)
	fitWheels(model, id, if wheels then wheels.name else VehicleGeometry[id].rim)
	local rim = color(s.rim)
	local wheelModels = model:FindFirstChild("Wheels")
	for _, wheel in if wheelModels then wheelModels:GetChildren() else {} do
		local part = wheel:FindFirstChild("Rim")
		if part and part:IsA("BasePart") then
			if not part:GetAttribute("Factory") then
				part:SetAttribute("Factory", part.Color)
			end
			part.Color = rim or part:GetAttribute("Factory") :: Color3
		end
	end
	fitGlow(model, id, color(s.glow))
	local function kits()
		for _, key in { "spoiler", "bumper", "skirts", "topper" } do
			fitKit(model, id, key, if StyleConfig.has(id, key) then choice(key, s[key]) else nil)
		end
	end
	local templates = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Parts")
	local wanted = s.spoiler or s.bumper or s.skirts or s.topper
	if wanted and templates and not templates:GetAttribute("Kits") then
		-- the server has only just started and is still making these shapes
		task.spawn(function()
			templates:GetAttributeChangedSignal("Kits"):Wait()
			if model.Parent then
				kits()
			end
		end)
	else
		kits()
	end
end

return StyleConfig
