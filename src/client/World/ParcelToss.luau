--!strict
--[[
	The end of a delivery: the parcel leaps off the roof, turns over twice in the air and thumps down on the doorstep, where it
	stays for a while. Only to look at: the server has already paid, the player keeps driving, and the camera does no more than
	glance over. The results wait for it to land (UI/Results).

	The doorstep comes from the map data (`step` in CityData). A city block without a door of its own has none, so there the
	parcel goes to the foot of the wall across the pavement.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityData = require(Shared.CityData)
local RoadNetwork = require(Shared.RoadNetwork)
local VehicleGeometry = require(Shared.VehicleGeometry)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local FollowCamera = require(script.Parent.Parent.Drive.FollowCamera)
local Store = require(script.Parent.Parent.Store)

local ParcelToss = {}
ParcelToss.Longest = 1.15 -- seconds in the air, for the furthest door
local SHORTEST = 0.75
local HOP = 0.26 -- the little bounce after landing
local STAYS = 14 -- seconds on the doorstep
local TURNS = 2 -- whole turns, so it lands the right way up
local CLEAR = 3 -- studs of air a surface needs above it to be a doorstep, and not the ground under a porch
local SCENERY = { Plants = true, Props = true, Cars = true, Backdrop = true, Roadside = true }

local folder: Folder

local function rayFor(ground: boolean): RaycastParams?
	local city = Workspace:FindFirstChild("City")
	if not city then
		return nil
	end
	local solid: { Instance } = { Workspace.Terrain }
	for _, group in city:GetChildren() do
		if not SCENERY[group.Name] and (ground or group.Name ~= "Ground") then
			table.insert(solid, group)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = solid
	params.IgnoreWater = true
	return params
end

-- The floor at this spot: the lowest surface somebody could stand on. `level` is the height of the road
local function floor(x: number, z: number, level: number): number
	local params = rayFor(true)
	local best, above = nil :: number?, math.huge
	local from = level + 26
	while params and from > level - 12 do
		local hit = Workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, level - 12 - from, 0), params)
		if not hit then
			break
		end
		local y = hit.Position.Y
		if hit.Normal.Y > 0.6 and above - y >= CLEAR then
			best = y
		end
		above = math.min(above, y)
		from = y - 0.15
	end
	return best or level
end

-- Where a parcel for this address lands, and which way is out of the door
function ParcelToss.doorstep(id: string, level: number): (Vector3, Vector3)
	local location = RoadNetwork.LocationById[id] :: any
	local kerb = Vector3.new(location.x, 0, location.z)
	local x, z
	if location.step then
		x, z = location.step[1], location.step[2]
	else
		-- straight over the pavement, away from the road
		local a, b = CityData.Nodes[location.edge[1]], CityData.Nodes[location.edge[2]]
		local along = Vector3.new(b.x - a.x, 0, b.z - a.z).Unit
		local away = Vector3.new(-along.Z, 0, along.X)
		if (kerb - Vector3.new(a.x, 0, a.z)):Dot(away) < 0 then
			away = -away
		end
		local params = rayFor(false)
		local hit = params and Workspace:Raycast(kerb + Vector3.new(0, level + 3, 0), away * 70, params)
		local spot = kerb + away * (if hit then math.max(8, hit.Distance - 2.6) else 18)
		x, z = spot.X, spot.Z
	end
	local out = kerb - Vector3.new(x, 0, z)
	return Vector3.new(x, floor(x, z, level), z), if out.Magnitude > 0.1 then out.Unit else Vector3.zAxis
end

local function dust(at: Vector3)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = at
	spot.Parent = Workspace.Terrain
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Color = ColorSequence.new(Color3.fromRGB(226, 222, 212))
	puff.Lifetime, puff.Speed = NumberRange.new(0.4, 0.75), NumberRange.new(4, 8)
	puff.SpreadAngle, puff.Drag = Vector2.new(80, 80), 5
	puff.Size = NumberSequence.new(0.8, 3.2)
	puff.Transparency = NumberSequence.new(0.45, 1)
	puff.Enabled = false
	puff.Parent = spot
	puff:Emit(12)
	task.delay(1.5, spot.Destroy, spot)
