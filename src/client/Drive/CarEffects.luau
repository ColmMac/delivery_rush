--!strict
--[[
	The moving part of a car's look: tyre smoke, nitro flames, skid mark colours and underglow that changes.

	StyleConfig leaves the chosen ones on the model as attributes ("smoke", "flame", "marks", "glowStyle"). VehicleEffects uses
	these on the road and the Workshop uses them on the turntable.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StyleConfig = require(Shared.StyleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)

local CarEffects = {}

local SMOKE = ColorSequence.new(Color3.fromRGB(240, 241, 244))
local FLAME = ColorSequence.new(Color3.fromRGB(110, 200, 255), Color3.fromRGB(255, 140, 50))
local RUBBER = ColorSequence.new(Color3.fromRGB(18, 18, 20))
local FADE = { -- plain and coloured skid marks
	NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 1) }),
	NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) }),
}

-- What flies off the best effects. `out` is how it leaves a tyre, `still` lies on a skid mark, flames throw it further
local TWINKLE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.2, 0.75),
	NumberSequenceKeypoint.new(0.45, 0.25),
	NumberSequenceKeypoint.new(0.7, 0.65),
	NumberSequenceKeypoint.new(1, 0),
})
local NONE, FLAT = NumberSequence.new(0), Enum.ParticleOrientation.FacingCamera
local BITS: { [string]: { [string]: any } } = {
	glitter = {
		Rate = 40,
		Lifetime = NumberRange.new(0.6, 1.4),
		Speed = NumberRange.new(5, 11),
		LightEmission = 0.7,
		Acceleration = Vector3.new(0, -4, 0),
		Size = NumberSequence.new(0.55, 0.2),
		Squash = NONE,
		Orientation = FLAT,
	},
	ember = { -- glowing specks that drift up
		Rate = 60,
		Lifetime = NumberRange.new(0.8, 1.9),
		Speed = NumberRange.new(4, 10),
		LightEmission = 1,
		Acceleration = Vector3.new(0, 7, 0),
		Size = NumberSequence.new(0.6, 0.12),
		Squash = NONE,
		Orientation = FLAT,
	},
	star = { -- hangs in the air and twinkles
		Rate = 45,
		Lifetime = NumberRange.new(1.1, 2.4),
		Speed = NumberRange.new(2, 8),
		LightEmission = 1,
		Acceleration = Vector3.zero,
		Size = TWINKLE,
		Squash = NONE,
		Orientation = FLAT,
	},
	streak = { -- short electric dashes
		Rate = 45,
		Lifetime = NumberRange.new(0.2, 0.45),
		Speed = NumberRange.new(9, 20),
		LightEmission = 1,
		Acceleration = Vector3.zero,
		Size = NumberSequence.new(0.8, 0.35),
		Squash = NumberSequence.new(1.6),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
	},
}

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Enabled = false
	for name, value in props do
		(made :: any)[name] = value
	end
	made.Parent = parent
	return made
end

-- The option a model has for "smoke", "flame", "marks" or "glowStyle"
function CarEffects.of(model: Instance, key: string): any
	return StyleConfig.choice(key, model:GetAttribute(key))
end

-- Colours spread evenly from fresh to faded
function CarEffects.sequence(colors: { Color3 }): ColorSequence
	if #colors == 1 then
		return ColorSequence.new(colors[1])
	end
	local points = {}
	for i, color in colors do
		points[i] = ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color)
	end
	return ColorSequence.new(points)
end

-- `Idle` things belong to another look, so they stay off when the rest is switched on
function CarEffects.switch(list: { any }, on: boolean)
	for _, object in list do
		object.Enabled = on and not object:GetAttribute("Idle")
	end
end

local function bitsOf(option: any): { kind: string, color: Color3 }?
	if not option then
		return nil
	end
	return option.bits or (if option.glitter then { kind = "glitter", color = option.glitter } else nil)
end

local function sparkles(parent: Instance): ParticleEmitter
	return emitter(parent, {
		Name = "Bits",
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		SpreadAngle = Vector2.new(60, 60),
		Transparency = NumberSequence.new(0, 1),
		Drag = 2,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-90, 90),
		LightInfluence = 0,
		ZOffset = 1,
	})
end

