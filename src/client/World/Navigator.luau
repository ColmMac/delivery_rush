--!strict
--[[
	GPS: works out the route to the current target and draws it in the world (chevrons + marker).

	The arrows start at the car itself. They lead to the road, along it, and off it again at the end. When the way
	is behind the car they start in front of it and curl round, so there is always something to follow on screen.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local RoadNetwork = require(Shared.RoadNetwork)

local Store = require(script.Parent.Parent.Store)

export type Target = { x: number, z: number, name: string, color: Color3, radius: number }

local Navigator = {}
Navigator.target = nil :: Target?
Navigator.route = {} :: { RoadNetwork.Point }
Navigator.path = {} :: { RoadNetwork.Point } -- the route starting from the player, for the maps
Navigator.distance = 0
Navigator.walk = nil :: Target? -- where to go on foot, in a straight line; set by UI/Coach

local CHEVRONS, SPACING = 22, 15
local ROAD_HALF = 24 -- closer than this to the middle of a road counts as being on it
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Include
local override: Target? = nil
local folder: Folder
local arms: { BasePart } = {}
local marker: Model
local beam: BasePart
local ring: BasePart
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
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = 20
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = ""
	label.Parent = gui
	gui.Parent = ring
	marker.Parent = folder
	folder.Parent = Workspace
end

-- Temporary destination such as the race track; nil returns to the delivery
function Navigator.setOverride(target: Target?)
	override = target
end

-- Following the arrows somewhere other than a delivery
function Navigator.guiding(): boolean
	return override ~= nil
end

local function chooseTarget(): Target?
	if override then
		return override
	elseif Navigator.walk then
		return Navigator.walk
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
		color = if collecting then Color3.fromRGB(63, 156, 235) else Color3.fromRGB(25, 195, 125),
	}
end

local function refreshRoute()
	local target, p = chooseTarget(), Navigator.position()
	if target and p then
		if override and (Vector2.new(p.X, p.Z) - Vector2.new(target.x, target.z)).Magnitude < target.radius then
			override = nil
			return refreshRoute()
		end
		if target == Navigator.walk then
			Navigator.route = { { x = p.X, z = p.Z }, { x = target.x, z = target.z } }
			Navigator.distance = (Vector2.new(p.X, p.Z) - Vector2.new(target.x, target.z)).Magnitude
		else
			Navigator.route, Navigator.distance = RoadNetwork.route(p.X, p.Z, target.x, target.z)
		end
	else
		Navigator.route, Navigator.distance = {}, 0
	end
	Navigator.target = target
end

-- The route from where the player is now. Passed bits are dropped, so it never points back at a road already driven.
-- Also returns how long the first stretch is, which may cross grass and pavements.
local function fromPlayer(p: Vector3, target: Target): ({ RoadNetwork.Point }, number)
	local route = Navigator.route
	local here, goal = { x = p.X, z = p.Z }, { x = target.x, z = target.z }
	if #route < 2 or target == Navigator.walk then
		return { here, goal }, math.huge
	end
	-- nearest place on the first part of the route
	local best, bestAt, walked = math.huge, 0, 0
	for i = 1, #route - 1 do
		local a, b = route[i], route[i + 1]
		local dx, dz = b.x - a.x, b.z - a.z
		local len = math.sqrt(dx * dx + dz * dz)
		local t = if len > 0 then math.clamp(((p.X - a.x) * dx + (p.Z - a.z) * dz) / (len * len), 0, 1) else 0
		local off = (a.x + dx * t - p.X) ^ 2 + (a.z + dz * t - p.Z) ^ 2
		if off < best then
			best, bestAt = off, walked + len * t
		end
		walked += len
		if walked > 160 then
			break
		end
	end
	-- on the road, join it a little way ahead; off the road, head for the nearest part of it
	local join = bestAt + (if best < ROAD_HALF ^ 2 then 26 else 6)
	local path = { here }
	walked = 0
	for i = 1, #route - 1 do
		local a, b = route[i], route[i + 1]
		local len = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
		if walked + len > join then
			if #path == 1 then
				local t = math.max(0, join - walked) / len
				table.insert(path, { x = a.x + (b.x - a.x) * t, z = a.z + (b.z - a.z) * t })
			end
			table.insert(path, b)
		end
		walked += len
	end
	table.insert(path, goal)
	return path, math.sqrt((path[2].x - p.X) ^ 2 + (path[2].z - p.Z) ^ 2)
end

-- Starts the arrows just ahead of the nose; when they have to go behind the car, bends them round in view first
local hookSide = 1
local function lead(path: { RoadNetwork.Point }, p: Vector3, look: Vector3): ({ RoadNetwork.Point }, number)
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else -Vector3.zAxis
	local right = Vector3.new(-flat.Z, 0, flat.X)
	local to = Vector3.new(path[2].x - p.X, 0, path[2].z - p.Z)
	if to.Magnitude < 1 or to.Unit:Dot(flat) > -0.25 then
		return path, 9
	end
	local side = to.Unit:Dot(right)
	if math.abs(side) > 0.25 then -- keep to one side while it is nearly straight behind
		hookSide = math.sign(side)
	end
	local a = p + flat * 10
	local b, c, d = p + flat * 34, p + flat * 34 + right * hookSide * 24, p + right * hookSide * 24
	local bent = {}
	for k = 0, 8 do
		local t = k / 8
		local at = a * (1 - t) ^ 3 + b * 3 * t * (1 - t) ^ 2 + c * 3 * t ^ 2 * (1 - t) + d * t ^ 3
		table.insert(bent, { x = at.X, z = at.Z })
	end
	for i = 2, #path do
		table.insert(bent, path[i])
	end
	return bent, 0
end

-- Height of the ground for an arrow. Grass and pavements are higher than the road and would bury it.
local function groundAt(x: number, z: number, near: number): number
	local hit = Workspace:Raycast(Vector3.new(x, near + 7, z), Vector3.new(0, -22, 0), rays)
	return if hit and hit.Normal.Y > 0.6 and hit.Position.Y < near + 3 then math.max(hit.Position.Y, 0) else 0
end

local function placeChevrons()
	local target = Navigator.target
	local character = Players.LocalPlayer.Character
	local root = character and character.PrimaryPart
	local index = 1
	if target and root then
		local p = root.Position
		local plain, first = fromPlayer(p, target)
		Navigator.path = plain
		local route, start = lead(plain, p, root.CFrame.LookVector)
		local total = 0
		for i = 1, #route - 1 do
			total += math.sqrt((route[i + 1].x - route[i].x) ^ 2 + (route[i + 1].z - route[i].z) ^ 2)
		end
		if #route > #plain then
			first += 90 -- the bend in front of the car may leave the road too
		end
		-- measured back from the goal, so the arrows stay put on the road and stream towards it as the car moves
		local nextAt, walked = start + (total - start + os.clock() * 12) % SPACING, 0
		for i = 1, #route - 1 do
			local a, b = route[i], route[i + 1]
			local dx, dz = b.x - a.x, b.z - a.z
			local len = math.sqrt(dx * dx + dz * dz)
			while len > 0 and index <= CHEVRONS and nextAt <= walked + len do
				local t = (nextAt - walked) / len
				local x, z = a.x + dx * t, a.z + dz * t
				local rough = nextAt < first + 12 or total - nextAt < 45
				local at = Vector3.new(x, 0.16 + (if rough then groundAt(x, z, p.Y) else 0), z)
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
	rays.FilterDescendantsInstances = { Workspace:WaitForChild("City"), Workspace.Terrain }
	Store.on("Delivery", function()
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
		placeChevrons()
		local target, p = Navigator.target, Navigator.position()
		if target and p then
			local pulse = 0.5 + 0.5 * math.sin(os.clock() * 4)
			local upright = CFrame.Angles(0, 0, math.rad(90))
			ring.Size = Vector3.new(0.3, target.radius * 2, target.radius * 2)
			ring.CFrame = CFrame.new(target.x, 0.2, target.z) * upright
			beam.CFrame = CFrame.new(target.x, 60, target.z) * upright
			ring.Color, beam.Color = target.color, target.color
			ring.Transparency = 0.45 + 0.25 * pulse
			local d = (Vector2.new(p.X, p.Z) - Vector2.new(target.x, target.z)).Magnitude
			beam.Transparency = math.clamp(1 - (d - 25) / 90, 0.78, 1)
			label.Text = `{target.name}\n{Format.distance(math.max(Navigator.distance, d))}`
			label.TextTransparency = 0
			label.TextStrokeTransparency = 0.4
		else
			ring.Transparency, beam.Transparency = 1, 1
			label.TextTransparency, label.TextStrokeTransparency = 1, 1
		end
	end)
end

return Navigator
