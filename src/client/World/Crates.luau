--!strict
-- Things to drive through during events: supply crates and dash flags (visual only; the server decides who collects).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Store = require(script.Parent.Parent.Store)

local Crates = {}
local GOLD, FLAG = Color3.fromRGB(247, 201, 72), Color3.fromRGB(90, 190, 255)
local shown: { [string]: { model: Model, x: number, z: number } } = {}

local function ghost(part: BasePart)
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
end

local function crate(): Model
	local model = ReplicatedStorage:WaitForChild("Assets").Props.DeliveryBox:Clone() :: Model
	model:ScaleTo(1.7)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			ghost(part)
		end
	end
	local glow = Instance.new("Highlight")
	glow.FillTransparency = 0.7
	glow.FillColor = GOLD
	glow.OutlineColor = GOLD
	glow.Parent = model
	return model
end

-- A light column tall enough to see over the houses, with a ring on the road
local function flag(): Model
	local model = Instance.new("Model")
	for _, shape in { { 90, 3, 0.72 }, { 0.5, 22, 0.45 } } do
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(shape[1], shape[2], shape[2])
		part.CFrame = CFrame.new(0, shape[1] / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
		part.Transparency = shape[3]
		part.Material = Enum.Material.Neon
		part.Color = FLAG
		part.Anchored = true
		ghost(part)
		part.Parent = model
		model.PrimaryPart = part
	end
	return model
end

function Crates.start()
	Store.on("TownEvent", function(event)
		local live = {}
		for kind, make in { crates = crate, points = flag } :: { [string]: () -> Model } do
			for _, spot in event and event[kind] or {} do
				local key = `{kind}{event.endsAt}:{spot.id}`
				live[key] = true
				if not shown[key] then
					local model = make()
					if kind == "points" then
						model:PivotTo(CFrame.new(spot.x, 0, spot.z) * model:GetPivot())
					end
					model.Parent = Workspace
					shown[key] = { model = model, x = spot.x, z = spot.z }
				end
			end
		end
		for key, item in shown do
			if not live[key] then
				item.model:Destroy()
				shown[key] = nil
			end
		end
	end)
	RunService.PreRender:Connect(function()
		local t = os.clock()
		for key, item in shown do
			if key:sub(1, 6) == "crates" then
				item.model:PivotTo(CFrame.new(item.x, 1.6 + math.sin(t * 2) * 0.5, item.z) * CFrame.Angles(0, t * 1.4, 0))
			end
		end
	end)
end

return Crates