end

local function fly(parcel: Model, from: CFrame, floorAt: Vector3, out: Vector3, seconds: number)
	local tall = parcel:GetExtentsSize().Y / 2
	local start, landing = from.Position, floorAt + Vector3.new(0, tall, 0)
	local flat = Vector3.new(landing.X - start.X, 0, landing.Z - start.Z)
	local axis = if flat.Magnitude > 0.1 then Vector3.yAxis:Cross(flat.Unit) else Vector3.xAxis -- end over end, the way it flies
	local arc = 3 + flat.Magnitude * 0.09
	local rest = CFrame.lookAt(Vector3.zero, out) * CFrame.Angles(0, 0.3, 0) -- a little askew, as if thrown
	local body = parcel.PrimaryPart or parcel:FindFirstChildWhichIsA("BasePart", true) :: BasePart

	local t, landed = 0, false
	while parcel.Parent and t < seconds + HOP do
		t += RunService.PreRender:Wait()
		if t < seconds then
			local u = t / seconds
			local at = start:Lerp(landing, u) + Vector3.new(0, arc * 4 * u * (1 - u), 0)
			parcel:PivotTo(CFrame.new(at) * CFrame.fromAxisAngle(axis, u * TURNS * 2 * math.pi) * from.Rotation:Lerp(rest, u))
		else
			if not landed then
				landed = true
				Audio.playAt("Landing", body, 0.8, 1.5)
				dust(floorAt)
			end
			local u = math.min(1, (t - seconds) / HOP)
			local up = 4 * u * (1 - u)
			parcel:PivotTo(CFrame.new(landing + Vector3.new(0, up * 0.7, 0)) * CFrame.fromAxisAngle(axis, up * 0.16) * rest)
		end
	end
	if not parcel.Parent then
		return
	end
	parcel:PivotTo(CFrame.new(landing) * rest)
	task.wait(STAYS)
	for _, part in parcel:GetDescendants() do
		if part:IsA("BasePart") or part:IsA("Decal") then
			TweenService:Create(part, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		end
	end
	task.delay(0.7, parcel.Destroy, parcel)
end

-- Throws a parcel from the car to this address. Returns how long it is in the air, or 0 when there is nothing to see
function ParcelToss.throw(id: string, last: boolean): number
	local ride = DriveController.ride
	if not ride or not RoadNetwork.LocationById[id] then
		return 0
	end
	local spot = VehicleGeometry[ride.id].cargo
	local from = ride.model:GetPivot() * CFrame.new(spot[1], spot[2], spot[3])
	local at, out = ParcelToss.doorstep(id, ride.chassis.Position.Y - 2)
	local far = (at - from.Position).Magnitude
	if far > 160 then
		return 0
	end
	local loaded = ride.model:FindFirstChild("Cargo")
	if last and loaded then -- the server takes it off as well, but word of that can come a moment later
		for _, part in loaded:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = 1
			end
		end
	end

	local parcel = ReplicatedStorage:WaitForChild("Assets").Props.DeliveryBox:Clone() :: Model
	parcel.Name = "ThrownParcel"
	for _, part in parcel:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		end
	end
	parcel:PivotTo(from)
	parcel.Parent = folder
	local seconds = SHORTEST + (ParcelToss.Longest - SHORTEST) * math.clamp((far - 15) / 45, 0, 1)
	Audio.play("Whoosh", 0.7, 1.15)
	FollowCamera.glance(at, seconds + HOP + 0.3)
	task.spawn(fly, parcel, from, at, out, seconds)
	return seconds + HOP
end

function ParcelToss.start()
	folder = Instance.new("Folder")
	folder.Name = "ThrownParcels"
	folder.Parent = Workspace

	-- one for every door of a round; the last one is thrown when the pay arrives
	local job, stop = "", 0
	Store.on("Delivery", function(d)
		if not d or d.stage ~= "ToDropoff" then
			job = ""
			return
		end
		if d.job.id == job and d.stop > stop then
			ParcelToss.throw(d.job.dropoffs[stop], false)
		end
		job, stop = d.job.id, d.stop
	end)
end

return ParcelToss
