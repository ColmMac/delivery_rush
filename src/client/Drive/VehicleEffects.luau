--!strict
-- Cosmetics for every nearby car: spinning and steering wheels, brake lights, engine and tyre audio.
local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CosmeticConfig = require(Shared.CosmeticConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)

local Audio = require(script.Parent.Parent.Audio)
local DayNight = require(script.Parent.Parent.World.DayNight)
local DriveController = require(script.Parent.DriveController)

local VehicleEffects = {}
local WHEELS = { "FL", "FR", "RL", "RR" } -- same order as DriveController's mounts
local RANGE = 280

type Rig = {
	model: Model,
	chassis: BasePart,
	hubs: { Weld },
	rest: { CFrame },
	brakes: { BasePart },
	headlights: { SpotLight },
	engine: Sound,
	accelerate: Sound,
	skid: Sound,
	spin: number,
	steer: number,
	id: string,
	flame: ParticleEmitter?,
	smoke: { ParticleEmitter },
	near: boolean,
}
local rigs: { [Instance]: Rig } = {}

local function emitter(parent: BasePart, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for name, value in props do
		(e :: any)[name] = value
	end
	e.Enabled = false
	e.Parent = parent
	return e
end

-- Underglow: a neon strip under each sill and one light, all local to this client
local function setGlow(model: Model, chassis: BasePart, index: number?)
	local old = model:FindFirstChild("Underglow")
	if old then
		old:Destroy()
	end
	local glow = CosmeticConfig.Glows[index or 0]
	if not glow then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Underglow"
	for _, side in { -1, 1 } do
		local strip = Instance.new("Part")
		strip.Name = "Strip"
		strip.Size = Vector3.new(0.25, 0.15, chassis.Size.Z * 0.5)
		strip.Color, strip.Material = glow.color, Enum.Material.Neon
		strip.CanCollide, strip.CanTouch, strip.CanQuery, strip.CastShadow, strip.Massless = false, false, false, false, true
		strip.CFrame = chassis.CFrame * CFrame.new(side * chassis.Size.X * 0.42, -chassis.Size.Y / 2 - 0.1, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = chassis, strip
		weld.Parent = strip
		strip.Parent = folder
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = glow.color, 13, 2.5, false
	light.Parent = folder:FindFirstChild("Strip")
	folder.Parent = model
end

local function build(model: Model): Rig?
	local id = model:GetAttribute("VehicleId")
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	local wheels = model:FindFirstChild("Wheels")
	local body = model:FindFirstChild("Body")
	if type(id) ~= "string" or not chassis or not wheels or not body then
		return nil
	end
	-- check first: giving up halfway would leave emitters behind on every retry
	for _, name in WHEELS do
		local tyre = wheels:FindFirstChild(name) and (wheels :: any)[name]:FindFirstChild("Tyre")
		local hub = tyre and tyre:FindFirstChild("Hub")
		if not hub or not hub:GetAttribute("Rest") then
			return nil
		end
	end
	local hubs, rest, smoke = {}, {}, {}
	for i, name in WHEELS do
		local wheel = wheels:FindFirstChild(name)
		local tyre = wheel and wheel:FindFirstChild("Tyre")
		local hub = tyre and tyre:FindFirstChild("Hub")
		hubs[i], rest[i] = hub :: Weld, hub:GetAttribute("Rest") :: any
		if i > 2 then
			table.insert(
				smoke,
				emitter(tyre :: BasePart, {
					Texture = "rbxasset://textures/particles/smoke_main.dds",
					Rate = 26,
					Lifetime = NumberRange.new(0.5, 0.9),
					Speed = NumberRange.new(1, 4),
					SpreadAngle = Vector2.new(40, 40),
					Color = ColorSequence.new(Color3.fromRGB(225, 228, 232)),
					Transparency = NumberSequence.new(0.55, 1),
					Size = NumberSequence.new(1.6, 5),
					Rotation = NumberRange.new(0, 360),
				})
			)
		end
	end
	local brakes, headlights = {}, {}
	for _, part in body:GetChildren() do
		if part.Name == "BrakeLight" then
			table.insert(brakes, part :: BasePart)
		elseif part.Name == "Headlight" then
			local beam = Instance.new("SpotLight")
			beam.Face, beam.Angle, beam.Range, beam.Brightness = Enum.NormalId.Front, 70, 60, 4
			beam.Color, beam.Shadows, beam.Enabled = Color3.fromRGB(255, 244, 220), false, false
			beam.Parent = part
			table.insert(headlights, beam)
		end
	end
	local flame = #brakes > 0
			and emitter(brakes[1], {
				Texture = "rbxasset://textures/particles/fire_main.dds",
				Rate = 70,
				Lifetime = NumberRange.new(0.12, 0.22),
				Speed = NumberRange.new(8, 14),
				EmissionDirection = Enum.NormalId.Back,
				Color = ColorSequence.new(Color3.fromRGB(96, 190, 255), Color3.fromRGB(255, 150, 60)),
				LightEmission = 1,
				Size = NumberSequence.new(1.3, 0.2),
				Transparency = NumberSequence.new(0.1, 1),
			})
		or nil
	local function loop(name: string): Sound
		local sound = Audio.create(name, chassis :: BasePart)
		sound.RollOffMaxDistance = 220
		sound.RollOffMinDistance = 14
		sound.Volume = 0
		if sound.SoundId ~= "" then
			sound:Play()
		end
		return sound
	end
	setGlow(model, chassis, model:GetAttribute("Glow"))
	local horn = Audio.create("Horn", chassis)
	horn.RollOffMinDistance, horn.RollOffMaxDistance = 18, 260
	model:GetAttributeChangedSignal("Honk"):Connect(function()
		local ride = DriveController.ride
		if horn.SoundId ~= "" and not (ride and ride.model == model) then -- the driver has already heard it
			horn:Play()
		end
	end)
	model:GetAttributeChangedSignal("Glow"):Connect(function()
		setGlow(model, chassis, model:GetAttribute("Glow"))
	end)
	return {
		model = model,
		chassis = chassis,
		hubs = hubs,
		rest = rest,
		brakes = brakes,
		headlights = headlights,
		id = id,
		spin = 0,
		steer = 0,
		engine = loop("Engine"),
		accelerate = loop("Accelerate"),
		skid = loop("Skid"),
		flame = flame,
		smoke = smoke,
		near = false,
	}
end

local function animate(rig: Rig, dt: number, cameraPosition: Vector3)
	local chassis = rig.chassis
	local cf = chassis.CFrame
	if (cf.Position - cameraPosition).Magnitude > RANGE then
		if rig.near then -- leave nothing smoking or humming once out of sight
			rig.near = false
			for _, smoke in rig.smoke do
				smoke.Enabled = false
			end
			rig.engine.Volume, rig.accelerate.Volume, rig.skid.Volume = 0, 0, 0
		end
		return
	end
	rig.near = true
	local g = VehicleGeometry[rig.id]
	local stats = VehicleConfig.ById[rig.id]
	local ride = DriveController.ride
	local mine = ride ~= nil and ride.model == rig.model
	local velocity = if chassis.Anchored then Vector3.zero else chassis.AssemblyLinearVelocity
	local speed = velocity:Dot(cf.LookVector)
	local sideways = math.abs(velocity:Dot(cf.RightVector))

	local steer = 0
	if mine then
		steer = DriveController.telemetry.steerAngle
	elseif math.abs(speed) > 4 then
		steer = math.clamp(math.atan(-chassis.AssemblyAngularVelocity.Y * (g.axles[2] - g.axles[1]) / speed), -0.6, 0.6)
	end
	rig.steer += (steer - rig.steer) * math.min(1, dt * 14)
	rig.spin = (rig.spin + speed / (g.wheel / 2) * dt) % (2 * math.pi)
	for i, hub in rig.hubs do
		local rest = rig.rest[i]
		local drop = if mine then DriveController.drops[i] else 0
		hub.C0 = CFrame.new(rest.Position - Vector3.new(0, drop, 0))
			* CFrame.Angles(0, if i <= 2 then -rig.steer else 0, 0)
			* CFrame.Angles(-rig.spin, 0, 0)
			* rest.Rotation
	end

	local throttle = if mine then DriveController.throttle else 0.5
	local braking = mine and throttle < 0 and speed > 2
	for _, light in rig.brakes do
		light.Color = if braking then Color3.fromRGB(255, 40, 30) else Color3.fromRGB(150, 32, 30)
	end
	local dark = DayNight.darkness > 0.35 and not chassis.Anchored
	for _, beam in rig.headlights do
		beam.Enabled = dark
	end
	local skidding = sideways > 9 and math.abs(speed) > 10
	for _, smoke in rig.smoke do
		smoke.Enabled = skidding
	end
	if rig.flame then
		rig.flame.Enabled = mine and DriveController.nitroActive
	end

	-- engine note climbs through fake gears
	local occupied = not chassis.Anchored
	local fraction = math.clamp(math.abs(speed) / stats.topSpeed, 0, 1)
	local gear = fraction * stats.gears
	local revs = if gear >= stats.gears - 0.01 then 1 else 0.35 + 0.65 * (gear % 1)
	revs = math.max(revs * math.min(1, 0.3 + gear), 0.12)
	local pitch = stats.enginePitch
	local goal = pitch[1] + (pitch[2] - pitch[1]) * revs
	rig.engine.PlaybackSpeed += (goal - rig.engine.PlaybackSpeed) * math.min(1, dt * 9)
	rig.engine.Volume = if occupied then 0.18 + 0.2 * math.abs(throttle) else 0
	rig.accelerate.PlaybackSpeed = rig.engine.PlaybackSpeed
	rig.accelerate.Volume = if occupied and throttle > 0 then 0.22 * throttle else 0
	rig.skid.Volume = if skidding then math.clamp(sideways / 60, 0.1, 0.4) else 0
end

local boosting = false

-- Sounds and controller rumble that belong to your own car only
local function feedback()
	if DriveController.nitroActive ~= boosting then
		boosting = DriveController.nitroActive
		if boosting then
			Audio.play("Nitro")
		end
	end
end

local function rumble(strength: number, seconds: number)
	if UserInputService:GetLastInputType() ~= Enum.UserInputType.Gamepad1 or GuiService.ReducedMotionEnabled then
		return
	end
	HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, strength)
	task.delay(seconds, function()
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0)
	end)
end

function VehicleEffects.start()
	local crashedAt = 0
	DriveController.onImpact(function(lost)
		local strength = math.clamp(lost / 45, 0.25, 1)
		rumble(strength, 0.12 + 0.18 * strength)
		if os.clock() - crashedAt > 0.35 then
			crashedAt = os.clock()
			Audio.play("Crash", strength, 1.25 - 0.35 * strength)
		end
	end)
	local folder = Workspace:WaitForChild("Vehicles")
	folder.ChildRemoved:Connect(function(model)
		rigs[model] = nil
	end)
	RunService.PreRender:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		feedback()
		for _, model in folder:GetChildren() do
			local rig = rigs[model]
			if not rig then
				rig = build(model :: Model) :: Rig
				rigs[model] = rig
			end
			if rig then
				animate(rig, dt, camera.CFrame.Position)
			end
		end
	end)
end

return VehicleEffects