local function paintBits(made: ParticleEmitter, option: any, push: number, share: number)
	local bits = bitsOf(option)
	made:SetAttribute("Idle", bits == nil)
	if not bits then
		return
	end
	local look = BITS[bits.kind]
	for name, value in look do
		(made :: any)[name] = value
	end
	made.Color = ColorSequence.new(bits.color)
	made.Speed = NumberRange.new(look.Speed.Min * push, look.Speed.Max * push)
	made.Rate = look.Rate * share
end

-- Smoke off one tyre: the cloud, the light inside it and the bits flying off that only some smoke has
function CarEffects.smoke(parent: Instance, width: number): { ParticleEmitter }
	return {
		emitter(parent, {
			Name = "Smoke",
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Rate = 60,
			Lifetime = NumberRange.new(0.7, 1.5),
			Speed = NumberRange.new(2, 5),
			SpreadAngle = Vector2.new(35, 35),
			Color = SMOKE,
			Transparency = NumberSequence.new(0.22, 1),
			Drag = 2,
			Acceleration = Vector3.new(0, 3, 0),
			Size = NumberSequence.new(2 * width, 11),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-40, 40),
		}),
		emitter(parent, {
			Name = "Core",
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Rate = 34,
			Lifetime = NumberRange.new(0.25, 0.55),
			Speed = NumberRange.new(2, 5),
			SpreadAngle = Vector2.new(30, 30),
			Transparency = NumberSequence.new(0.25, 1),
			LightEmission = 0.8,
			LightInfluence = 0,
			Drag = 2,
			Acceleration = Vector3.new(0, 4, 0),
			Size = NumberSequence.new(1.3 * width, 3.6),
			Rotation = NumberRange.new(0, 360),
			ZOffset = 0.6,
		}),
		sparkles(parent),
	}
end

local function paintCore(made: ParticleEmitter, option: any)
	local core = option and option.core
	made:SetAttribute("Idle", not core)
	if core then
		made.Color = CarEffects.sequence(core)
	end
end

function CarEffects.paintSmoke(emitters: { any }, option: any)
	for _, made in emitters do
		if made.Name == "Bits" then
			paintBits(made, option, 1, 1)
		elseif made.Name == "Core" then
			paintCore(made, option)
		else
			made.Color = if option then CarEffects.sequence(option.colors) else SMOKE
			-- colours stay bright at night, but a dark cloud round a light has to stay dark
			made.LightEmission = if option and not option.core then 0.12 else 0
			made.LightInfluence = if option and option.core then 0.35 else 1
			made.Transparency = NumberSequence.new(if option then 0.12 else 0.22, 1)
		end
	end
end

-- A nitro flame out of one exhaust, pointing backwards: the fire, its hot middle, sparks and a crackling arc
local ARC = 4 -- pieces in an arc
function CarEffects.flame(pipe: Attachment): { any }
	local function fire(name: string, props: { [string]: any }): ParticleEmitter
		local all: { [string]: any } = {
			Name = name,
			Texture = "rbxasset://textures/particles/fire_main.dds",
			Rate = 60,
			Lifetime = NumberRange.new(0.1, 0.2),
			Speed = NumberRange.new(10, 18),
			EmissionDirection = Enum.NormalId.Back,
			SpreadAngle = Vector2.new(6, 6),
			Color = FLAME,
			LightEmission = 1,
			LockedToPart = true,
			Size = NumberSequence.new(1.25, 0.15),
			Transparency = NumberSequence.new(0.05, 1),
			Rotation = NumberRange.new(0, 360),
		}
		for key, value in props do
			all[key] = value
		end
		return emitter(pipe, all)
	end
	local list: { any } = {
		fire("Flame", {}),
		fire("Core", {
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Rate = 90,
			Lifetime = NumberRange.new(0.06, 0.12),
			LightEmission = 0.9,
			LightInfluence = 0,
			Brightness = 1.5,
			Size = NumberSequence.new(0.55, 0.1),
			ZOffset = 0.5,
		}),
	}
	local bits = sparkles(pipe)
	bits.EmissionDirection, bits.SpreadAngle = Enum.NormalId.Back, Vector2.new(16, 16)
	table.insert(list, bits)
	local from = pipe
	for i = 1, ARC do
		local at = Instance.new("Attachment")
		at.Name = "Arc"
		at.CFrame = pipe.CFrame * CFrame.new(0, 0, i * 1.05)
		at:SetAttribute("Rest", at.Position)
		at.Parent = pipe.Parent
		local beam = Instance.new("Beam")
		beam.Name = "Arc"
		beam.Attachment0, beam.Attachment1 = from, at
		beam.Width0, beam.Width1 = 0.2 - i * 0.03, 0.17 - i * 0.03
		beam.FaceCamera, beam.Segments = true, 1
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 3
		beam.Enabled = false
		beam:SetAttribute("Idle", true)
		beam.Parent = pipe
		table.insert(list, beam)
		from = at
	end
	return list
