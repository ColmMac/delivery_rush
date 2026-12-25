--!strict
--[[
	Whoever hands over the parcel: a person at the door of the pickup, dressed for the place. They hold the parcel while you are
	on your way, crouch as the ring fills, throw it and wave you off.

	Built from round shapes on this player's device only, like the Gunman of the opening. World/ParcelToss puts one up, tells
	it what to do and takes it away. Poses are where the hands go; the elbows and knees follow from that.

	Everything is in the person's own space: feet at the origin, y up, facing -z.
]]
local Parcels = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Parcels)
local Faces = require(script.Parent.Faces)

local Shopkeeper = {}

type Pose = { right: Vector3, left: Vector3, lean: number, crouch: number, rate: number }
type Joint = "Hips" | "Head" | "UpperR" | "UpperL" | "LowerR" | "LowerL" | "ThighR" | "ThighL" | "ShinR" | "ShinL" | "FootR" | "FootL"
type Bit = { part: BasePart, joint: Joint, at: CFrame }
export type Shopkeeper = {
	model: Model,
	bits: { Bit },
	feet: CFrame, -- facing straight out of the door
	turn: number, -- how far they have turned from there
	look: number,
	pose: Pose, -- where the body is now
	doing: "hold" | "ready" | "swing" | "wave" | "stand",
	since: number, -- seconds of doing that
	boxes: { { model: Model, half: number } }, -- still to be thrown, the next one first
	hands: CFrame, -- the middle of the parcel being held, in the world
}

local function both(x: number, y: number, z: number, lean: number, crouch: number, rate: number): Pose
	return { right = Vector3.new(x, y, z), left = Vector3.new(-x, y, z), lean = lean, crouch = crouch, rate = rate }
end
local POSES: { [string]: Pose } = {
	hold = both(1.22, 3.55, -1.4, -0.07, 0, 9),
	ready = both(1.15, 2.95, -1.3, 0.2, 0.5, 11),
	swing = both(0.95, 5.35, -1.35, 0.1, -0.06, 34),
	wave = { right = Vector3.new(1.5, 5.85, -0.35), left = Vector3.new(-1.12, 2.72, -0.2), lean = 0, crouch = 0, rate = 10 },
	stand = both(1.12, 2.72, -0.2, 0, 0, 6),
}
local WAVES = 4.5 -- seconds of waving
local MOST_TURN, MOST_LOOK = 0.9, 0.8 -- radians away from the door, and the head further than that
local HIP, SHOULDER, NECK = Vector3.new(0.4, 2.65, 0), Vector3.new(0.86, 4.42, 0), Vector3.new(0, 4.85, 0)
local ANKLE = Vector3.new(0.45, 0.35, 0)
local UPPER, LOWER, THIGH, SHIN = 0.95, 0.95, 1.2, 1.2

local rgb = Color3.fromRGB
local SKINS = { rgb(241, 200, 168), rgb(214, 164, 130), rgb(168, 116, 82), rgb(112, 76, 56) }
local HAIRS = { rgb(48, 34, 28), rgb(96, 62, 38), rgb(170, 122, 66), rgb(150, 146, 142), rgb(140, 62, 34) }
type Outfit = { shirt: Color3, trousers: Color3, apron: Color3?, hat: string?, vest: boolean?, tie: Color3? }
local OUTFITS: { [string]: Outfit } = {
	Restaurant = { shirt = rgb(238, 236, 230), trousers = rgb(52, 56, 66), apron = rgb(176, 48, 42), hat = "chef" },
	Shop = { shirt = rgb(206, 214, 220), trousers = rgb(74, 66, 58), apron = rgb(42, 104, 82) },
	Office = { shirt = rgb(176, 200, 226), trousers = rgb(44, 50, 66), tie = rgb(140, 40, 52) },
	Warehouse = { shirt = rgb(48, 60, 84), trousers = rgb(58, 62, 70), vest = true, hat = "hard" },
}

