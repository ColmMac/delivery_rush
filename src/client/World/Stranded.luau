--!strict
-- The broken-down car beside the road (BreakdownService): smoke, hazard lights, a warning triangle and a sign over it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StreetCars = require(Shared.StreetCars)
local StyleConfig = require(Shared.StyleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleTemplates = require(Shared.VehicleTemplates)
local Audio = require(script.Parent.Parent.Audio)
local Store = require(script.Parent.Parent.Store)
local Icons = require(script.Parent.Parent.UI.Icons)

local Stranded = {}
Stranded.at = nil :: Vector3? -- read by the maps

type Scene = { model: Model, extras: Folder, lamps: { BasePart }, pivot: CFrame, leaving: number? }
local scene: Scene? = nil
local wanted = 0 -- the car takes a moment to make, and may no longer be wanted by then

local function piece(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.Parent = parent
	return p
end

local function clear()
	if scene then
		scene.model:Destroy()
		scene.extras:Destroy()
		scene = nil
	end
end

local function groundAt(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace:WaitForChild("City"), Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(x, 12, z), Vector3.new(0, -30, 0), params)
	return if hit then hit.Position.Y else 0
end

local function build(b: any)
	wanted += 1
	local mine = wanted
	clear()
	local id, style = StreetCars.pick(b.seed)
	local model = VehicleTemplates.clone(id)
	if mine ~= wanted then
		model:Destroy()
		return
	end
	StyleConfig.apply(model, id, style)
	for _, name in { "Seat", "Chassis" } do
		local part = model:FindFirstChild(name)
		if part then
			part:Destroy()
		end
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
		end
	end
	local g = VehicleGeometry[id]
	local pivot = CFrame.new(b.x, groundAt(b.x, b.z), b.z) * CFrame.Angles(0, b.heading, 0)
	model.WorldPivot = CFrame.identity
	model:PivotTo(pivot)
	model.Name = "Stranded"
	local extras = Instance.new("Folder")
	extras.Name = "StrandedExtras"

	local hull = piece(
		extras,
		Vector3.new(g.width - 0.4, 4.4, g.length - 0.4),
		pivot * CFrame.new(0, 2.4, (g.front + g.back) / 2),
		Color3.new(),
		Enum.Material.SmoothPlastic
	)
	hull.Transparency, hull.CanCollide = 1, true

	local lamps = {}
	for _, x in { -1, 1 } do
		for _, z in { g.front + 0.25, g.back - 0.25 } do
			local at = pivot * CFrame.new(x * (g.width / 2 - 0.55), g.clearance + 1.5, z)
			local lamp = piece(extras, Vector3.new(0.7, 0.32, 0.3), at, Color3.fromRGB(255, 160, 30), Enum.Material.Neon)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = lamp.Color, 11, 2.5
			light.Parent = lamp
			table.insert(lamps, lamp)
		end
	end

	local bonnet = piece(extras, Vector3.new(2.4, 0.2, 1.6), pivot * CFrame.new(0, g.clearance + 2.4, g.front + 2.2), Color3.new(), Enum.Material.SmoothPlastic)
	bonnet.Transparency = 1
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate, smoke.Lifetime, smoke.Speed = 16, NumberRange.new(2, 3.4), NumberRange.new(4, 7)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.Rotation, smoke.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-25, 25)
	smoke.Size = NumberSequence.new(1.6, 7)
	smoke.Color = ColorSequence.new(Color3.fromRGB(196, 200, 206), Color3.fromRGB(120, 124, 130))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.4, 0.7), NumberSequenceKeypoint.new(1, 1) })
	smoke.Acceleration = Vector3.new(1.2, 1, 0)
	smoke.Parent = bonnet

	-- the red triangle, a little way behind
	local foot = pivot * CFrame.new(0, 0.1, g.back + 9)
	local side = 2.1
	for i = 0, 2 do
		local arm = CFrame.new(0, side * 0.29, 0) * CFrame.Angles(0, 0, i * math.pi * 2 / 3) * CFrame.new(0, -side * 0.29, 0)
		piece(extras, Vector3.new(side, 0.3, 0.12), foot * arm, Color3.fromRGB(235, 48, 40), Enum.Material.Neon)
	end

	local gui = Instance.new("BillboardGui")
	gui.Size, gui.StudsOffset = UDim2.fromOffset(58, 58), Vector3.new(0, 9, 0)
	gui.AlwaysOnTop, gui.MaxDistance = true, 420
	local face = Icons.new("wrench")
	face.Size = UDim2.fromScale(1, 1)
	face.Parent = gui
	gui.Adornee = hull
	gui.Parent = extras

	model.Parent, extras.Parent = Workspace, Workspace
	scene = { model = model, extras = extras, lamps = lamps, pivot = pivot, leaving = nil }
	Stranded.at = pivot.Position
end

-- Good as new: off it goes
local function driveOff()
	local s = scene
	if s then
		s.extras:Destroy()
		s.leaving = os.clock()
		local part = s.model:FindFirstChildWhichIsA("BasePart", true)
		if part then
			Audio.playAt("Horn", part, 0.7)
		end
	end
end

function Stranded.start()
	local helped = false
	local shown = ""
	Store.on("Breakdown", function(b)
		if b then
			helped = b.helping
			local key = `{b.x} {b.z} {b.seed}`
			if key ~= shown then
				shown = key
				build(b)
			end
			return
		end
		shown, Stranded.at = "", nil
		wanted += 1
		if helped then
			driveOff()
		else
			clear()
		end
		helped = false
	end)
	RunService.Heartbeat:Connect(function()
		local s = scene
		if not s then
			return
		end
		if s.leaving then
			local t = os.clock() - s.leaving - 0.6
			if t > 5 then
				clear()
			elseif t > 0 then
				-- pulls out into its lane, then away
				local out = math.min(1, t / 1.6)
				local along = 7 * t * t
				s.model:PivotTo(s.pivot * CFrame.new(9 * out * out * (3 - 2 * out), -0.4 * out, -along))
			end
			return
		end
		local on = os.clock() % 0.9 < 0.45
		for _, lamp in s.lamps do
			lamp.Transparency = if on then 0 else 0.75
			(lamp :: any).PointLight.Enabled = on
		end
	end)
end

-- Studs from the player to the stranded car
function Stranded.distance(): number
	local character = Players.LocalPlayer.Character
	local root = character and character.PrimaryPart
	local at = Stranded.at
	return if root and at then (Vector2.new(root.Position.X, root.Position.Z) - Vector2.new(at.X, at.Z)).Magnitude else math.huge
end

return Stranded