end

function CarEffects.paintFlame(list: { any }, option: any)
	for _, made in list do
		if made.Name == "Bits" then
			paintBits(made, option, 2.2, 0.7)
		elseif made.Name == "Core" then
			paintCore(made, option)
		elseif made.Name == "Arc" then
			local arcs = option and option.arcs
			made:SetAttribute("Idle", not arcs)
			if arcs then
				made.Color = ColorSequence.new(arcs)
			end
		else
			-- the fire picture is orange itself, which muddies any other colour, so those use a white one
			made.Texture = `rbxasset://textures/particles/{if option then "smoke" else "fire"}_main.dds`
			made.Color = if option then CarEffects.sequence(option.colors) else FLAME
			made.LightEmission = if option then 0.35 else 1
			made.Brightness = if option then 1.7 else 1
			made.Rate = if option then 110 else 60
			local long = option ~= nil and option.core ~= nil -- the best ones reach further
			made.Lifetime = if long then NumberRange.new(0.14, 0.26) else NumberRange.new(0.1, 0.2)
			made.Size = NumberSequence.new(if long then 1.5 else 1.25, 0.15)
		end
	end
end

-- Arcs wander about rather than flicker: fast flashing light is bad for some players
function CarEffects.writhe(list: { any }, now: number)
	for i, beam in list do
		if beam.Name == "Arc" and beam.Enabled then
			local at = beam.Attachment1
			local rest: Vector3 = at:GetAttribute("Rest")
			at.Position = rest + Vector3.new(math.noise(now * 5, i * 7.3, 0.5), math.noise(now * 5, i * 7.3, 9.5), 0) * 1.5
		end
	end
end

-- What one tyre leaves on the road: the mark, a bright line down its middle, and bits rising from it
function CarEffects.marks(chassis: BasePart, contact: Attachment, inner: Attachment, outer: Attachment): ({ any }, { Attachment })
	local function trail(name: string, a: Attachment, b: Attachment, life: number): Trail
		local made = Instance.new("Trail")
		made.Name = name
		made.Attachment0, made.Attachment1 = a, b
		made.Enabled, made.FaceCamera = false, false
		made.Lifetime, made.MinLength, made.MaxLength = life, 0.7, 420
		made.Parent = chassis
		return made
	end
	local middle = {}
	for i, side in { -1, 1 } do
		local at = Instance.new("Attachment")
		at.Name = "MarkCore"
		at.Position = contact.Position + Vector3.new(side * math.abs(outer.Position.X - inner.Position.X) * 0.14, 0.02, 0)
		at:SetAttribute("Rest", at.Position.X)
		at.Parent = chassis
		middle[i] = at
	end
	return { trail("Mark", inner, outer, 11), trail("Core", middle[1], middle[2], 2), sparkles(contact) }, middle
end

function CarEffects.paintMarks(list: { any }, option: any)
	for _, made in list do
		if made.Name == "Bits" then
			paintBits(made, option, 0.35, 0.6)
		elseif made.Name == "Core" then
			local core = option and option.core
			made:SetAttribute("Idle", not core)
			if core then
				made.Color, made.Transparency = CarEffects.sequence(core), FADE[2]
				made.Lifetime = option.coreLife
				made.LightEmission, made.LightInfluence, made.Brightness = 0.4, 0, 2.5
			end
		else
			made.Color = if option then CarEffects.sequence(option.colors) else RUBBER
			made.Transparency = if option then FADE[2] else FADE[1]
			made.LightEmission = if option and not option.bright then 0.35 else 0
			made.LightInfluence = if not option then 1 elseif option.bright then 0 else 0.25
			made.Brightness = if not option or not option.bright then 1 elseif option.zigzag then 0.8 else 1.6 -- a bolt needs a darker band
		end
	end
end

-- Where the bright line of a zigzag mark is now, -1 to 1: straight runs between sharp turns, so the road shows a bolt
function CarEffects.zigzag(now: number, tyre: number): number
	local turn = now * 15
	local i = math.floor(turn)
	local function corner(n: number): number
		return (if n % 2 == 0 then 1 else -1) * (0.45 + 0.55 * math.abs(math.noise(n * 0.73, tyre * 3.1)) * 2)
	end
	return math.clamp(corner(i) + (corner(i + 1) - corner(i)) * (turn - i), -1, 1)