local function dress(model: Model, kind: string, seed: number): { Bit }
	local outfit = OUTFITS[kind] or OUTFITS.Shop
	local skin, hair = SKINS[seed % #SKINS + 1], HAIRS[seed // 4 % #HAIRS + 1]
	local smooth = Enum.Material.SmoothPlastic -- the Fabric material turns light clothes nearly black
	local bits: { Bit } = {}
	local function add(joint: Joint, shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Shape, p.Size, p.Color, p.Material = shape, size, color, smooth
		p.Name = joint
		p.Parent = model
		table.insert(bits, { part = p, joint = joint, at = at })
		return p
	end
	local function egg(joint: Joint, size: Vector3, at: CFrame, color: Color3)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = add(joint, Enum.PartType.Block, size, at, color)
	end
	-- a limb runs down -z from its joint
	local function limb(joint: Joint, length: number, thick: number, color: Color3)
		add(joint, Enum.PartType.Cylinder, Vector3.new(length, thick, thick), CFrame.new(0, 0, -length / 2) * CFrame.Angles(0, math.pi / 2, 0), color)
		for _, z in { 0, -length } do
			add(joint, Enum.PartType.Ball, Vector3.one * thick, CFrame.new(0, 0, z), color)
		end
	end
	local function v(x: number, y: number, z: number): CFrame
		return CFrame.new(x, y, z)
	end

	-- body, from the hips up (their joint is at the feet's origin, so heights are real ones)
	egg("Hips", Vector3.new(1.5, 1.15, 1.05), v(0, 2.72, 0), outfit.trousers)
	egg("Hips", Vector3.new(1.56, 2.1, 1.12), v(0, 3.5, 0), outfit.shirt)
	egg("Hips", Vector3.new(1.86, 1.6, 1.14), v(0, 4.12, 0), outfit.shirt)
	if outfit.apron then
		egg("Hips", Vector3.new(1.5, 3.3, 0.86), v(0, 3.25, -0.27), outfit.apron)
		egg("Hips", Vector3.new(1.66, 0.2, 1.2), v(0, 3.3, 0), outfit.apron:Lerp(Color3.new(), 0.25))
	end
	if outfit.vest then
		local orange, strip = rgb(255, 122, 26), rgb(226, 230, 224)
		egg("Hips", Vector3.new(1.66, 2.2, 1.22), v(0, 3.5, 0), orange)
		egg("Hips", Vector3.new(1.9, 1.5, 1.2), v(0, 4.05, 0), orange)
		add("Hips", Enum.PartType.Cylinder, Vector3.new(0.17, 1.3, 1.3), v(0, 3.15, 0) * CFrame.Angles(0, 0, math.pi / 2), strip)
		for _, side in { -1, 1 } do
			egg("Hips", Vector3.new(0.2, 1.5, 0.3), v(side * 0.42, 3.95, -0.48), strip)
		end
	end
	if outfit.tie then
		egg("Hips", Vector3.new(0.3, 1.45, 0.14), v(0, 3.85, -0.57), outfit.tie)
		egg("Hips", Vector3.new(0.3, 0.24, 0.2), v(0, 4.58, -0.42), outfit.tie)
	end

	-- head, from the neck up
	local middle = CFrame.new(0, 0.74, 0)
	local function put(bit: Faces.Bit)
		table.insert(bits, { part = bit.part, joint = "Head", at = middle * bit.at })
	end
	egg("Head", Vector3.new(0.52, 0.7, 0.52), v(0, 0, 0), skin)
	put(Faces.head(model, skin))
	for _, bit in Faces.friendly(model, hair, seed) do
		put(bit)
	end
	if outfit.hat == "hard" then
		local yellow = rgb(250, 200, 40)
		egg("Head", Vector3.new(1.4, 1.05, 1.42), v(0, 1.22, 0.03), yellow)
		egg("Head", Vector3.new(1.44, 0.11, 1.95), v(0, 1.18, -0.14), yellow:Lerp(Color3.new(), 0.08))
		put(Faces.head(model, hair, 0.98, CFrame.new(0, 0.02, 0.09)))
	else
		put(Faces.head(model, hair, 1.09, CFrame.new(0, 0.17, 0.11)))
		if outfit.hat == "chef" then
			local white = rgb(246, 246, 242)
			add("Head", Enum.PartType.Cylinder, Vector3.new(0.5, 1.22, 1.22), v(0, 1.62, 0.04) * CFrame.Angles(0, 0, math.pi / 2), white)
			for i = 0, 4 do
				local a = i / 5 * 2 * math.pi
				egg("Head", Vector3.new(0.9, 0.75, 0.9), v(math.cos(a) * 0.35, 2.02, 0.04 + math.sin(a) * 0.35), white)
			end
		else
			-- a side parting, and for some a bun
			egg("Head", Vector3.new(0.95, 0.42, 0.4), v(-0.18, 1.42, -0.48) * CFrame.Angles(0, 0.2, 0.16), hair)
			egg("Head", Vector3.new(0.55, 0.36, 0.36), v(0.38, 1.44, -0.44) * CFrame.Angles(0, -0.35, -0.2), hair)
			if seed % 2 == 1 then
				egg("Head", Vector3.new(0.62, 0.58, 0.62), v(0, 1.62, 0.5), hair)
			end
		end
	end

	-- limbs: sleeves to the elbow or the wrist, and shoes
	for _, side in { "R", "L" } do
		local long = outfit.apron == nil
		limb(("Upper" .. side) :: Joint, UPPER, 0.56, outfit.shirt)
		limb(("Lower" .. side) :: Joint, LOWER, 0.44, if long then outfit.shirt else skin)
		egg(("Lower" .. side) :: Joint, Vector3.new(0.46, 0.34, 0.6), v(0, 0, -LOWER - 0.12), if outfit.vest then rgb(64, 60, 56) else skin)
		limb(("Thigh" .. side) :: Joint, THIGH, 0.7, outfit.trousers)
		limb(("Shin" .. side) :: Joint, SHIN, 0.56, outfit.trousers)
		egg(("Foot" .. side) :: Joint, Vector3.new(0.6, 0.5, 1.1), v(0, -0.12, -0.2), rgb(40, 36, 34))
	end
	return bits
end

-- Two bones from `a` towards `b`, bending towards `pole`. Returns both, each running down -z from its joint
local function reach(a: Vector3, b: Vector3, first: number, second: number, pole: Vector3): (CFrame, CFrame)
	local way = b - a
	local length = math.clamp(way.Magnitude, 0.2, first + second - 0.01)
	local dir = way.Unit
	local x = (first * first - second * second + length * length) / (2 * length)
	local out = math.sqrt(math.max(0, first * first - x * x))
	local bend = a + dir * x + (pole - dir * pole:Dot(dir)).Unit * out
	return CFrame.lookAt(a, bend), CFrame.lookAt(bend, a + dir * length)
end

local function settle(k: Shopkeeper)
	local pose = k.pose
	local root = k.feet * CFrame.Angles(0, k.turn, 0)
	local down = Vector3.new(0, -pose.crouch, 0)
	local hips = CFrame.new(HIP.Y * Vector3.yAxis + down) * CFrame.Angles(-pose.lean, 0, 0) * CFrame.new(-HIP.Y * Vector3.yAxis)
	local joints: { [string]: CFrame } = {
		Hips = root * hips,
		Head = root * hips * CFrame.new(NECK) * CFrame.Angles(pose.lean * 0.8, k.look, 0),
	}
	for side, sign in { R = 1, L = -1 } do
		local mirror = Vector3.new(sign, 1, 1)
		local hand = if sign > 0 then pose.right else pose.left
		local raised = hand.Y > 5.5
		local pole = Vector3.new(sign * (if raised then 1.4 else 0.7), -1, if raised then 0 else 0.5)
		local upper, lower = reach(hips * (SHOULDER * mirror), hand, UPPER, LOWER, pole)
		joints["Upper" .. side], joints["Lower" .. side] = root * upper, root * lower
		local ankle = ANKLE * mirror
		local thigh, shin = reach(hips * (HIP * mirror), ankle, THIGH, SHIN, Vector3.new(sign * 0.2, 0, -1))
		joints["Thigh" .. side], joints["Shin" .. side] = root * thigh, root * shin
		joints["Foot" .. side] = root * CFrame.new(ankle) * CFrame.Angles(0, -sign * 0.2, 0)
	end
	for _, bit in k.bits do
		bit.part.CFrame = joints[bit.joint] * bit.at
	end
	k.hands = root * CFrame.new((pose.right + pose.left) / 2 + Vector3.new(0, 0.2, -0.45))
	local pile = 0
	for i, box in k.boxes do
		if i == 1 then
			box.model:PivotTo(k.hands)
		else -- the rest of a round waits beside them, away from the pallet
			box.model:PivotTo(k.feet * CFrame.new(2.7, pile + box.half, 0.1) * CFrame.Angles(0, i * 0.3, 0))
			pile += box.half * 2
		end
	end
end

-- Somebody at `at`, with their back to the door, holding the parcel of this job. `id` is the place: it always has the same person
function Shopkeeper.new(parent: Instance, id: string, place: string, at: Vector3, out: Vector3, kind: string, doors: number): Shopkeeper
	local model = Instance.new("Model")
	model.Name = "Shopkeeper"
	local seed = 0
	for _, byte in { id:byte(1, -1) } do
		seed = (seed * 31 + byte) % 9973
	end
	local boxes = {}
	for i = 1, Parcels.count(kind, doors) do
		local box, half = Parcels.piece(kind, i)
		box.Parent = model
		table.insert(boxes, { model = box, half = half })
	end
	local k: Shopkeeper = {
		model = model,
		bits = dress(model, place, seed),
		feet = CFrame.lookAt(at, at + out),
		turn = 0,
		look = 0,
		pose = table.clone(POSES.hold),
		doing = "hold",
		since = 0,
		boxes = boxes,
		hands = CFrame.identity,
	}
	settle(k)
	model.Parent = parent
	return k
end

local function start(k: Shopkeeper, doing: any)
	if k.doing ~= doing then
		k.doing, k.since = doing, 0
	end
end

-- Down for the throw while the ring fills, and back up if it empties again
function Shopkeeper.ready(k: Shopkeeper, on: boolean)
	if k.doing == "hold" or k.doing == "ready" then
		start(k, if on then "ready" else "hold")
	end
end

function Shopkeeper.swing(k: Shopkeeper)
	k.doing, k.since = "swing", 0
end

-- Lets go of the parcel in their hands. Returns where that was
function Shopkeeper.release(k: Shopkeeper): CFrame
	local box = table.remove(k.boxes, 1)
	if box then
		box.model:Destroy()
	end
	return k.hands
end

function Shopkeeper.wave(k: Shopkeeper)
	start(k, "wave")
end

function Shopkeeper.step(k: Shopkeeper, dt: number, car: Vector3?)
	k.since += dt
	if k.doing == "wave" and k.since > WAVES then
		start(k, "stand")
	end
	-- turns to the car, the head first
	local goal, look = 0, 0
	if car then
		local way = k.feet:PointToObjectSpace(car)
		local angle = math.atan2(-way.X, -way.Z)
		goal = math.clamp(angle, -MOST_TURN, MOST_TURN)
		look = math.clamp(angle - k.turn, -MOST_LOOK, MOST_LOOK)
	end
	k.turn += (goal - k.turn) * (1 - math.exp(-5 * dt))
	k.look += (look - k.look) * (1 - math.exp(-9 * dt))

	local want, pose = POSES[k.doing], k.pose
	local ease = 1 - math.exp(-want.rate * dt)
	local right = want.right
	if k.doing == "wave" then
		right += Vector3.new(math.sin(k.since * 11) * 0.42, 0, 0)
		ease = 1 - math.exp(-(if k.since > 0.3 then 26 else want.rate) * dt)
	end
	local breath = if k.doing == "swing" then 0 else math.sin(os.clock() * 2) * 0.025
	pose.right = pose.right:Lerp(right, ease)
	pose.left = pose.left:Lerp(want.left, ease)
	pose.lean += (want.lean - pose.lean) * ease
	pose.crouch += (want.crouch + breath + 0.03 - pose.crouch) * ease
	settle(k)
end

return Shopkeeper
