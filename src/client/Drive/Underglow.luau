--!strict
--[[
	The light under a car. StyleConfig hangs four small lamps beneath the body, which really light the road and the sills. This
	adds the soft spill on the ground: one blurred picture laid flat on the road below, not fixed to the car, so it follows
	kerbs and hills and fades when the car leaves the ground.

	The picture is drawn here once. A published game needs "Allow Mesh / Image APIs" for it; without it the lamps do the work.
]]
local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StyleConfig = require(Shared.StyleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)

local CarEffects = require(script.Parent.CarEffects)

local Underglow = {}

local REACH = 4.2 -- how far the light spills past the body, in studs
local HIGH = 5 -- off the ground by this much, it no longer reaches
local FADE = 3.2 -- how quickly it dies away from the sills; higher keeps it closer in
local WIDE, LONG = 7, 16 -- the car the picture is drawn for; others stretch it a little
local STRENGTH, DAY = 0.75, 0.66 -- how solid the light is at night, and the share of that left in daylight
local WHITE = Color3.new(1, 1, 1)
local STARS = {
	{ 0.12, 0.2 },
	{ 0.17, 0.46 },
	{ 0.11, 0.7 },
	{ 0.2, 0.9 },
	{ 0.36, 0.08 },
	{ 0.62, 0.1 },
	{ 0.85, 0.16 },
	{ 0.88, 0.4 },
	{ 0.83, 0.62 },
	{ 0.89, 0.84 },
	{ 0.66, 0.94 },
	{ 0.4, 0.92 },
}

type Spill = { sheet: Part, light: ImageLabel, option: any, tone: Color3, strength: number, lamps: { PointLight }, height: number }
-- By the folder StyleConfig made. Not a weak table: Roblox forgets those entries while the car is still there, and each time
-- another light would be laid on top of the last
local spills: { [Instance]: Spill } = {}

-- How bright the ground is at a point, 0 to 1, measured from the middle of the car: full under it, then dying away
function Underglow.falloff(x: number, z: number): number
	local round = 1.8
	local dx, dz = math.abs(x) - (WIDE / 2 - 0.5 - round), math.abs(z) - (LONG / 2 - 0.5 - round)
	local out = math.sqrt(math.max(dx, 0) ^ 2 + math.max(dz, 0) ^ 2) + math.min(math.max(dx, dz), 0) - round
	local share = math.clamp(1 - out / (REACH + 0.5), 0, 1)
	local faint = math.exp(-FADE)
	return (math.exp(-FADE * (1 - share)) - faint) / (1 - faint)
end

local picture: Content? = nil
local tried = false
local keep: any = nil -- the drawing lives as long as something holds on to it
local function spillPicture(): Content?
	if not tried then
		tried = true
		local w, h = 96, 160
		local ok, problem = pcall(function()
			local pixels = buffer.create(w * h * 4)
			for y = 0, h - 1 do
				for x = 0, w - 1 do
					local solid = Underglow.falloff(((x + 0.5) / w - 0.5) * (WIDE + REACH * 2), ((y + 0.5) / h - 0.5) * (LONG + REACH * 2))
					buffer.writeu32(pixels, (y * w + x) * 4, 0xFFFFFF + math.floor(solid * 255 + 0.5) * 0x1000000)
				end
			end
			keep = AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
			assert(keep, "no memory for it")
			keep:WritePixelsBuffer(Vector2.zero, keep.Size, pixels)
			picture = Content.fromObject(keep)
		end)
		if not ok then
			warn(`[Underglow] lamps only. In a published game, turn on "Allow Mesh / Image APIs". ({problem})`)
		end
	end
	return picture
end

local function lay(folder: Instance, id: string, option: any): Spill
	local g = VehicleGeometry[id]
	local sheet = Instance.new("Part")
	sheet.Name = "Spill"
	sheet.Anchored, sheet.CanCollide, sheet.CanQuery, sheet.CanTouch, sheet.CastShadow = true, false, false, false, false
	sheet.Transparency = 1
	sheet.Size = Vector3.new(g.width + REACH * 2, 0.05, g.length + REACH * 2)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 12
	gui.LightInfluence, gui.Brightness = 0, 1
	gui.MaxDistance = 200
	local light = Instance.new("ImageLabel")
	light.Name = "Light"
	light.BackgroundTransparency, light.ImageTransparency = 1, 1
	light.Size = UDim2.fromScale(1, 1)
	local content = spillPicture()
	if content then
		(light :: any).ImageContent = content
	end
	if option and option.flow then
		local blend = Instance.new("UIGradient")
		blend.Color = CarEffects.sequence(option.colors)
		blend.Parent = light
		for i, at in if option.flow.stars and content then STARS else {} do
			local star = Instance.new("ImageLabel") -- a soft glint, from the same picture
			star.Name = "Star"
			star.AnchorPoint = Vector2.new(0.5, 0.5)
			star.Position, star.Size = UDim2.fromScale(at[1], at[2]), UDim2.fromOffset(3 + i % 3, 3 + i % 3)
			star.BackgroundTransparency, star.ZIndex = 1, 3
			(star :: any).ImageContent = content
			star:SetAttribute("Beat", i)
			star.Parent = gui
		end
	end
	light.Parent = gui
	gui.Parent = sheet
	sheet.Parent = folder
	local lamps = {}
	for _, object in folder:GetDescendants() do
		if object:IsA("PointLight") then
			table.insert(lamps, object)
		end
	end
	return { sheet = sheet, light = light, option = option, tone = WHITE, strength = 1, lamps = lamps, height = 0 }
