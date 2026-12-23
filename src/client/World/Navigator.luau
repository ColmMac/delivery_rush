--!strict
-- GPS: works out the route to the current target and draws it in the world (chevrons + marker).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityData = require(Shared.CityData)
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local RoadNetwork = require(Shared.RoadNetwork)
local SprintConfig = require(Shared.SprintConfig)

local Store = require(script.Parent.Parent.Store)

export type Target = { x: number, z: number, name: string, color: Color3, radius: number, middle: number? }

local Navigator = {}
Navigator.target = nil :: Target?
Navigator.route = {} :: { RoadNetwork.Point }
Navigator.distance = 0

local CHEVRONS, SPACING = 22, 15
local override: Target? = nil
local folder: Folder
local arms: { BasePart } = {}
local marker: Model
local beam: BasePart
local ring: BasePart
local bullseye: BasePart
local label: TextLabel

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.Neon
	for name, value in props do
		(p :: any)[name] = value
	end
	return p
end

function Navigator.position(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character.PrimaryPart
	return root and root.Position
end

local function build()
	folder = Instance.new("Folder")
	folder.Name = "Navigation"
	for i = 1, CHEVRONS * 2 do
		arms[i] = part({ Name = "Chevron", Size = Vector3.new(0.9, 0.12, 4.2), Transparency = 1, Parent = folder })
	end
	marker = Instance.new("Model")
	marker.Name = "Marker"
	beam = part({ Name = "Beam", Shape = Enum.PartType.Cylinder, Size = Vector3.new(120, 9, 9), Transparency = 0.8, Parent = marker })
	ring = part({ Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 34, 34), Transparency = 0.55, Parent = marker })
	bullseye = part({ Name = "Middle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 12, 12), Transparency = 1, Parent = marker })
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag"
	gui.Size = UDim2.fromOffset(190, 46)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 0, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = ring
	gui.StudsOffset = Vector3.new(0, 15, 0)
	label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 17
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = ""
	label.Parent = gui
	gui.Parent = ring
	marker.Parent = folder
	folder.Parent = Workspace
end

-- Temporary destination such as the dealership; nil returns to the delivery
function Navigator.setOverride(target: Target?)
	override = target
end

function Navigator.toDealership()
	local d = CityData.Points.dealer
	override = { x = d.x, z = d.z, name = "Rush Motors", color = Color3.fromRGB(247, 201, 72), radius = 20 }
end

local function chooseTarget(): Target?
	local sprint = Store.get("Sprint")
	if sprint and sprint.active then
		local points = SprintConfig.course(sprint.week).points
		local p = points[sprint.next]
		local name = if sprint.next == 1 then "Start line" elseif sprint.next == #points then "Finish" else `Checkpoint {sprint.next - 1}`
		return { x = p.x, z = p.z, name = name, color = Color3.fromRGB(190, 110, 255), radius = SprintConfig.Radius }
	end
	if override then
		return override
	end
	local delivery = Store.get("Delivery")
	if not delivery then
		return nil
	end
	local collecting = delivery.stage == "ToPickup"
	local location = RoadNetwork.LocationById[delivery.target]
	return {
		x = location.x,
		z = location.z,
		name = location.name,
		radius = DeliveryConfig.ZoneRadius,
		middle = DeliveryConfig.PerfectRadius,
		color = if collecting then Color3.fromRGB(63, 156, 235) else Color3.fromRGB(25, 195, 125),
	}
end

local function refreshRoute()
	local target, p = chooseTarget(), Navigator.position()
	if target and p then
		if override and target == override and (Vector2.new(p.X, p.Z) - Vector2.new(target.x, target.z)).Magnitude < target.radius then
			override = nil
			return refreshRoute()
		end
		Navigator.route, Navigator.distance = RoadNetwork.route(p.X, p.Z, target.x, target.z)
	else
		Navigator.route, Navigator.distance = {}, 0
	end
	Navigator.target = target
end

local function placeChevrons(offset: number)
	local route, target = Navigator.route, Navigator.target
	local index = 1
	if target then
		local nextAt, walked = 14 + offset, 0
		for i = 1, #route - 1 do
			local a, b = route[i], route[i + 1]
			local dx, dz = b.x - a.x, b.z - a.z
			local len = math.sqrt(dx * dx + dz * dz)
			while index <= CHEVRONS and nextAt <= walked + len do
				local t = (nextAt - walked) / len
				local at = Vector3.new(a.x + dx * t, 0.14, a.z + dz * t)
				local cf = CFrame.lookAt(at, at + Vector3.new(dx, 0, dz))
				local fade = 0.15 + 0.7 * (index / CHEVRONS)
				for side = -1, 1, 2 do
					local arm = arms[index * 2 - (if side < 0 then 1 else 0)]
					arm.CFrame = cf * CFrame.new(side * 1.35, 0, 0) * CFrame.Angles(0, side * math.rad(42), 0)
					arm.Transparency = fade
					arm.Color = target.color
				end
				index += 1
				nextAt += SPACING
			end
			walked += len
			if index > CHEVRONS then
				break
			end
		end
	end
	for i = index * 2 - 1, CHEVRONS * 2 do
		arms[i].Transparency = 1
	end
end

function Navigator.start()
	build()
	Store.on("Delivery", function()
		refreshRoute()
	end)
	Store.on("Sprint", function()
		refreshRoute()
	end)
	local routeTimer, drawTimer = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		routeTimer += dt
		drawTimer += dt
		if routeTimer > 0.35 then
			routeTimer = 0
			refreshRoute()
		end
		if drawTimer < 1 / 30 then
			return
		end
		drawTimer = 0
		placeChevrons((os.clock() * 12) % SPACING)
		local target, p = Navigator.target, Navigator.position()
		if target and p then
			local pulse = 0.5 + 0.5 * math.sin(os.clock() * 4)
			local upright = CFrame.Angles(0, 0, math.rad(90))
			ring.Size = Vector3.new(0.3, target.radius * 2, target.radius * 2)
			ring.CFrame = CFrame.new(target.x, 0.2, target.z) * upright
			beam.CFrame = CFrame.new(target.x, 60, target.z) * upright
			bullseye.CFrame = CFrame.new(target.x, 0.3, target.z) * upright
			bullseye.Size = Vector3.new(0.3, (target.middle or 1) * 2, (target.middle or 1) * 2)
			bullseye.Color, bullseye.Transparency = Color3.new(1, 1, 1), if target.middle then 0.55 else 1
			ring.Color, beam.Color = target.color, target.color
			ring.Transparency = 0.45 + 0.25 * pulse
			local d = (Vector2.new(p.X, p.Z) - Vector2.new(target.x, target.z)).Magnitude
			beam.Transparency = math.clamp(1 - (d - 25) / 90, 0.78, 1)
			label.Text = `{target.name}\n{Format.distance(math.max(Navigator.distance, d))}`
			label.TextTransparency = 0
			label.TextStrokeTransparency = 0.4
		else
			ring.Transparency, beam.Transparency, bullseye.Transparency = 1, 1, 1
			label.TextTransparency, label.TextStrokeTransparency = 1, 1
		end
	end)
end

return Navigator