end

-- The colour a share of the way along a list
local function along(colors: { Color3 }, t: number): Color3
	local at = math.clamp(t, 0, 1) * (#colors - 1)
	local i = math.min(math.floor(at), #colors - 2)
	return colors[i + 1]:Lerp(colors[i + 2], at - i)
end

local STARS = {
	{ 0.05, 0.12 },
	{ 0.12, 0.44 },
	{ 0.04, 0.7 },
	{ 0.14, 0.92 },
	{ 0.35, 0.03 },
	{ 0.62, 0.05 },
	{ 0.92, 0.1 },
	{ 0.95, 0.36 },
	{ 0.88, 0.6 },
	{ 0.95, 0.84 },
	{ 0.66, 0.96 },
	{ 0.36, 0.95 },
}

-- Underglow with several colours at once, slowly turning round the car
local function flow(tubes: Instance, model: Instance, option: any, now: number)
	local turn = now * option.flow.turn % 360
	local colors: { Color3 } = option.colors
	local pivot = (model :: Model):GetPivot()
	for _, tube in tubes:GetChildren() do
		if not tube:IsA("BasePart") then
			continue
		elseif tube.Name ~= "Pool" then -- lit by whatever colour is on its side of the car
			local at = pivot:PointToObjectSpace(tube.Position)
			tube.Color = along(colors, 0.5 + 0.5 * math.cos(math.atan2(at.Z, at.X * 2) - math.rad(turn + 180)))
			continue
		end
		local light, gui = tube:FindFirstChildOfClass("PointLight"), tube:FindFirstChildOfClass("SurfaceGui")
		if light then
			light.Color, light.Brightness = colors[2], 2.5
		end
		if not gui then
			continue
		end
		if option.flow.stars and not gui:FindFirstChild("Star") then
			for i, at in STARS do
				local star = Instance.new("Frame")
				star.Name = "Star"
				star.AnchorPoint = Vector2.new(0.5, 0.5)
				star.Position, star.Size = UDim2.fromScale(at[1], at[2]), UDim2.fromOffset(4 + i % 3 * 2, 4 + i % 3 * 2)
				star.BackgroundColor3, star.BorderSizePixel, star.Rotation, star.ZIndex = Color3.new(1, 1, 1), 0, 45, 3
				star:SetAttribute("Beat", i)
				star.Parent = gui
			end
		end
		for _, sheet in gui:GetChildren() do
			if not sheet:IsA("Frame") then
				continue
			elseif sheet.Name == "Star" then
				local beat = sheet:GetAttribute("Beat") :: number
				sheet.BackgroundTransparency = 1 - math.max(0, math.sin(now * (0.9 + beat % 4 * 0.22) + beat * 2.1)) ^ 2
				continue
			end
			local blend = sheet:FindFirstChildOfClass("UIGradient")
			if not blend then
				blend = Instance.new("UIGradient")
				blend.Color = CarEffects.sequence(colors)
				blend.Parent = sheet
				sheet.BackgroundColor3, sheet.BackgroundTransparency = Color3.new(1, 1, 1), 0.82
			end
			blend.Rotation = turn
			blend.Offset = Vector2.new(math.sin(now * 0.7), math.cos(now * 0.53)) * option.flow.sway
		end
	end
end

-- Moves the underglow of one car along. speed is 0 to 1.
function CarEffects.glow(model: Instance, now: number, speed: number)
	local option = CarEffects.of(model, "glowStyle")
	local tubes = option and model:FindFirstChild("Underglow")
	if not tubes then
		return
	elseif option.flow then
		flow(tubes, model, option, now)
		return
	end
	local tone, strength = StyleConfig.glowAt(option, model:GetAttribute("GlowTone") :: any, now, speed)
	for _, tube in tubes:GetChildren() do
		if not tube:IsA("BasePart") then
			continue
		elseif tube.Name ~= "Pool" then
			tube.Color = tone:Lerp(Color3.new(), (1 - strength) * 0.8)
			continue
		end
		tube.Color = tone
		local gui, light = tube:FindFirstChildOfClass("SurfaceGui"), tube:FindFirstChildOfClass("PointLight")
		if light then
			light.Color, light.Brightness = tone, 2.5 * strength
		end
		for _, sheet in if gui then gui:GetChildren() else {} do
			if sheet:IsA("Frame") then
				sheet.BackgroundColor3, sheet.BackgroundTransparency = tone, 1 - 0.12 * strength
			end
		end
	end
end

-- For the turntable: everything standing by on a car nobody drives. `show` lights up one of them, or none.
export type Demo = { smoke: { any }, flames: { any }, marks: { BasePart }, dust: { any }, model: Model }

function CarEffects.demo(model: Model, id: string): Demo
	local g = VehicleGeometry[id]
	local chassis = model:FindFirstChild("Chassis") :: BasePart
	local demo: Demo = { smoke = {}, flames = {}, marks = {}, dust = {}, model = model }
	local frame = chassis.CFrame:ToObjectSpace(model:GetPivot())
	local function point(x: number, y: number, z: number): Attachment
		local at = Instance.new("Attachment")
		at.CFrame = frame * CFrame.new(x, y, z)
		at.Parent = chassis
		return at
	end
	for _, side in { -1, 1 } do
		local x = side * (g.width / 2 - g.tyre / 2)
		for _, made in CarEffects.smoke(point(x, 0.2, g.axles[2]), g.tyre) do
			made.Size = if made.Name == "Smoke" then NumberSequence.new(1.6 * g.tyre, 6) else made.Size
			table.insert(demo.smoke, made)
		end
		for _, made in CarEffects.flame(point(side * g.width * 0.25, g.clearance + 0.35, g.back + 0.1)) do
			table.insert(demo.flames, made)
		end
		local function strip(name: string, share: number, size: Vector3, place: CFrame)
			local part = Instance.new("Part")
			part.Name = name
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Size, part.CFrame, part.Transparency = size, model:GetPivot() * place, 1
			part:SetAttribute("Along", share)
			part.Parent = model
			table.insert(demo.marks, part)
		end
		local start = g.axles[2] + 0.4
		local function bend(i: number): Vector3 -- corners of the bolt down the middle
			return Vector3.new(x + (if i % 2 == 0 then 1 else -1) * g.tyre * (0.16 + i % 3 * 0.09), 0.07, start - 0.3 + i * 0.74)
		end
		for i = 0, 9 do
			strip("Mark", i / 9, Vector3.new(g.tyre * 1.04, 0.05, 0.75), CFrame.new(x, 0.03, start + i * 0.74))
			strip("Line", i / 9, Vector3.new(g.tyre * 0.28, 0.05, 0.75), CFrame.new(x, 0.05, start + i * 0.74))
			local from, to = bend(i), bend(i + 1)
			strip("Bolt", i / 9, Vector3.new(0.13, 0.05, (to - from).Magnitude + 0.1), CFrame.lookAt((from + to) / 2, to))
		end
		local dust = sparkles(point(x, 0.1, start + 2.5))
		table.insert(demo.dust, dust)
	end
	return demo
end

function CarEffects.show(demo: Demo, slot: string?)
	CarEffects.paintSmoke(demo.smoke, CarEffects.of(demo.model, "smoke"))
	CarEffects.paintFlame(demo.flames, CarEffects.of(demo.model, "flame"))
	CarEffects.switch(demo.smoke, slot == "smoke")
	CarEffects.switch(demo.flames, slot == "flame")
	local option = CarEffects.of(demo.model, "marks")
	for _, made in demo.dust do
		paintBits(made, option, 0.5, 0.35)
	end
	CarEffects.switch(demo.dust, slot == "marks")
	for _, strip in demo.marks do
		local share = strip:GetAttribute("Along") :: number
		strip.Material = if option then Enum.Material.Neon else Enum.Material.SmoothPlastic
		if strip.Name == "Mark" then
			strip.Transparency = if slot == "marks" then 0.1 + share * 0.7 else 1
			strip.Color = if not option then Color3.fromRGB(14, 14, 16) elseif #option.colors == 1 then option.colors[1] else along(option.colors, share)
		else -- the bright middle: a bolt or a line that cools down first
			local core = option and option.core
			local mine = core and slot == "marks" and (strip.Name == "Bolt") == (option.zigzag == true)
			local reach = if mine then share / math.min(1, option.coreLife / 7) else 1
			strip.Transparency = if mine and reach < 1 then reach * 0.8 else 1
			if core then
				strip.Color = along(core, reach)
			end
		end
	end
end

return CarEffects
