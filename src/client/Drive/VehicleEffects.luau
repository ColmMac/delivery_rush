--!strict
--[[
	Cosmetics for every nearby car: spinning and steering wheels, brake lights, tyre smoke, skid marks,
	exhaust flames, drift sparks and audio, plus hiding drivers who sit behind opaque windows.

	All instances are made once per car and then only switched on and off. Parked and distant cars cost
	next to nothing.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared.SoundConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local KitFits = require(Shared.KitFits)
local VehicleGeometry = require(Shared.VehicleGeometry)

local Audio = require(script.Parent.Parent.Audio)
local Horn = require(script.Parent.Parent.Horn)
local Paintwork = require(script.Parent.Parent.World.Paintwork)
local CarEffects = require(script.Parent.CarEffects)
local Underglow = require(script.Parent.Underglow)
local DriveController = require(script.Parent.DriveController)

local VehicleEffects = {}
local WHEELS = { "FL", "FR", "RL", "RR" } -- same order as DriveController's mounts
local RANGE = 280
local DETAIL = 170 -- smoke, marks and flames stop here
local BRAKE_ON, BRAKE_OFF = Color3.fromRGB(255, 40, 30), Color3.fromRGB(150, 32, 30)
local SPARKS = { ColorSequence.new(Color3.fromRGB(110, 200, 255)), ColorSequence.new(Color3.fromRGB(255, 170, 60)) } -- small and full drift boost

type Switch = ParticleEmitter | Trail | Beam
type Rig = {
	model: Model,
	chassis: BasePart,
	seat: Seat?,
	hubs: { Weld },
	rest: { CFrame },
	drops: { number },
	brakes: { BasePart },
	braking: boolean,
	low: Sound,
	high: Sound,
	pitch: number,
	skid: Sound,
	spin: number,
	steer: number,
	id: string,
	contacts: { { Attachment } }, -- per rear tyre, the points that sit on the road
	cores: { { Attachment } }, -- and those of the bright line in the middle of its mark
	zigzag: boolean,
	contactY: number,
	smoke: { Switch },
	marks: { Switch },
	sparks: { Switch },
	flames: { Switch },
	sparkTier: number,
	smoking: boolean,
	marking: boolean,
	sparking: boolean,
	burning: boolean,
	glowing: number, -- seconds since the underglow last moved
	parked: boolean,
	made: { Instance }, -- what was put on the car, and what listens to it: taken off again when it streams out
	links: { RBXScriptConnection },
}
local rigs: { [Instance]: Rig } = {}
local pending: { [Instance]: boolean } = {} -- cars whose parts are still arriving

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local object = Instance.new(class)
	for name, value in props do
		(object :: any)[name] = value
	end
	object.Parent = parent
	return object
end

local function switch(list: { Switch }, on: boolean)
	CarEffects.switch(list, on)
end

-- Which recordings suit a car: electric cars hum, big engines growl, everything else buzzes along
local ELECTRIC = { VoltEV = true, Ion = true }
local function voiceOf(id: string): { string }
	if ELECTRIC[id] then
		return { "Electric", "Electric" }
	end
	return if VehicleConfig.ById[id].enginePitch[1] < 0.66 then { "BigLow", "BigHigh" } else { "SmallLow", "SmallHigh" }
end

local function build(model: Model): Rig?
	local id = model:GetAttribute("VehicleId")
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	local wheels = model:FindFirstChild("Wheels")
	local body = model:FindFirstChild("Body")
	if type(id) ~= "string" or not chassis or not wheels or not body then
		return nil
	end
	local g = VehicleGeometry[id]
	local hubs, rest = {}, {}
	for i, name in WHEELS do
		local wheel = wheels:FindFirstChild(name)
		local tyre = wheel and wheel:FindFirstChild("Tyre")
		local hub = tyre and tyre:FindFirstChild("Hub")
		if not hub or not hub:GetAttribute("Rest") then
			return nil
		end
		hubs[i], rest[i] = hub :: Weld, hub:GetAttribute("Rest") :: any
	end

	local came: { [Instance]: boolean } = {}
	for _, item in chassis:GetChildren() do
		came[item] = true
	end
	local contacts, cores, smoke, marks, sparks, flames = {}, {}, {}, {}, {}, {}
	for i = 3, 4 do
		local at = rest[i].Position - Vector3.new(0, g.wheel / 2, 0)
		local contact = make("Attachment", chassis, { Name = "TyreContact", Position = at })
		for _, made in CarEffects.smoke(contact, g.tyre) do
			table.insert(smoke, made)
		end
		table.insert(
			sparks,
			make("ParticleEmitter", contact, {
				Texture = "rbxasset://textures/particles/sparkles_main.dds",
				Enabled = false,
				Rate = 32,
				Lifetime = NumberRange.new(0.2, 0.4),
				Speed = NumberRange.new(9, 17),
				SpreadAngle = Vector2.new(50, 50),
				Color = SPARKS[1],
				Transparency = NumberSequence.new(0, 1),
				LightEmission = 1,
				Acceleration = Vector3.new(0, -40, 0),
				Size = NumberSequence.new(0.7, 0.1),
			})
		)
		-- a trail stretched across the tyre lies flat on the road; the engine recycles its segments
		local half = Vector3.new(g.tyre * 0.52, 0, 0)
		local inner = make("Attachment", chassis, { Name = "MarkInner", Position = at - half })
		local outer = make("Attachment", chassis, { Name = "MarkOuter", Position = at + half })
		table.insert(contacts, { contact, inner, outer })
		local left, middle = CarEffects.marks(chassis, contact, inner, outer)
		table.move(left, 1, #left, #marks + 1, marks)
		cores[i - 2] = middle
	end
	local pivot = chassis.CFrame:ToObjectSpace(model:GetPivot())
	for _, side in { -1, 1 } do
		local pipe = make("Attachment", chassis, { Name = "Exhaust", CFrame = pivot * CFrame.new(side * g.width * 0.25, g.clearance + 0.35, g.back + 0.1) })
		local fire = CarEffects.flame(pipe)
		table.move(fire, 1, #fire, #flames + 1, flames)
	end

	local brakes = {}
	for _, part in body:GetChildren() do
		if part.Name == "BrakeLight" then
			table.insert(brakes, part :: BasePart)
		end
	end
	local voice = voiceOf(id)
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
	local low, high, skid = loop(voice[1]), loop(voice[2]), loop("Skid")
	local made = {}
	for _, item in chassis:GetChildren() do
		if not came[item] then
			table.insert(made, item)
		end
	end
	return {
		model = model,
		chassis = chassis,
		seat = model:FindFirstChild("Seat") :: Seat?,
		hubs = hubs,
		rest = rest,
		drops = { 0, 0, 0, 0 },
		brakes = brakes,
		braking = false,
		id = id,
		spin = 0,
		steer = 0,
		low = low,
		high = high,
		pitch = 1,
		skid = skid,
		contacts = contacts,
		cores = cores,
		zigzag = false,
		contactY = rest[3].Position.Y - g.wheel / 2 + 0.1,
		smoke = smoke,
		marks = marks,
		sparks = sparks,
		flames = flames,
		sparkTier = 1,
		smoking = false,
		marking = false,
		sparking = false,
		burning = false,
		glowing = 0,
		parked = false,
		made = made,
		links = {},
	}
end

-- A car that streams out comes back as the same object with everything still on it, so it must leave as it came
local function strip(rig: Rig)
	for _, link in rig.links do
		link:Disconnect()
	end
	for _, item in rig.made do
		item:Destroy()
	end
	for _, light in rig.brakes do
		light.Color = BRAKE_OFF
	end
end

local function quiet(rig: Rig)
	if rig.smoking or rig.marking or rig.sparking or rig.burning then
		rig.smoking, rig.marking, rig.sparking, rig.burning = false, false, false, false
		switch(rig.smoke, false)
		switch(rig.marks, false)
		switch(rig.sparks, false)
		switch(rig.flames, false)
	end
end

local function effects(rig: Rig, mine: boolean, speed: number, sideways: number, grounded: boolean)
	local telemetry = DriveController.telemetry
	local drifting = mine and telemetry.drifting
	local fast = math.abs(speed)
	local skidding = grounded and (drifting or (sideways > 9 and fast > 10))
	local hard, launching = skidding and (drifting or sideways > 13), false
	if mine and grounded and not skidding then
		-- strong cars light up their tyres off the line, and anything locks up under the handbrake
		launching = DriveController.throttle > 0.9
			and speed > 0.5
			and speed < 24
			and DriveController.ride ~= nil
			and (DriveController.ride :: any).stats.accel > 58
		hard = launching or (DriveController.ride ~= nil and (DriveController.ride :: any).state.loose > 0.6 and speed > 25)
	end
	local smoking = skidding or launching
	if smoking ~= rig.smoking then
		rig.smoking = smoking
		if smoking then
			CarEffects.paintSmoke(rig.smoke, CarEffects.of(rig.model, "smoke"))
		end
		switch(rig.smoke, smoking)
	end
	if hard ~= rig.marking then
		rig.marking = hard
		if hard then
			local option = CarEffects.of(rig.model, "marks")
			CarEffects.paintMarks(rig.marks, option)
			rig.zigzag = option ~= nil and option.zigzag == true
		end
		switch(rig.marks, hard)
	end
	if smoking or hard then
		for i, points in rig.contacts do -- keep them on the road as the body leans
			for _, point in points do
				local at = point.Position
				point.Position = Vector3.new(at.X, rig.contactY - rig.drops[i + 2], at.Z)
			end
			local side = if rig.zigzag then CarEffects.zigzag(os.clock(), i) * VehicleGeometry[rig.id].tyre * 0.62 else 0
			for _, point in rig.cores[i] do
				point.Position = Vector3.new(point:GetAttribute("Rest") + side, rig.contactY - rig.drops[i + 2] + 0.07, point.Position.Z)
			end
		end
	end
	local charge = if mine then DriveController.driftCharge else 0
	local sparking = charge > 0.2
	if sparking ~= rig.sparking then
		rig.sparking = sparking
		switch(rig.sparks, sparking)
	end
	local tier = if charge >= 1 then 2 else 1
	if sparking and tier ~= rig.sparkTier then
		rig.sparkTier = tier
		for _, spark in rig.sparks do
			(spark :: any).Color = SPARKS[tier]
		end
	end
	local burning = mine and (DriveController.nitroActive or DriveController.miniBoost)
	if burning ~= rig.burning then
		rig.burning = burning
		if burning then
			CarEffects.paintFlame(rig.flames, CarEffects.of(rig.model, "flame"))
		end
		switch(rig.flames, burning)
	end
	if burning then
		CarEffects.writhe(rig.flames, os.clock())
	end
	rig.skid.Volume = if skidding then math.clamp(math.max(sideways, if drifting then 18 else 0) / 60, 0.1, 0.4) else 0
end

-- Returns false when the car is too far away to bother with
local function animate(rig: Rig, dt: number, cameraPosition: Vector3): boolean
	local chassis = rig.chassis
	local cf = chassis.CFrame
	local away = (cf.Position - cameraPosition).Magnitude
	if away > RANGE then
		quiet(rig)
		return false
	end
	local anchored = chassis.Anchored
	rig.glowing += dt
	if away < DETAIL then
		local fresh, burning = rig.glowing > 0.05, rig.burning and 1 or 0
		rig.glowing = if fresh then 0 else rig.glowing
		local push = math.max(burning, chassis.AssemblyLinearVelocity.Magnitude / VehicleConfig.ById[rig.id].topSpeed)
		Underglow.step(rig.model, rig.id, os.clock(), push, fresh)
	end
	if anchored and rig.parked then
		return true -- nothing on a parked car moves
	end
	rig.parked = anchored
	local g = VehicleGeometry[rig.id]
	local stats = VehicleConfig.ById[rig.id]
	local ride = DriveController.ride
	local mine = ride ~= nil and ride.model == rig.model
	local velocity = if anchored then Vector3.zero else chassis.AssemblyLinearVelocity
	local speed = velocity:Dot(cf.LookVector)
	local sideways = math.abs(velocity:Dot(cf.RightVector))

	local steer = 0
	if mine then
		steer = DriveController.telemetry.steerAngle
		if DriveController.telemetry.drift > 0 then -- front wheels point down the road in a slide
			steer = math.clamp(steer - DriveController.telemetry.slideAngle * DriveController.telemetry.drift, -0.7, 0.7)
		end
	elseif math.abs(speed) > 4 then
		steer = math.clamp(math.atan(-chassis.AssemblyAngularVelocity.Y * (g.axles[2] - g.axles[1]) / speed), -0.6, 0.6)
	end
	rig.steer = if anchored then 0 else rig.steer + (steer - rig.steer) * (1 - math.exp(-16 * dt))
	rig.spin = (rig.spin + speed / (g.wheel / 2) * dt) % (2 * math.pi)
	local follow = 1 - math.exp(-30 * dt) -- a wheel rolls over a kerb, it does not teleport onto it
	for i, hub in rig.hubs do
		local rest = rig.rest[i]
		local drop = if mine and not anchored then DriveController.drops[i] else 0
		drop = if anchored then 0 else rig.drops[i] + (drop - rig.drops[i]) * follow
		rig.drops[i] = drop
		hub.C0 = CFrame.new(rest.Position - Vector3.new(0, drop, 0))
			* CFrame.Angles(0, if i <= 2 then -rig.steer else 0, 0)
			* CFrame.Angles(-rig.spin, 0, 0)
			* rest.Rotation
	end

	local throttle = if mine then DriveController.throttle else 0.5
	local braking = mine and throttle < 0 and speed > 2
	if braking ~= rig.braking then
		rig.braking = braking
		for _, light in rig.brakes do
			light.Color = if braking then BRAKE_ON else BRAKE_OFF
		end
	end
	if away < DETAIL and not anchored then
		effects(rig, mine, speed, sideways, not mine or DriveController.telemetry.grounded >= 2)
	else
		quiet(rig)
		rig.skid.Volume = 0
	end

	-- engine note climbs through fake gears
	local fraction = math.clamp(math.abs(speed) / stats.topSpeed, 0, 1)
	local gear = fraction * stats.gears
	local revs = if gear >= stats.gears - 0.01 then 1 else 0.35 + 0.65 * (gear % 1)
	revs = math.max(revs * math.min(1, 0.3 + gear), 0.12)
	local pitch = stats.enginePitch
	local goal = pitch[1] + (pitch[2] - pitch[1]) * revs
	rig.pitch += (goal - rig.pitch) * (1 - math.exp(-9 * dt))
	rig.low.PlaybackSpeed, rig.high.PlaybackSpeed = rig.pitch, rig.pitch * 0.62
	local loud = if anchored then 0 else 0.5 + 0.5 * math.abs(throttle)
	rig.low.Volume = SoundConfig[rig.low.Name].volume * loud * (1 - 0.6 * revs)
	rig.high.Volume = SoundConfig[rig.high.Name].volume * loud * math.clamp(revs * 1.3 - 0.3, 0, 1)
	return true
end

-- drivers seen through the windows -----------------------------------------------------------------
-- Avatars come in every size. Whatever would stick out through the roof or a side window is hidden: a hat, a wide sleeve, or
-- the whole driver if even the head does not fit.
type Hidden = { character: Instance, parts: { any }, at: number }
local hidden: { [Instance]: Hidden } = {} -- by car

local function reveal(model: Instance)
	local entry = hidden[model]
	if entry then
		hidden[model] = nil
		for _, part in entry.parts do
			part.LocalTransparencyModifier = 0
		end
	end
end

local function hideDriver(rig: Rig, near: boolean)
	local seat = rig.seat
	local occupant = seat and seat.Occupant
	local character = occupant and occupant.Parent
	local entry = hidden[rig.model]
	if entry and entry.character ~= character then
		reveal(rig.model)
		entry = nil
	end
	if not near or not character or VehicleGeometry[rig.id].open == true then
		return
	end
	local now = os.clock()
	if not entry or now - entry.at > 1 then
		-- hats and clothes can load in later, so look again every second
		local g = VehicleGeometry[rig.id]
		local pivot, roof, side = rig.model:GetPivot(), KitFits[rig.id].roof.Y, g.cabin
		local function sticksOut(part: Instance?): boolean
			if not part or not part:IsA("BasePart") then
				return false
			end
			local cf, half = pivot:ToObjectSpace(part.CFrame), part.Size / 2
			local right, up, look = cf.RightVector:Abs() * half.X, cf.UpVector:Abs() * half.Y, cf.LookVector:Abs() * half.Z
			local reach = right + up + look
			return cf.Y + reach.Y > roof - 0.05 or (cf.Y + reach.Y > g.bodyTop and math.abs(cf.X) + reach.X > side + 0.05)
		end
		local head = character:FindFirstChild("Head") -- round, so only its height counts, not its corners
		local everyone = head ~= nil and head:IsA("BasePart") and pivot:PointToObjectSpace(head.Position).Y + head.Size.Y / 2 > roof
		local parts = {}
		for _, object in character:GetDescendants() do
			if object:IsA("BasePart") or object:IsA("Decal") then
				local accessory = object:FindFirstAncestorOfClass("Accessory")
				if everyone or (object ~= head and object.Parent ~= head and sticksOut(if accessory then accessory:FindFirstChild("Handle") else object)) then
					table.insert(parts, object)
				end
			end
		end
		if entry then
			reveal(rig.model) -- something hidden a second ago may fit now
		end
		entry = { character = character, parts = parts, at = now }
		hidden[rig.model] = entry
	end
	-- every frame, because Roblox's own camera script resets it for the local player
	for _, part in (entry :: Hidden).parts do
		part.LocalTransparencyModifier = 1
	end
end

function VehicleEffects.start()
	local folder = Workspace:WaitForChild("Vehicles")
	folder.ChildAdded:Connect(function(model)
		pending[model] = true
	end)
	folder.ChildRemoved:Connect(function(model)
		pending[model] = nil
		reveal(model)
		if rigs[model] then
			strip(rigs[model])
			rigs[model] = nil
		end
	end)
	for _, model in folder:GetChildren() do
		pending[model] = true
	end
	-- after Roblox's camera (which resets the driver's transparency) and ours
	RunService:BindToRenderStep("DeliveryRushVehicles", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		for model in pending do
			local rig = build(model :: Model)
			if rig then
				rigs[model] = rig
				rig.links = { Paintwork.follow(model :: Model), Horn.follow(model :: Model) }
				pending[model] = nil
			end
		end
		local eye = camera.CFrame.Position
		for _, rig in rigs do
			hideDriver(rig, animate(rig, dt, eye))
		end
	end)
end

return VehicleEffects
