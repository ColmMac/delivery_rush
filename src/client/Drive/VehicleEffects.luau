--!strict
-- Cosmetics for every nearby car: spinning and steering wheels, brake lights, engine and tyre audio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared.SoundConfig)
local StyleConfig = require(Shared.StyleConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)

local Audio = require(script.Parent.Parent.Audio)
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
	low: Sound,
	high: Sound?,
	tone: EqualizerSoundEffect, -- muffles the engine when you lift off
	skid: Sound,
	wind: Sound,
	jet: Sound,
	revs: number,
	gear: number,
	load: number,
	horn: number,
	spin: number,
	steer: number,
	id: string,
	flame: ParticleEmitter?,
	smoke: { ParticleEmitter },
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

local function build(model: Model): Rig?
	local id = model:GetAttribute("VehicleId")
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	local wheels = model:FindFirstChild("Wheels")
	local body = model:FindFirstChild("Body")
	if type(id) ~= "string" or not chassis or not wheels or not body then
		return nil
	end
	local hubs, rest, smoke = {}, {}, {}
	for i, name in WHEELS do
		local wheel = wheels:FindFirstChild(name)
		local tyre = wheel and wheel:FindFirstChild("Tyre")
		local hub = tyre and tyre:FindFirstChild("Hub")
		if not hub or not hub:GetAttribute("Rest") then
			return nil
		end
		hubs[i], rest[i] = hub :: Weld, hub:GetAttribute("Rest") :: any
		if i > 2 then
			table.insert(smoke, emitter(tyre :: BasePart, {
				Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 26, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(40, 40),
				Color = ColorSequence.new(Color3.fromRGB(225, 228, 232)), Transparency = NumberSequence.new(0.55, 1),
				Size = NumberSequence.new(1.6, 5), Rotation = NumberRange.new(0, 360),
			}))
		end
	end
	local brakes = {}
	for _, part in body:GetChildren() do
		if part.Name == "BrakeLight" then
			table.insert(brakes, part :: BasePart)
		end
	end
	local flame = #brakes > 0 and emitter(brakes[1], {
		Texture = "rbxasset://textures/particles/fire_main.dds", Rate = 70, Lifetime = NumberRange.new(0.12, 0.22), Speed = NumberRange.new(8, 14), EmissionDirection = Enum.NormalId.Back,
		Color = ColorSequence.new(Color3.fromRGB(96, 190, 255), Color3.fromRGB(255, 150, 60)), LightEmission = 1,
		Size = NumberSequence.new(1.3, 0.2), Transparency = NumberSequence.new(0.1, 1),
	}) or nil
	emitter(chassis, {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 0, Lifetime = NumberRange.new(0.2, 0.5), Speed = NumberRange.new(18, 42), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -70, 0), LightEmission = 1, Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 140, 50)),
		Size = NumberSequence.new(0.7, 0.1), Transparency = NumberSequence.new(0, 1), Drag = 2,
	}).Name = "Sparks"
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
	local voice = VehicleConfig.ById[id].voice
	local low = loop(if voice == "Electric" then "Electric" else voice .. "Low")
	local high = if voice == "Electric" then nil else loop(voice .. "High")
	local tone = Instance.new("EqualizerSoundEffect")
	tone.Parent = low
	if high then
		tone = tone:Clone()
		tone.Parent = high
	end
	return {
		model = model, chassis = chassis, hubs = hubs, rest = rest, brakes = brakes, id = id, spin = 0, steer = 0,
		low = low, high = high, tone = tone, skid = loop("Skid"), wind = loop("Wind"), jet = loop("Nitro"), flame = flame, smoke = smoke,
		revs = 0.12, gear = 0, load = 0, horn = model:GetAttribute("Honk") or 0,
	}
end

local function animate(rig: Rig, dt: number, cameraPosition: Vector3)
	local chassis = rig.chassis
	local cf = chassis.CFrame
	if (cf.Position - cameraPosition).Magnitude > RANGE then
		return
	end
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
	local skidding = sideways > 9 and math.abs(speed) > 10
	for _, smoke in rig.smoke do
		smoke.Enabled = skidding
	end
	if rig.flame then
		rig.flame.Enabled = mine and DriveController.nitroActive
	end

	-- Engine: revs climb through pretend gears, dropping on each change. Two recordings, made at 30% and
	-- 75% revs, are pitched to match and crossfaded, so it growls low down and screams at the top.
	local occupied = not chassis.Anchored
	local fraction = math.clamp(math.abs(speed) / stats.topSpeed, 0, 1.15)
	local along = fraction * stats.gears
	local gear = math.min(math.floor(along), stats.gears - 1)
	local revs = if stats.gears == 1 then 0.15 + 0.8 * fraction else (if gear == 0 then 0.18 + 0.77 * along else 0.5 + 0.45 * (along - gear))
	if mine and math.abs(speed) < 6 and throttle ~= 0 then
		revs = math.max(revs, 0.34) -- a blip as you pull away
	end
	if mine and DriveController.nitroActive then
		revs += 0.12
	end
	if mine and gear > rig.gear and throttle > 0 and stats.gears > 1 then
		Audio.play("Shift", 0.6 + 0.4 * fraction)
		rig.load = 0 -- the driver lifts off for a moment
	end
	rig.gear = gear
	rig.revs += (math.clamp(revs, 0.14, 1.15) - rig.revs) * math.min(1, dt * 11)
	rig.load += (math.abs(throttle) - rig.load) * math.min(1, dt * 8)
	local tone = stats.enginePitch[2] / 1.9
	local volume = if occupied then (if mine then 0.55 else 0.4) + 0.45 * rig.load else 0
	rig.low.PlaybackSpeed = rig.revs / 0.3 * tone * (if rig.high then 1 else 0.4)
	local high = rig.high
	if high then
		high.PlaybackSpeed = rig.revs / 0.75 * tone
		local blend = math.clamp((rig.revs - 0.32) / 0.36, 0, 1) * math.pi / 2
		high.Volume = SoundConfig[high.Name].volume * volume * math.sin(blend)
		volume *= math.cos(blend)
	end
	rig.low.Volume = SoundConfig[rig.low.Name].volume * volume
	rig.tone.HighGain = -14 * (1 - rig.load)

	rig.skid.Volume = if skidding then SoundConfig.Skid.volume * math.clamp(sideways / 38, 0.25, 1) else math.max(0, rig.skid.Volume - dt * 3)
	rig.skid.PlaybackSpeed = 0.85 + 0.3 * math.clamp(math.abs(speed) / 140, 0, 1)
	rig.wind.Volume = if mine then SoundConfig.Wind.volume * math.clamp((math.abs(speed) - 35) / 130, 0, 1) else 0
	rig.wind.PlaybackSpeed = 0.8 + 0.5 * fraction
	rig.jet.Volume = if mine and DriveController.nitroActive then SoundConfig.Nitro.volume else math.max(0, rig.jet.Volume - dt * 2)

	local honks = rig.model:GetAttribute("Honk")
	if type(honks) == "number" and honks ~= rig.horn then
		rig.horn = honks
		local fitted = StyleConfig.ById[rig.model:GetAttribute("Horn") or ""]
		if fitted then
			Audio.playAt(fitted.sound :: string, chassis, 1, fitted.speed)
		else
			Audio.playAt(if stats.voice == "Big" then "HornBig" else "Horn", chassis, 1, 0.8 + 0.2 * tone)
		end
	end
end

function VehicleEffects.start()
	local folder = Workspace:WaitForChild("Vehicles")
	folder.ChildRemoved:Connect(function(model)
		rigs[model] = nil
	end)
	RunService.PreRender:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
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
