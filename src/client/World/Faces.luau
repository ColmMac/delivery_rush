--!strict
--[[
	Heads for the people of the game (World/Shopkeeper and World/Gunman), in the look of popular Roblox games: Roblox's own
	rounded head with a flat face on it. Plain black eyes with a glint, a thin smile, and no whites or nose.

	`y` is up and -z is forwards, from the middle of the head.
]]
local Faces = {}

export type Bit = { part: BasePart, at: CFrame }

Faces.SIZE = 1.25
local FRONT = 0.605 -- from the middle of a head of that size to its face
local INK, GLINT = Color3.fromRGB(24, 20, 22), Color3.new(1, 1, 1)

local function piece(parent: Instance, shape: Enum.MeshType, size: Vector3, at: CFrame, color: Color3): Bit
	local p = Instance.new("Part")
	p.Name = "Head"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Size, p.Color, p.Material = size, color, Enum.Material.SmoothPlastic
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = shape
	mesh.Parent = p
	p.Parent = parent
	return { part = p, at = at }
end

-- A spot on the face, `x` studs round to the side
local function spot(x: number, y: number, tilt: number?): CFrame
	return CFrame.Angles(0, -x / FRONT, 0) * CFrame.new(0, y, -FRONT) * CFrame.Angles(0, 0, tilt or 0)
end

local function eyes(parent: Instance, bits: { Bit }, y: number, size: Vector3, forward: CFrame)
	for _, side in { -1, 1 } do
		table.insert(bits, piece(parent, Enum.MeshType.Sphere, size, forward * spot(side * 0.21, y), INK))
		local glint = forward * spot(side * 0.21 + 0.025, y + size.Y * 0.22) * CFrame.new(0, 0, -0.022)
		table.insert(bits, piece(parent, Enum.MeshType.Sphere, Vector3.new(0.055, 0.075, 0.03), glint, GLINT))
	end
end

function Faces.head(parent: Instance, color: Color3, scale: number?, at: CFrame?): Bit
	return piece(parent, Enum.MeshType.Head, Vector3.one * Faces.SIZE * (scale or 1), at or CFrame.identity, color)
end

-- A cheerful face. `variant` changes the smile and the brows a little
function Faces.friendly(parent: Instance, hair: Color3, variant: number): { Bit }
	local bits: { Bit } = {}
	eyes(parent, bits, 0.07, Vector3.new(0.13, 0.27, 0.05), CFrame.identity)
	local wide, deep = 0.22 + 0.04 * (variant % 2), 0.09 + 0.03 * (variant // 2 % 2)
	local last: Vector3? = nil
	for i = 0, 10 do
		local u = i / 5 - 1
		local here = Vector3.new(u * wide, -0.19 - deep * (1 - u * u), 0)
		if last then
			local mid, way = (last + here) / 2, here - last
			table.insert(
				bits,
				piece(parent, Enum.MeshType.Sphere, Vector3.new(way.Magnitude + 0.04, 0.05, 0.04), spot(mid.X, mid.Y, math.atan2(way.Y, way.X)), INK)
			)
		end
		last = here
	end
	if variant % 3 > 0 then
		for _, side in { -1, 1 } do
			table.insert(bits, piece(parent, Enum.MeshType.Sphere, Vector3.new(0.21, 0.055, 0.05), spot(side * 0.22, 0.3, -side * 0.12), hair))
		end
	end
	return bits
end

-- A robber: a ski mask with a slit, and a scowl in it
function Faces.robber(parent: Instance, mask: Color3, skin: Color3): { Bit }
	local bits: { Bit } = { Faces.head(parent, mask) }
	-- the same roundness a little further forward, so only the front of it shows
	local forward = CFrame.new(0, 0, -0.05)
	table.insert(
		bits,
		piece(parent, Enum.MeshType.Cylinder, Vector3.new(0.36, FRONT * 2, FRONT * 2), forward * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2), skin)
	)
	eyes(parent, bits, 0.07, Vector3.new(0.14, 0.25, 0.05), forward)
	for _, side in { -1, 1 } do -- brows of the mask, low in the middle
		table.insert(bits, piece(parent, Enum.MeshType.Sphere, Vector3.new(0.42, 0.15, 0.1), forward * spot(side * 0.2, 0.225, side * 0.38), mask))
	end
	return bits
end

return Faces