end

-- The colours at this moment, a few times a second
local function colour(spill: Spill, model: Instance, now: number, speed: number)
	local option = spill.option
	if option and option.flow then
		local turn, colors = now * option.flow.turn % 360, option.colors :: { Color3 }
		local blend = spill.light:FindFirstChildOfClass("UIGradient")
		if blend then
			blend.Rotation = turn
			blend.Offset = Vector2.new(math.sin(now * 0.7), math.cos(now * 0.53)) * option.flow.sway
		end
		for _, lamp in spill.lamps do -- each lamp takes the colour that is on its side of the car
			local angle = (lamp.Parent :: Attachment):GetAttribute("Angle") :: number
			local share = 0.5 + 0.5 * math.cos(math.rad(angle - turn - 180))
			local at = share * (#colors - 1)
			local i = math.min(math.floor(at), #colors - 2)
			lamp.Color = colors[i + 1]:Lerp(colors[i + 2], at - i)
		end
		for _, star in if option.flow.stars then (spill.light.Parent :: Instance):GetChildren() else {} do
			local beat = star:GetAttribute("Beat") :: number?
			if beat then
				(star :: ImageLabel).ImageTransparency = 1 - math.max(0, math.sin(now * (0.9 + beat % 4 * 0.22) + beat * 2.1)) ^ 2
			end
		end
		return
	end
	spill.tone, spill.strength = StyleConfig.glowAt(option, model:GetAttribute("GlowTone") :: any, now, speed)
	spill.light.ImageColor3 = spill.tone
	for _, lamp in spill.lamps do
		lamp.Color = spill.tone
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

-- Call every frame for a car in view. speed is 0 to 1. `indoors` is for the turntable: the floor is right under the car there
-- and it is always dark. `fresh` asks for new colours too, which need not be every frame.
function Underglow.step(model: Model, id: string, now: number, speed: number, fresh: boolean, indoors: boolean?)
	local folder = model:FindFirstChild("Underglow")
	if not folder then
		return
	end
	local spill = spills[folder]
	if not spill then
		if #folder:GetChildren() == 0 then
			return -- still arriving
		end
		spill = lay(folder, id, CarEffects.of(model, "glowStyle"))
		spills[folder] = spill
		folder.AncestryChanged:Connect(function()
			if spills[folder] == spill and not folder:IsDescendantOf(game) then
				spills[folder] = nil
				spill.sheet:Destroy()
			end
		end)
		fresh = true
	end
	if fresh then
		colour(spill, model, now, speed)
	end
	local g, pivot = VehicleGeometry[id], model:GetPivot()
	local middle = pivot * CFrame.new(0, 0, (g.front + g.back) / 2)
	local floor, up, height = middle.Position, pivot.UpVector, 0
	if not indoors then
		params.FilterDescendantsInstances = { model }
		local hit = Workspace:Raycast(middle.Position + Vector3.new(0, 2, 0), Vector3.new(0, -2 - HIGH, 0), params)
		if hit then
			floor, up, height = hit.Position, hit.Normal, math.max(0, middle.Position.Y - hit.Position.Y)
		else
			height = HIGH
		end
	end
	local reaches = math.clamp(1 - height / HIGH, 0, 1) * math.clamp(pivot.UpVector.Y * 2 - 0.6, 0, 1) -- nor when upside down
	local hour = Lighting.ClockTime
	local dark = if indoors then 1 else math.clamp(math.abs(hour - 12.5) - 4.5, 0, 1.5) / 1.5
	local strength = spill.strength * reaches
	spill.light.ImageTransparency = 1 - STRENGTH * (DAY + (1 - DAY) * dark) * strength
	for _, lamp in spill.lamps do
		lamp.Brightness = StyleConfig.GlowLamp * strength
	end
	local look = pivot.LookVector - up * pivot.LookVector:Dot(up)
	if reaches > 0 and look.Magnitude > 0.05 then
		spill.sheet.CFrame = CFrame.lookAlong(floor + up * 0.1, look, up)
	end
end

return Underglow
