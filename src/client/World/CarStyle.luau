--!strict
-- Draws what players put on their cars: underglow, trails, and a name tag over everyone else's.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StyleConfig = require(Shared.StyleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)
local Kit = require(script.Parent.Parent.UI.Kit)
local C = Kit.Color

local CarStyle = {}
type Dressed = { made: { Instance }, trail: Trail?, tubes: { BasePart }, light: PointLight?, rainbow: boolean, chassis: BasePart }
local cars: { [Instance]: Dressed } = {}

local function glow(model: Model, chassis: BasePart, item: StyleConfig.Item, into: Dressed)
	local g = VehicleGeometry[model:GetAttribute("VehicleId") :: string]
	local pivot = model:GetPivot()
	for _, side in { -1, 1 } do
		local tube = Instance.new("Part")
		tube.Name = "Glow"
		tube.Size = Vector3.new(0.18, 0.18, math.abs(g.axles[2] - g.axles[1]) * 0.8)
		tube.Material = Enum.Material.Neon
		tube.Color = item.color :: Color3
		tube.CanCollide, tube.CanTouch, tube.CanQuery, tube.CastShadow, tube.Massless = false, false, false, false, true
		tube.CFrame = pivot * CFrame.new(side * (g.width / 2 - 0.25), g.clearance - 0.05, (g.axles[1] + g.axles[2]) / 2)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = chassis, tube
		weld.Parent = tube
		tube.Parent = model
		table.insert(into.made, tube)
		table.insert(into.tubes, tube)
	end
	local under = Instance.new("Attachment")
	under.Name = "Underneath"
	under.Position = chassis.CFrame:PointToObjectSpace(pivot * Vector3.new(0, 0.6, 0))
	under.Parent = chassis
	local light = Instance.new("PointLight")
	light.Color = item.color :: Color3
	light.Brightness = 4
	light.Range = 13
	light.Parent = under
	into.light = light
	into.rainbow = item.rainbow == true
	table.insert(into.made, under)
end

local function trail(model: Model, chassis: BasePart, item: StyleConfig.Item, into: Dressed)
	local g = VehicleGeometry[model:GetAttribute("VehicleId") :: string]
	local pivot = model:GetPivot()
	local ends = {}
	for i, side in { -1, 1 } do
		local at = Instance.new("Attachment")
		at.Name = `Trail{i}`
		at.Position = chassis.CFrame:PointToObjectSpace(pivot * Vector3.new(side * g.width * 0.42, g.clearance + 1, math.max(g.front, g.back)))
		at.Parent = chassis
		ends[i] = at
		table.insert(into.made, at)
	end
	local ribbon = Instance.new("Trail")
	ribbon.Attachment0, ribbon.Attachment1 = ends[1], ends[2]
	ribbon.Color = ColorSequence.new(item.color :: Color3)
	ribbon.Transparency = NumberSequence.new(0.45, 1)
	ribbon.LightEmission = 0.7
	ribbon.Lifetime = 0.55
	ribbon.Enabled = false
	ribbon.Parent = chassis
	into.trail = ribbon
	table.insert(into.made, ribbon)
end

local function tag(model: Model, chassis: BasePart, into: Dressed)
	local owner = Players:GetPlayerByUserId(model:GetAttribute("Owner") :: number)
	if not owner or owner == Players.LocalPlayer then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Size = UDim2.fromOffset(200, 44)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	gui.MaxDistance = 170
	gui.Adornee = chassis
	for i, line in { { owner.DisplayName, C.text, 17 }, { model:GetAttribute("Title") or "", C.amber, 13 } } do
		Kit.new("TextLabel", {
			Text = line[1],
			TextColor3 = line[2],
			TextSize = line[3],
			Position = UDim2.fromOffset(0, (i - 1) * 21),
			Size = UDim2.new(1, 0, 0, 20),
			Parent = gui,
		}, { Kit.new("UIStroke", { Color = C.bg, Thickness = 2 }) })
	end
	gui.Parent = model
	table.insert(into.made, gui)
end

local function dress(model: Model)
	local old = cars[model]
	if old then
		for _, item in old.made do
			item:Destroy()
		end
		cars[model] = nil
	end
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	if not chassis or not model:GetAttribute("VehicleId") then
		return
	end
	local new: Dressed = { made = {}, trail = nil, tubes = {}, light = nil, rainbow = false, chassis = chassis }
	local lit, ribbon = StyleConfig.ById[model:GetAttribute("Glow") or ""], StyleConfig.ById[model:GetAttribute("Trail") or ""]
	if lit then
		glow(model, chassis, lit, new)
	end
	if ribbon then
		trail(model, chassis, ribbon, new)
	end
	tag(model, chassis, new)
	cars[model] = new
end

function CarStyle.start()
	local folder = Workspace:WaitForChild("Vehicles")
	local function watch(model: Instance)
		model:WaitForChild("Chassis", 10)
		local waiting = false
		local function later()
			if not waiting then -- several attributes change together
				waiting = true
				task.defer(function()
					waiting = false
					if model.Parent then
						dress(model :: Model)
					end
				end)
			end
		end
		for _, name in { "Glow", "Trail", "Title" } do
			model:GetAttributeChangedSignal(name):Connect(later)
		end
		later()
	end
	folder.ChildAdded:Connect(watch)
	folder.ChildRemoved:Connect(function(model)
		cars[model] = nil
	end)
	for _, model in folder:GetChildren() do
		task.spawn(watch, model)
	end
	RunService.Heartbeat:Connect(function()
		for _, car in cars do
			if car.trail then
				car.trail.Enabled = not car.chassis.Anchored and car.chassis.AssemblyLinearVelocity.Magnitude > 45
			end
			if car.rainbow then
				local color = Color3.fromHSV(os.clock() * 0.25 % 1, 0.75, 1)
				for _, tube in car.tubes do
					tube.Color = color
				end
				if car.light then
					car.light.Color = color
				end
			end
		end
	end)
end

return CarStyle
