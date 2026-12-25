--!strict
--[[
	What is in the box: the parcel of every kind of job. The server puts them on the roof (VehicleService), the client throws
	the same ones about (World/ParcelToss).

	A multi-drop has one parcel for every door that is still to come, stacked. Everything else is a single piece.
]]
local RoofSpots = require(script.Parent.RoofSpots)

local Parcels = {}

local PRESS = 0.03 -- studs a parcel sinks into the roof, so no light shows under it
local HAT_NEAR = 3 -- studs from the middle of a parcel to that of a hat, along the car, at which they no longer touch
local CARD, TAPE, PAPER = Color3.fromRGB(210, 164, 111), Color3.fromRGB(232, 207, 155), Color3.fromRGB(244, 241, 234)
local ORANGE, PINK, GOLD = Color3.fromRGB(243, 130, 36), Color3.fromRGB(240, 96, 150), Color3.fromRGB(240, 190, 62)

-- Across, up and along, the turn on the roof, and the tape: the stack of a multi-drop from the bottom up
local STACK = {
	{ size = Vector3.new(2.6, 1.3, 2.6), turn = 0, tape = Color3.fromRGB(47, 163, 154) },
	{ size = Vector3.new(2.1, 1.1, 2.1), turn = 0.22, tape = ORANGE },
	{ size = Vector3.new(1.7, 0.9, 1.7), turn = -0.16, tape = Color3.fromRGB(63, 156, 235) },
}
Parcels.MostStacked = #STACK

local function part(model: Model, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): Part
	local made = Instance.new("Part")
	made.Size, made.CFrame, made.Color = size, at, color
	made.Material = material or Enum.Material.SmoothPlastic
	made.TopSurface, made.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	made.Anchored, made.CanCollide, made.CanTouch, made.CanQuery, made.Massless = true, false, false, false, true
	made.Parent = model
	return made
end

-- Cardboard, a strip of tape over it and an address label
local function carton(model: Model, s: Vector3, card: Color3, tape: Color3)
	part(model, s, CFrame.identity, card)
	part(model, Vector3.new(s.X * 0.23, s.Y + 0.06, s.Z + 0.04), CFrame.identity, tape)
	part(model, Vector3.new(s.X * 0.42, s.Y * 0.4, 0.06), CFrame.new(0, -s.Y * 0.05, -s.Z / 2 - 0.02), PAPER)
end

local BUILD: { [string]: (Model) -> number } = {} -- each returns how tall its body is
function BUILD.Standard(model)
	carton(model, Vector3.new(2.6, 2, 2.6), CARD, TAPE)
	return 2
end

function BUILD.Express(model)
	carton(model, Vector3.new(2.6, 1.7, 2.6), CARD, ORANGE)
	part(model, Vector3.new(2.64, 1.75, 0.6), CFrame.identity, ORANGE)
	return 1.7
end

function BUILD.Fragile(model)
	carton(model, Vector3.new(2.6, 2, 2.6), Color3.fromRGB(240, 226, 206), PINK)
	-- on the side the camera sees
	local sign = part(model, Vector3.new(2.1, 0.8, 0.06), CFrame.new(0, 0, 1.33), PAPER)
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Back
	face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	face.PixelsPerStud = 60
	face.LightInfluence = 1
	local words = Instance.new("TextLabel")
	words.Size = UDim2.fromScale(1, 1)
	words.BackgroundTransparency = 1
	words.Font = Enum.Font.GothamBlack
	words.Text = "FRAGILE"
	words.TextScaled = true
	words.TextColor3 = PINK
	words.Parent = face
	face.Parent = sign
	return 2
end

