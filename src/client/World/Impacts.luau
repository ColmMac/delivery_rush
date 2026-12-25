--!strict
--[[
	What a crash sounds and looks like, and what it does to a fragile parcel. DriveController says when the car was
	knocked and how hard; this plays the thud, throws sparks from where it was hit, and works out whether it was a car.

	Traffic and parked cars exist only on this client, and they give way when hit, so the server cannot tell such a crash
	from braking. It is told how fast the two came together instead (DeliveryService). Walls it notices by itself.
]]
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DeliveryConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").DeliveryConfig)
local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)

local Impacts = {}
local SPREAD = 0.1 -- seconds over which the engine may spread one collision
local BOUNCE = 0.1 -- elasticity of car against car
local HEAVY = 22 -- change of speed that sounds like a crash instead of a bump
local QUIET = 0.35 -- seconds between two thuds
local TOUCH = 2 -- studs between two boxes that count as touching

type Knock = { at: number, change: Vector3, weight: number? } -- weight: of the car that was hit, if it was one
local current: Knock? = nil

-- How far apart two boxes are, seen from above and measured along the first one's sides
local function gap(a: BasePart, b: BasePart): number
	local at = a.CFrame:PointToObjectSpace(b.Position)
	local turned = math.abs(a.CFrame.LookVector:Dot(b.CFrame.LookVector))
	local across = math.sqrt(math.max(0, 1 - turned * turned))
	local long = (a.Size.Z + b.Size.Z * turned + b.Size.X * across) / 2
	local wide = (a.Size.X + b.Size.X * turned + b.Size.Z * across) / 2
	return math.max(math.abs(at.Z) - long, math.abs(at.X) - wide)
end

-- Weight of the traffic or parked car we are up against
local function struck(chassis: BasePart): number?
	local folder = Workspace:FindFirstChild("Bodies")
	for _, hull in if folder then folder:GetChildren() else {} do
		if hull:IsA("BasePart") and (hull.Position - chassis.Position).Magnitude < 30 and gap(chassis, hull) < TOUCH then
			return hull.AssemblyMass
		end
	end
	return nil
end

local spot: BasePart? = nil
local sparks: ParticleEmitter, dust: ParticleEmitter
local function emitters(): BasePart
	local made = spot
	if made then
		return made
	end
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency = "Impact", Vector3.new(1.5, 1, 1.5), 1
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Enabled, sparks.LightEmission = false, 1
	sparks.Lifetime, sparks.Speed = NumberRange.new(0.2, 0.55), NumberRange.new(14, 38)
	sparks.SpreadAngle, sparks.Acceleration, sparks.Drag = Vector2.new(75, 75), Vector3.new(0, -70, 0), 1.5
	sparks.Size = NumberSequence.new(0.5, 0.05)
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 226, 150), Color3.fromRGB(255, 120, 30))
	sparks.Parent = part
	dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Enabled = false
	dust.Lifetime, dust.Speed = NumberRange.new(0.4, 0.9), NumberRange.new(4, 11)
	dust.SpreadAngle, dust.Drag = Vector2.new(80, 80), 3
	dust.Rotation = NumberRange.new(0, 360)
	dust.Size = NumberSequence.new(1.2, 4)
	dust.Color = ColorSequence.new(Color3.fromRGB(190, 190, 194))
	dust.Transparency = NumberSequence.new(0.6, 1)
	dust.Parent = part
	part.Parent = Workspace
	spot = part
	return part
end

local function show(ride: DriveController.Ride, change: Vector3)
	local hard = change.Magnitude
	if os.clock() - DriveController.thudAt > QUIET then
		DriveController.thudAt = os.clock()
		if hard > HEAVY then
			Audio.play("Crash", math.clamp(hard / 60, 0.5, 1), 1.1 - math.min(0.2, hard / 400))
		else
			Audio.play("Bump", math.clamp(hard / 24, 0.4, 0.9))
		end
	end
	-- it was hit on the side it was pushed away from
	local chassis = ride.chassis
	local cf, size = chassis.CFrame, chassis.Size
	local way = cf:VectorToObjectSpace(-change.Unit)
	local reach = math.min(size.X / 2 / math.max(math.abs(way.X), 0.01), size.Z / 2 / math.max(math.abs(way.Z), 0.01))
	local part = emitters()
	part.CFrame = CFrame.new(cf * Vector3.new(way.X * reach, 0, way.Z * reach))
	sparks:Emit(math.floor(math.clamp(hard * 0.6, 5, 32)))
	if hard > HEAVY then
		dust:Emit(math.floor(math.clamp(hard * 0.15, 3, 9)))
	end
end

-- The whole of a collision is in: hard enough to crack what is on the roof?
local function report(knock: Knock)
	local ride, d = DriveController.ride, Store.get("Delivery")
	local weight = knock.weight
	if not ride or not weight or not d or d.stage ~= "ToDropoff" or not DeliveryConfig.Types[d.job.type].fragile then
		return
	end
	-- how fast they met, from how much our own speed changed: a light car takes less off us than a heavy one
	local closing = knock.change.Magnitude * (1 + ride.chassis.AssemblyMass / weight) / (1 + BOUNCE)
	if closing > DeliveryConfig.CarCrash then
		task.spawn(Net.call, "CargoHit", closing)
	end
end

function Impacts.start()
	DriveController.onKnock(function(ride, change)
		local knock = current
		if not knock then
			knock = { at = os.clock(), change = Vector3.zero, weight = nil }
			current = knock
			show(ride, change)
		end
		local k = knock :: Knock
		k.change += change
		k.weight = k.weight or struck(ride.chassis)
	end)
	RunService.Heartbeat:Connect(function()
		local knock = current
		if knock and os.clock() - knock.at > SPREAD then
			current = nil
			report(knock)
		end
	end)
end

return Impacts
