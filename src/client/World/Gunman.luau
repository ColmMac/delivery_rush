--!strict
--[[
	The raider who leans out of the back window in the opening cutscene: black ski mask, dark jacket, pistol.
	Built from round shapes on this player's device only. Whether a shot hits is decided elsewhere; here it is only shown.

	Everything is placed in the car's own space (x right, y up from the road, -z forwards).
]]
local Gunman = {}

type Piece = { part: BasePart, at: CFrame }
export type Gunman = {
	pieces: { Piece },
	flash: BasePart,
	light: PointLight,
	tracer: BasePart,
	sparks: ParticleEmitter,
	spot: Attachment,
	out: number, -- 0 inside the car, 1 leaning right out
	firedAt: number,
}

local MASK, JACKET, SLEEVE = Color3.fromRGB(16, 16, 19), Color3.fromRGB(98, 108, 86), Color3.fromRGB(110, 121, 97)
local SKIN, STEEL = Color3.fromRGB(214, 164, 130), Color3.fromRGB(44, 46, 52)
local HIP = Vector3.new(2.5, 2.9, 3.3) -- where he bends, just inside the window sill
local SHOULDER = Vector3.new(4.2, 4.75, 2.5)
local HEAD = Vector3.new(4.65, 6.05, 2.1)
local HANDS = Vector3.new(4.75, 5.35, -0.55)
local MUZZLE = HANDS + Vector3.new(0, 0.34, -1.5)
local FLASH_TIME = 0.07

local function piece(parent: Instance, shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Shape, p.Size, p.Color, p.Material = shape, size, color, material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

function Gunman.new(parent: Instance): Gunman
	local model = Instance.new("Model")
	model.Name = "Gunman"
	local pieces: { Piece } = {}
	local function add(part: BasePart, at: CFrame)
		table.insert(pieces, { part = part, at = at })
	end
	-- an egg shape: a ball stretched by a mesh
	local function egg(size: Vector3, at: CFrame, color: Color3, material: Enum.Material?)
		local p = piece(model, Enum.PartType.Block, size, color, material)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		add(p, at)
	end
	-- a limb with rounded ends
	local function limb(from: Vector3, to: Vector3, thick: number, color: Color3, material: Enum.Material?)
		local length = (to - from).Magnitude
		local tube = piece(model, Enum.PartType.Cylinder, Vector3.new(length, thick, thick), color, material)
		add(tube, CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0))
		for _, tip in { from, to } do
			add(piece(model, Enum.PartType.Ball, Vector3.one * thick, color, material), CFrame.new(tip))
		end
	end

	-- body, bent out over the sill
	limb(HIP, SHOULDER - Vector3.new(0.25, 0.35, 0), 1.55, JACKET, Enum.Material.Fabric)
	local across = Vector3.new(-0.55, 0.2, 0.75) -- from the near shoulder to the far one
	limb(SHOULDER - across * 0.75, SHOULDER + across * 0.75, 1.05, JACKET, Enum.Material.Fabric)
	limb(SHOULDER, HEAD, 0.62, MASK, Enum.Material.Fabric)

	-- both arms out in front, meeting on the pistol
	for _, side in { -1, 1 } do
		local shoulder = SHOULDER - across * 0.75 * side
		local hand = HANDS + Vector3.new(0.13 * side, 0, 0.12)
		local elbow = shoulder:Lerp(hand, 0.5) + Vector3.new(0.3 * side, -0.35, 0)
		limb(shoulder, elbow, 0.66, SLEEVE, Enum.Material.Fabric)
		limb(elbow, hand:Lerp(elbow, 0.12), 0.54, SLEEVE, Enum.Material.Fabric)
		egg(Vector3.new(0.5, 0.62, 0.6), CFrame.new(hand), MASK)
	end

	-- the ski mask covers everything but a slit for the eyes
	local face = CFrame.new(HEAD) * CFrame.Angles(math.rad(-4), 0, math.rad(-7))
	egg(Vector3.new(1.32, 1.62, 1.5), face, MASK, Enum.Material.Fabric)
	egg(Vector3.new(1.02, 0.4, 0.5), face * CFrame.new(0, 0.12, -0.55), SKIN)
	for _, side in { -1, 1 } do
		egg(Vector3.new(0.3, 0.25, 0.14), face * CFrame.new(0.25 * side, 0.12, -0.76), Color3.new(1, 1, 1))
		egg(Vector3.new(0.14, 0.16, 0.08), face * CFrame.new(0.23 * side, 0.11, -0.825), Color3.fromRGB(30, 24, 22))
		-- the edge of the slit, angled into a scowl
		egg(
			Vector3.new(0.56, 0.15, 0.16),
			face * CFrame.Angles(0, -0.38 * side, 0) * CFrame.new(0, 0.3, -0.645) * CFrame.Angles(0, 0, math.rad(13) * side),
			MASK,
			Enum.Material.Fabric
		)
	end
	egg(Vector3.new(0.98, 0.16, 0.4), face * CFrame.new(0, -0.09, -0.62), MASK, Enum.Material.Fabric)
	for i = 0, 1 do -- the ribbed cuff of the mask at the neck
		egg(Vector3.new(0.98 + 0.1 * i, 0.24, 1.02 + 0.1 * i), face * CFrame.new(0, -0.74 - 0.18 * i, 0.04), MASK, Enum.Material.Fabric)
	end

	-- pistol
	local grip = piece(model, Enum.PartType.Block, Vector3.new(0.2, 0.62, 0.32), MASK)
	add(grip, CFrame.new(HANDS + Vector3.new(0, -0.02, -0.02)) * CFrame.Angles(math.rad(-12), 0, 0))
	local slide = piece(model, Enum.PartType.Block, Vector3.new(0.24, 0.26, 1.3), STEEL, Enum.Material.Metal)
	add(slide, CFrame.new(HANDS + Vector3.new(0, 0.36, -0.5)))
	local barrel = piece(model, Enum.PartType.Cylinder, Vector3.new(0.3, 0.17, 0.17), Color3.fromRGB(22, 22, 26), Enum.Material.Metal)
	add(barrel, CFrame.new(HANDS + Vector3.new(0, 0.36, -1.2)) * CFrame.Angles(0, math.pi / 2, 0))

	local flash = piece(model, Enum.PartType.Ball, Vector3.one * 0.6, Color3.fromRGB(255, 214, 110), Enum.Material.Neon)
	flash.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Enabled = Color3.fromRGB(255, 196, 96), 16, 5, false
	light.Parent = flash
	local tracer = piece(model, Enum.PartType.Cylinder, Vector3.new(1, 0.09, 0.09), Color3.fromRGB(255, 226, 150), Enum.Material.Neon)
	tracer.Transparency = 1

	-- sparks where a shot hits the road
	local ground = piece(model, Enum.PartType.Block, Vector3.one, MASK)
	ground.Transparency = 1
	local spot = Instance.new("Attachment")
	spot.Parent = ground
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 214, 120))
	sparks.Size = NumberSequence.new(0.7, 0)
	sparks.Lifetime, sparks.Speed = NumberRange.new(0.2, 0.45), NumberRange.new(14, 30)
	sparks.SpreadAngle, sparks.Acceleration = Vector2.new(55, 55), Vector3.new(0, -70, 0)
	sparks.LightEmission, sparks.Enabled = 1, false
	sparks.Parent = spot

	model.Parent = parent
	return { pieces = pieces, flash = flash, light = light, tracer = tracer, sparks = sparks, spot = spot, out = 0, firedAt = -1 }