-- A steel case with two straps, latches, a handle and a red light
function BUILD.Secure(model)
	local steel, dark, bright = Color3.fromRGB(104, 113, 126), Color3.fromRGB(48, 53, 62), Color3.fromRGB(196, 202, 210)
	part(model, Vector3.new(2.9, 1.8, 2.3), CFrame.identity, steel, Enum.Material.Metal)
	part(model, Vector3.new(2.94, 0.1, 2.34), CFrame.new(0, 0.3, 0), dark, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		part(model, Vector3.new(0.3, 1.88, 2.38), CFrame.new(side * 0.95, 0, 0), dark, Enum.Material.Metal)
		part(model, Vector3.new(0.36, 0.42, 0.1), CFrame.new(side * 0.95, 0.3, 1.22), bright, Enum.Material.Metal)
		part(model, Vector3.new(0.14, 0.3, 0.2), CFrame.new(side * 0.5, 1.03, 0), dark, Enum.Material.Metal)
	end
	part(model, Vector3.new(1.14, 0.14, 0.24), CFrame.new(0, 1.2, 0), dark, Enum.Material.Metal)
	part(model, Vector3.new(0.3, 0.2, 0.08), CFrame.new(0, -0.1, 1.17), Color3.fromRGB(255, 62, 52), Enum.Material.Neon)
	return 1.8
end

-- A gift box with a lid, a gold ribbon both ways and a bow
function BUILD.VIP(model)
	local plum = Color3.fromRGB(78, 46, 118)
	part(model, Vector3.new(2.4, 1.5, 2.4), CFrame.new(0, -0.2, 0), plum)
	part(model, Vector3.new(2.6, 0.42, 2.6), CFrame.new(0, 0.74, 0), Color3.fromRGB(96, 58, 142))
	for _, turn in { 0, math.pi / 2 } do
		part(model, Vector3.new(0.42, 1.52, 2.46), CFrame.new(0, -0.2, 0) * CFrame.Angles(0, turn, 0), GOLD).Reflectance = 0.1
		part(model, Vector3.new(0.42, 0.46, 2.66), CFrame.new(0, 0.75, 0) * CFrame.Angles(0, turn, 0), GOLD).Reflectance = 0.1
	end
	local function round(size: Vector3, at: CFrame)
		local loop = part(model, size, at, GOLD)
		loop.Reflectance = 0.1
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = loop
	end
	for _, side in { -1, 1 } do
		round(Vector3.new(0.95, 0.5, 0.55), CFrame.new(side * 0.45, 1.22, 0) * CFrame.Angles(0, 0, side * 0.45))
	end
	round(Vector3.new(0.38, 0.38, 0.45), CFrame.new(0, 1.12, 0))
	return 1.9
end

-- How many pieces a job of this kind has when `doors` are still to come
function Parcels.count(kind: string, doors: number): number
	return if kind == "MultiDrop" then math.clamp(doors, 1, #STACK) else 1
end

-- One piece, turning about its middle. Also returns how far that is above the bottom. Anchored, and in the way of nothing
function Parcels.piece(kind: string, index: number): (Model, number)
	local model = Instance.new("Model")
	model.Name = "Parcel"
	local tall: number
	if kind == "MultiDrop" then
		local layer = STACK[index]
		carton(model, layer.size, CARD, layer.tape)
		tall = layer.size.Y
	else
		tall = (BUILD[kind] or BUILD.Standard)(model)
	end
	model.WorldPivot = CFrame.identity
	return model, tall / 2
end

-- Where parcels stand on this car, from the model's pivot: on the roof, in the bed of a pickup or on the deck of an open car
function Parcels.spot(id: string): CFrame
	return CFrame.new(RoofSpots[id])
end

-- Where that piece sits, from that spot
function Parcels.place(kind: string, index: number, half: number): CFrame
	local below, turn = 0, 0
	if kind == "MultiDrop" then
		for i = 1, index - 1 do
			below += STACK[i].size.Y
		end
		turn = STACK[index].turn
	end
	return CFrame.new(0, below + half - PRESS, 0) * CFrame.Angles(0, turn, 0)
end

-- How far a hat with its bottom at `hat` has to move to stand on top of the load. Nothing where the two are not in each
-- other's way, such as a parcel in the bed of a pickup. Both are from the model's pivot
function Parcels.hatLift(id: string, kind: string, doors: number, hat: Vector3): Vector3
	local spot = RoofSpots[id]
	if math.abs(hat.Z - spot.Z) > HAT_NEAR then
		return Vector3.zero
	end
	local top = Parcels.count(kind, doors)
	local piece, half = Parcels.piece(kind, top)
	piece:Destroy()
	return spot + Vector3.new(0, Parcels.place(kind, top, half).Y + half - PRESS, 0) - hat
end

-- Everything that goes on the roof, standing on that spot
function Parcels.load(kind: string, doors: number, at: CFrame): Model
	local all = Instance.new("Model")
	for i = 1, Parcels.count(kind, doors) do
		local piece, half = Parcels.piece(kind, i)
		piece:PivotTo(at * Parcels.place(kind, i, half))
		piece.Parent = all
	end
	return all
end

return Parcels