end

-- `out` runs from 0 (hidden inside) to 1 (leaning right out). `t` is the clock the shots are timed by. `aim` turns him
-- away from straight ahead, in radians, to the left when positive.
function Gunman.place(g: Gunman, car: CFrame, out: number, t: number, aim: number?)
	g.out = out
	local since = t - g.firedAt
	local kick = if since >= 0 and since < 0.25 then (1 - since / 0.25) ^ 2 else 0
	-- he swings out over the sill, and each shot rocks him back a little
	local bend = CFrame.new(HIP) * CFrame.Angles(math.rad(5) * kick, 0, math.rad(74) * (1 - out)) * CFrame.new(-HIP)
	if aim then
		bend = CFrame.new(HIP) * CFrame.Angles(0, aim * out, 0) * CFrame.new(-HIP) * bend
	end
	local whole = car * CFrame.new(-1.1 * (1 - out), -0.5 * (1 - out), 0.12 * kick) * bend
	for _, p in g.pieces do
		p.part.CFrame = whole * p.at
		p.part.Transparency = if out < 0.02 then 1 else 0
	end
	local lit = since >= 0 and since < FLASH_TIME
	g.flash.CFrame = whole * CFrame.new(MUZZLE)
	g.flash.Transparency, g.light.Enabled = if lit then 0.1 else 1, lit
	if not lit then
		g.tracer.Transparency = 1
	end
end

-- Fires at a spot on the road or on a car. Call after `place`, so the flash is where the pistol is now.
function Gunman.fire(g: Gunman, target: Vector3, t: number)
	g.firedAt = t
	local from = g.flash.Position
	local length = (target - from).Magnitude
	g.tracer.Size = Vector3.new(length, 0.09, 0.09)
	g.tracer.CFrame = CFrame.lookAt((from + target) / 2, target) * CFrame.Angles(0, math.pi / 2, 0)
	g.tracer.Transparency = 0.25
	g.spot.WorldPosition = target
	g.sparks:Emit(16)
end

return Gunman
