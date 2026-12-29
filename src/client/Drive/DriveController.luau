--!strict
--[[
	Runs the local player's car: reads input, casts the four suspension rays and feeds
	Shared.VehicleDynamics into the chassis' VectorForce and Torque every physics frame.

	The wheels also look a little way ahead. Kerbs are taller than the ground clearance of the low cars,
	so without that the bumper would hit them like a wall; instead the suspension starts to climb early.

	Walls are forgiving. A car about to brush one is eased off it, and one that does touch keeps its speed
	along the wall instead of stopping dead. Only a head-on hit is a real crash.

	A knock never spins the car round: for a moment afterwards its nose is led along the wall, or, after hitting
	another car, only allowed to swing a little. World/Impacts adds the noise and the sparks.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local Dynamics = require(Shared.VehicleDynamics)
local RoadNetwork = require(Shared.RoadNetwork)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleStats = require(Shared.VehicleStats)

local Input = require(script.Parent.Input)
local Store = require(script.Parent.Parent.Store)

local NITRO_SPEED, NITRO_ACCEL = 1.2, 1.7
local NITRO_DRAIN, NITRO_REGEN, NITRO_DRIFT = 0.34, 0.035, 0.22
-- letting go of a drift fires a short free boost; the longer the slide, the longer the boost
local MINI_SPEED, MINI_ACCEL = 1.1, 2
local MINI_MIN, MINI_FULL = 0.8, 2.5 -- seconds of drifting for the smallest and the biggest reward

local LOOKAHEAD = 0.085 -- seconds
local STEP_MIN, STEP_MAX = 0.08, 1.05 -- rises the wheels climb by themselves; anything taller is a wall
local GLANCE = 0.68 -- how square-on a wall may be (cosine) and still count as a brush, about 43 degrees
local GLANCE_LOOK, GLANCE_PUSH = 0.42, 150 -- seconds ahead that walls are looked for, strongest sideways help
local GLANCE_KEEP = 0.93 -- share of the speed along a wall that survives touching it
local KNOCK = 6 -- sudden change of speed, studs a second, that others are told about
local STEADY_TIME, STEADY_SPIN = 0.45, 0.7 -- seconds after a knock that the car is kept straight, and its fastest swing then
local HOLD_TIME = 4 -- longest wait for missing ground to stream in

local player = Players.LocalPlayer

export type Ride = {
	model: Model,
	chassis: BasePart,
	seat: Seat,
	id: string,
	stats: any,
	live: any, -- stats with the current boost applied
	wheelbase: number,
	mounts: { Vector3 }, -- chassis space
	rest: number,
	drive: VectorForce,
	turn: Torque,
	state: Dynamics.State,
	params: RaycastParams,
	height: number, -- of the chassis centre above the road at rest
	clearance: number,
	overhang: { number }, -- bumper beyond the front and rear axles
	ground: { number }, -- eased road height under each wheel, NaN when it is off the ground
	missing: { number }, -- seconds since each wheel's ray last hit
	safeY: number, -- road height when the car was last standing on it
	landed: boolean,
	held: number,
	rescue: boolean,
	expected: Vector3?, -- velocity the last step should have led to
	steady: number, -- seconds left of being kept straight after a knock
	along: Vector3?, -- the way the nose is led meanwhile: along the wall it touched
	boost: number, -- eased nitro, 0 to 1
	mini: number, -- eased drift boost
	miniTime: number,
	driftTime: number,
}

-- How a car comes down again when it was thrown instead of beamed up
export type Landing = {
	keep: number, -- share of its speed
	speed: number, -- the fastest it is taken along meanwhile, studs per second
	heading: () -> number, -- the way it should face
}

local DriveController = {}
DriveController.ride = nil :: Ride?
DriveController.telemetry = Dynamics.newTelemetry()
DriveController.drops = { 0, 0, 0, 0 } -- wheel travel below ride height, for the animator
DriveController.nitro = 1
DriveController.nitroActive = false
DriveController.throttle = 0
DriveController.steer = 0 -- eased, -1 to 1
DriveController.driftCharge = 0 -- 0 to 1 while a drift boost builds up
DriveController.miniBoost = false -- the drift boost is firing
DriveController.floating =
	nil :: { at: number, seconds: number, height: number, floor: number, travel: Vector3, yaw: number, over: () -> (number, number), landing: Landing? }?
DriveController.impact = 0 -- strength of the latest knock, 0 to 1; the camera uses it up
DriveController.pilot = nil :: (() -> Input.Reading)? -- drives instead of the player: on the grid and after a race (RaceRun)

DriveController.thudAt = 0 -- when a collision was last heard, so that one never thuds twice

local listeners: { (Ride?) -> () } = {}
function DriveController.onChanged(callback: (Ride?) -> ())
	table.insert(listeners, callback)
end

-- Called with every sudden change of the car's speed that it did not cause itself, flat along the ground
local knocked: { (Ride, Vector3) -> () } = {}
function DriveController.onKnock(callback: (Ride, Vector3) -> ())
	table.insert(knocked, callback)
end

local wet = 1 -- grip multiplier while it rains
local overdrive = false -- gamepass
local controls: any = nil
-- Nobody walks in this game. The default PlayerModule would jump out of the seat on Space and draw its own thumbstick.
local function dropCharacterControls()
	if not controls then
		local ok, result = pcall(function()
			local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
			return (require(module :: ModuleScript) :: any):GetControls()
		end)
		if not ok then
			return
		end
		controls = result
	end
	pcall(function()
		controls:Disable()
	end)
end

-- Anything else that asks the character to jump cannot throw it out of the seat either
local function stayPut(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
	dropCharacterControls()
end

-- Near misses top the nitro up
function DriveController.addNitro(amount: number)
	DriveController.nitro = math.clamp(DriveController.nitro + amount, 0, 1)
end

-- Takes speed off the car without anybody braking, for slow motion
function DriveController.ease(speed: number, dt: number)
	local ride = DriveController.ride
	local v = if ride then ride.chassis.AssemblyLinearVelocity else Vector3.zero
	if ride and v.Magnitude > speed then
		ride.chassis.AssemblyLinearVelocity = v * math.max(speed / v.Magnitude, math.exp(-8 * dt))
		ride.expected = nil -- this was not a knock
	end
end

-- Something lands on the car: it is pushed down at `speed` and the springs bring it back up
function DriveController.dip(speed: number)
	local ride = DriveController.ride
	if ride and not ride.chassis.Anchored and not DriveController.floating and DriveController.telemetry.grounded >= 3 then
		ride.chassis.AssemblyLinearVelocity -= ride.chassis.CFrame.UpVector * speed
		ride.expected = nil -- this was not a knock
	end
end

local function resolve(id: string): any
	local profile = Store.get("Profile")
	local stats = VehicleStats.effective(id, profile and profile.upgrades and profile.upgrades[id])
	stats.grip *= wet
	return stats
end

local NONE = 0 / 0 -- no road height known
local function settle(ride: Ride)
	ride.state = Dynamics.newState()
	ride.ground, ride.missing = { NONE, NONE, NONE, NONE }, { 1, 1, 1, 1 }
	ride.landed, ride.held, ride.rescue, ride.expected = false, 0, false, nil
	ride.boost, ride.mini, ride.miniTime, ride.driftTime = 0, 0, 0, 0
	ride.steady, ride.along = 0, nil
	DriveController.nitroActive, DriveController.miniBoost = false, false
	DriveController.driftCharge, DriveController.impact = 0, 0
	DriveController.throttle, DriveController.steer = 0, 0
	DriveController.telemetry = Dynamics.newTelemetry()
	for i = 1, 4 do
		DriveController.drops[i] = 0
	end
end

local function begin(model: Model, seat: Seat): Ride?
	local id = model:GetAttribute("VehicleId")
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	local drive = chassis and chassis:FindFirstChild("Drive")
	local turn = chassis and chassis:FindFirstChild("Turn")
	local city = Workspace:FindFirstChild("City")
	if type(id) ~= "string" or not chassis or not drive or not turn or not city then
		return nil -- still streaming in; try again next frame
	end
	local g = VehicleGeometry[id]
	local rest = g.wheel + 0.6
	local toChassis = chassis.CFrame:ToObjectSpace(model:GetPivot())
	local mounts = {}
	for _, z in g.axles do
		for _, side in { -1, 1 } do
			table.insert(mounts, toChassis * Vector3.new(side * g.track / 2, rest, z))
		end
	end
	local params = RaycastParams.new()
	-- only the town and the land hold a car up: not water, people, crates or effects
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { city, Workspace.Terrain }
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local stats = resolve(id)
	local ride: Ride = {
		model = model,
		chassis = chassis,
		seat = seat,
		id = id,
		stats = stats,
		live = table.clone(stats),
		wheelbase = g.axles[2] - g.axles[1],
		mounts = mounts,
		rest = rest,
		drive = drive :: VectorForce,
		turn = turn :: Torque,
		state = Dynamics.newState(),
		params = params,
		height = -toChassis.Y,
		clearance = g.clearance,
		overhang = { g.axles[1] - g.front, g.back - g.axles[2] },
		ground = {},
		missing = {},
		safeY = model:GetPivot().Y,
		landed = false,
		held = 0,
		rescue = false,
		expected = nil,
		steady = 0,
		along = nil,
		boost = 0,
		mini = 0,
		miniTime = 0,
		driftTime = 0,
	}
	settle(ride)
	return ride
end

local function currentSeat(): (Model?, Seat?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local model = seat and seat:FindFirstAncestorOfClass("Model")
	if model and model:GetAttribute("Owner") == player.UserId then
		return model, seat :: Seat
	end
	return nil, nil
end

local normals = { Vector3.yAxis, Vector3.yAxis, Vector3.yAxis, Vector3.yAxis }

-- Road height the suspension should follow at one wheel, or nil when there is nothing to stand on.
-- Steps are turned into short ramps, and a ray that slips through a seam is ignored.
local function follow(ride: Ride, i: number, origin: Vector3, up: Vector3, travel: Vector3, dt: number): number?
	local reach = ride.rest + Dynamics.RayTravel
	local hit = Workspace:Raycast(origin, -up * reach, ride.params)
	local last = ride.ground[i]
	local known = last == last
	ride.missing[i] = if hit then 0 else ride.missing[i] + dt
	DriveController.drops[i] = math.clamp((if hit then hit.Distance else reach) - ride.rest, -0.7, Dynamics.RayTravel * 0.6)
	local goal: number
	if hit then
		goal = hit.Position.Y
		normals[i] = hit.Normal
	elseif known and ride.missing[i] < 0.05 then
		goal = last
	else
		ride.ground[i] = NONE
		return nil
	end
	local speed = travel.Magnitude
	if speed > 3 then
		local way = travel / speed
		local overhang = ride.overhang[if i <= 2 then 1 else 2]
		if (way:Dot(ride.chassis.CFrame.LookVector) > 0) ~= (i <= 2) then
			overhang = 0
		end
		local ahead = Workspace:Raycast(origin + way * (overhang + 0.6 + speed * LOOKAHEAD), Vector3.new(0, -reach, 0), ride.params)
		local rise = if ahead then ahead.Position.Y - goal else 0
		if rise > STEP_MIN and rise < STEP_MAX then
			goal += rise + math.clamp(0.8 - ride.clearance, 0, 0.2)
		end
	end
	if known then
		local rate = (if goal > last then 11 else 9) + speed * 0.05
		goal = last + math.clamp(goal - last, -rate * dt, rate * dt)
	end
	ride.ground[i] = goal
	return goal
end

--[[
	Safety net for ground that is missing or already above us. Never acts in normal driving: either the
	centre of the car has to be inside the road, or there is no ground at all where there must be some.
	Returns true when it has taken over this step.
]]
local function rescue(ride: Ride, com: Vector3, velocity: Vector3, mass: number, grounded: number, dt: number): boolean
	local chassis = ride.chassis
	if grounded == 0 or com.Y < ride.safeY + 0.6 then
		-- start just above the last good road height, so bridges and canopies overhead are not mistaken for ground
		local from = Vector3.new(com.X, math.max(com.Y, ride.safeY + 1.2), com.Z)
		local below = Workspace:Raycast(from, Vector3.new(0, -60, 0), ride.params)
		if below then
			ride.held = 0
			local target = below.Position.Y + ride.height
			if com.Y < below.Position.Y + 0.15 then
				ride.rescue = true
			end
			if ride.rescue and com.Y < target - 0.1 then
				local lift = (target - com.Y) * (1 - math.exp(-9 * dt)) + 2 * dt
				chassis.CFrame += Vector3.new(0, math.min(lift, target - com.Y), 0)
				chassis.AssemblyLinearVelocity = Vector3.new(velocity.X, 0, velocity.Z)
				ride.drive.Force, ride.turn.Torque = Vector3.new(0, mass * Workspace.Gravity, 0), Vector3.zero
				ride.expected = nil
				return true
			end
		elseif ride.held < HOLD_TIME and (not ride.landed or RoadNetwork.snap(com.X, com.Z).off < 24) then
			-- the road has not streamed in yet: wait where we are instead of falling through the world
			ride.held += dt
			local pull = Vector3.new(0, (ride.safeY + ride.height - com.Y) * 30, 0) - velocity * 8
			ride.drive.Force = (pull + Vector3.new(0, Workspace.Gravity, 0)) * mass
			ride.turn.Torque = Vector3.zero
			ride.expected = nil
			return true
		end
	end
	ride.rescue = false
	return false
end

-- Nitro and drift boost, eased so neither starts nor stops with a jolt
local function boost(ride: Ride, input: Input.Reading, dt: number)
	local telemetry = DriveController.telemetry
	local moving = telemetry.forwardSpeed
	local size = ride.stats.nitroSize
	local nitro = input.nitro and input.throttle > 0 and DriveController.nitro > 0.01 and moving > 5
	local sliding = telemetry.slip > 0.35 and moving > 30
	DriveController.nitro = math.clamp(
		DriveController.nitro
			+ dt / size * (if nitro then -NITRO_DRAIN elseif sliding then NITRO_DRIFT else NITRO_REGEN) * (if overdrive and not nitro then 2 else 1),
		0,
		1
	)
	DriveController.nitroActive = nitro

	if telemetry.drifting then
		if moving > 25 and math.abs(telemetry.slideAngle) > 0.15 then
			ride.driftTime += dt
		end
	elseif ride.driftTime > 0 and telemetry.grounded > 0 then
		local reward = math.clamp((ride.driftTime - MINI_MIN) / (MINI_FULL - MINI_MIN), 0, 1)
		if ride.driftTime > MINI_MIN and input.throttle > 0 and moving > 25 then
			ride.miniTime = 0.45 + 0.85 * reward
			DriveController.addNitro(0.04 + 0.1 * reward)
		end
		ride.driftTime = 0
	end
	DriveController.driftCharge = math.clamp(ride.driftTime / MINI_FULL, 0, 1)
	ride.miniTime = if input.throttle > 0 then math.max(0, ride.miniTime - dt) else 0
	DriveController.miniBoost = ride.miniTime > 0

	ride.boost += ((if nitro then 1 else 0) - ride.boost) * (1 - math.exp(-(if nitro then 14 else 5) * dt))
	ride.mini += ((if ride.miniTime > 0 then 1 else 0) - ride.mini) * (1 - math.exp(-(if ride.miniTime > 0 then 14 else 5) * dt))
	local live, stats = ride.live, ride.stats
	live.steerTop = stats.topSpeed
	live.topSpeed = stats.topSpeed * math.max(1 + (NITRO_SPEED - 1) * ride.boost, 1 + (MINI_SPEED - 1) * ride.mini)
	live.accel = stats.accel * math.max(1 + (NITRO_ACCEL - 1) * ride.boost, 1 + (MINI_ACCEL - 1) * ride.mini)
end

-- How far the car's box reaches in a flat direction from its centre
local function reachOf(ride: Ride, cf: CFrame, way: Vector3): number
	local s = ride.chassis.Size
	return math.abs(cf.LookVector:Dot(way)) * s.Z / 2 + math.abs(cf.RightVector:Dot(way)) * s.X / 2
end

-- A push (acceleration) and a turn that steer clear of a wall the car would only brush. Zero for head-on hits,
-- at low speed, and whenever there is room.
local function avoid(ride: Ride, cf: CFrame, travel: Vector3): (Vector3, number)
	local speed = travel.Magnitude
	if speed < 26 then
		return Vector3.zero, 0
	end
	local way = travel / speed
	local from = cf.Position + Vector3.new(0, 0.6, 0)
	local side = Vector3.new(-way.Z, 0, way.X) * (ride.chassis.Size.X / 2 + 0.6)
	local length = ride.chassis.Size.Z / 2 + speed * GLANCE_LOOK
	local push, turning = Vector3.zero, 0
	for _, offset in { Vector3.zero, side, -side } do
		local hit = Workspace:Raycast(from + offset, way * length, ride.params)
		if hit and math.abs(hit.Normal.Y) < 0.4 then
			local normal = Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Unit
			local facing = -way:Dot(normal)
			if facing > 0.02 and facing < GLANCE then
				local closing = speed * facing
				local gap = math.max((from - hit.Position):Dot(normal) - reachOf(ride, cf, normal), 1.2)
				local need = math.min(closing * closing / (2 * gap), GLANCE_PUSH)
				if need > 18 and need > push.Magnitude then
					push = normal * need
					turning = math.sign(way:Cross(normal).Y) * need / GLANCE_PUSH
				end
			end
		end
	end
	return push, turning
end

-- After touching a wall at an angle: carry on along it, nose first, with most of the speed
local function deflect(ride: Ride, before: Vector3, after: Vector3): Vector3
	local jolt = Vector3.new(after.X - before.X, 0, after.Z - before.Z)
	local flat = Vector3.new(before.X, 0, before.Z)
	if jolt.Magnitude < 5 or flat.Magnitude < 20 then
		return after
	end
	local normal = jolt.Unit
	local along = flat - normal * flat:Dot(normal)
	if flat:Dot(normal) > 0 or along.Magnitude < flat.Magnitude * (1 - GLANCE ^ 2) ^ 0.5 then
		return after -- pushed from behind, or square into it
	end
	local chassis = ride.chassis
	if chassis.CFrame.LookVector:Dot(along.Unit) > 0.3 then -- not while reversing or sideways
		ride.along = along.Unit
	end
	local kept = along.Unit * math.max(along.Magnitude * GLANCE_KEEP, Vector3.new(after.X, 0, after.Z):Dot(along.Unit))
	local out = kept + normal * 4 + Vector3.new(0, math.min(after.Y, 6), 0)
	chassis.AssemblyLinearVelocity = out
	return out
end

-- After a knock: no spinning round. The nose is led along the wall, or just kept from swinging far.
local function steady(ride: Ride, dt: number)
	if ride.steady <= 0 then
		ride.along = nil
		return
	end
	ride.steady -= dt
	local chassis = ride.chassis
	local spin = chassis.AssemblyAngularVelocity
	local turn = math.clamp(spin.Y, -STEADY_SPIN, STEADY_SPIN)
	local along = ride.along
	if along then
		local nose = chassis.CFrame.LookVector
		local off = math.atan2(nose:Cross(along).Y, nose:Dot(along))
		if math.abs(off) < 0.04 then
			ride.along = nil
		end
		turn = math.clamp(off * 9, -4.5, 4.5)
	end
	chassis.AssemblyAngularVelocity = Vector3.new(spin.X, turn, spin.Z)
end

-- A saucer has hold of the car: up it goes, once round, and down again, facing the way it was going.
-- `over` says where the middle of the beam is. With a `landing` it was blown up instead: it rolls over once in the air and
-- lands on its wheels. False when there is no room for it, under a bridge.
function DriveController.lift(height: number, seconds: number, over: () -> (number, number), landing: Landing?): boolean
	local ride = DriveController.ride
	if not ride or ride.chassis.Anchored or DriveController.floating then
		return false
	end
	local chassis = ride.chassis
	if Workspace:Raycast(chassis.Position, Vector3.new(0, height + 6, 0), ride.params) then
		return false -- under a bridge
	end
	local look, travel = chassis.CFrame.LookVector, chassis.AssemblyLinearVelocity
	DriveController.floating = {
		at = os.clock(),
		seconds = seconds,
		height = height,
		floor = ride.safeY + ride.height,
		travel = Vector3.new(travel.X, 0, travel.Z),
		yaw = math.atan2(-look.X, -look.Z),
		over = over,
		landing = landing,
	}
	return true
end

-- Blown up by a nitro takedown: over it goes, carried on by `over`. Where it cannot be thrown it just loses its speed
function DriveController.toss(height: number, seconds: number, over: () -> (number, number), landing: Landing)
	DriveController.impact = 1
	DriveController.nitroActive = false
	local ride = DriveController.ride
	if not DriveController.lift(height, seconds, over, landing) and ride and not ride.chassis.Anchored then
		ride.chassis.AssemblyLinearVelocity *= landing.keep
		ride.expected = nil -- this was not a knock
	end
end

-- True while the car is being held
local function float(ride: Ride): boolean
	local f = DriveController.floating
	if not f then
		return false
	end
	local chassis = ride.chassis
	local t = (os.clock() - f.at) / f.seconds
	local landing = f.landing
	if t >= 1 then
		DriveController.floating = nil
		local away = f.travel * 0.75
		if landing then
			local heading = landing.heading()
			away = Vector3.new(-math.sin(heading), 0, -math.cos(heading)) * f.travel.Magnitude * landing.keep
			DriveController.impact = math.max(DriveController.impact, 0.5)
		end
		chassis.AssemblyLinearVelocity = away + Vector3.new(0, -4, 0)
		chassis.AssemblyAngularVelocity = Vector3.zero
		ride.expected = nil
		return false
	end
	-- up in the first quarter, down in the last third
	local share = if t < 0.25 then t / 0.25 elseif t > 0.68 then (1 - t) / 0.32 else 1
	share = if landing then 4 * t * (1 - t) else share * share * (3 - 2 * share)
	local bob = math.sin(os.clock() * 5) * 0.5 * share
	local mass, velocity, spin = chassis.AssemblyMass, chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity
	local rise = (f.floor + 0.3 + f.height * share + bob - chassis.Position.Y) * 9
	local x, z = f.over()
	local pull = Vector3.new(x - chassis.Position.X, 0, z - chassis.Position.Z) * 3 -- into the middle of the beam
	local most = if landing then landing.speed else 40
	if pull.Magnitude > most then
		pull = pull.Unit * most
	end
	local want = pull + Vector3.new(0, math.clamp(rise, -60, 60), 0)
	ride.drive.Force = ((want - velocity) * 14 + Vector3.new(0, Workspace.Gravity, 0)) * mass
	local around = t * t * (3 - 2 * t) * math.pi * 2
	local goal = CFrame.Angles(0, f.yaw + around, 0) * CFrame.Angles(0.12 * share * math.sin(os.clock() * 3), 0, 0.14 * share)
	if landing then
		local turn = (landing.heading() - f.yaw + math.pi) % (2 * math.pi) - math.pi
		goal = CFrame.Angles(0, f.yaw + turn * t, 0) * CFrame.Angles(0, 0, around)
	end
	local axis, angle = (goal * chassis.CFrame.Rotation:Inverse()):ToAxisAngle()
	local s = chassis.Size
	local inertia = (s.X ^ 2 + s.Z ^ 2) * mass / 12
	ride.turn.Torque = (axis * angle * 60 - spin * 13) * inertia
	ride.expected = nil
	DriveController.telemetry = Dynamics.newTelemetry()
	DriveController.telemetry.forwardSpeed = velocity:Dot(chassis.CFrame.LookVector)
	return true
end

-- With the garage open, or while helping somebody, nobody is at the wheel: roll to a stop and stay there
local function parked(speed: number): Input.Reading
	return { throttle = math.clamp(-speed / 6, -1, 1), steer = 0, handbrake = false, nitro = false, analog = false }
end

local mounts: { Vector3 } = {}
local function simulate(ride: Ride, dt: number)
	local chassis = ride.chassis
	if chassis.Anchored then
		-- the server is moving us
		ride.drive.Force, ride.turn.Torque = Vector3.zero, Vector3.zero
		settle(ride)
		ride.safeY = ride.model:GetPivot().Y
		DriveController.floating = nil
		return
	end
	dt = math.clamp(dt, 1 / 240, 1 / 20)
	if float(ride) then
		return
	end
	local pilot = DriveController.pilot
	local input = if pilot
		then pilot()
		elseif Store.get("GarageOpen") or Store.get("Repairing") then parked(DriveController.telemetry.forwardSpeed)
		else Input.read()
	local cf = chassis.CFrame
	local com = chassis.AssemblyCenterOfMass
	local velocity = chassis.AssemblyLinearVelocity
	local mass = chassis.AssemblyMass
	local s = chassis.Size
	local up = cf.UpVector

	-- anything the car's own forces did not cause is a knock: a wall, traffic, a heavy landing
	local expected = ride.expected
	if expected then
		local change = velocity - expected
		local jolt = change.Magnitude
		change = Vector3.new(change.X, 0, change.Z)
		if jolt > 9 then
			DriveController.impact = math.max(DriveController.impact, math.clamp((jolt - 5) / 60, 0, 1))
			velocity = deflect(ride, expected, velocity)
		end
		if change.Magnitude > KNOCK then
			ride.steady = STEADY_TIME
			for _, callback in knocked do
				callback(ride, change)
			end
		elseif ride.steady > 0 and change.Magnitude > 1.5 then
			ride.steady = math.max(ride.steady, 0.2) -- still leaning on it, which would slowly turn us sideways
		end
	end
	steady(ride, dt)

	local contacts, grounded, road = {}, 0, 0
	local reach = ride.rest + Dynamics.RayTravel
	local travel = Vector3.new(velocity.X, 0, velocity.Z)
	for i, mount in ride.mounts do
		local origin = cf * mount
		mounts[i] = cf:VectorToObjectSpace(origin - com)
		local y = if up.Y > 0.3 then follow(ride, i, origin, up, travel, dt) else nil
		if y then
			local distance = (origin.Y - y) / up.Y
			if distance < reach then
				contacts[i] = { distance = math.max(distance, 0), normal = normals[i] }
				grounded += 1
				road += y
			end
		end
	end
	if grounded >= 3 then
		ride.safeY, ride.landed = road / grounded, true
	end
	if rescue(ride, com, velocity, mass, grounded, dt) then
		DriveController.telemetry = Dynamics.newTelemetry()
		return
	end

	boost(ride, input, dt)
	DriveController.throttle = input.throttle
	local airTime = ride.state.airTime
	if grounded > 0 and airTime > 0.2 and velocity.Y < -18 then
		DriveController.impact = math.max(DriveController.impact, math.clamp(-velocity.Y / 110, 0, 0.6))
	end

	local force, torque, telemetry = Dynamics.step(ride.live, ride.wheelbase, mounts, ride.rest, {
		cframe = cf.Rotation + com,
		velocity = velocity,
		angularVelocity = chassis.AssemblyAngularVelocity,
		mass = mass,
		inertia = Vector3.new(s.Y ^ 2 + s.Z ^ 2, s.X ^ 2 + s.Z ^ 2, s.X ^ 2 + s.Y ^ 2) * (mass / 12),
	}, input, contacts, ride.state, dt)
	if telemetry.grounded >= 2 then
		local push, turning = avoid(ride, cf, travel)
		force += push * mass
		torque += Vector3.new(0, turning * 16 * (s.X ^ 2 + s.Z ^ 2) * (mass / 12), 0)
	end
	ride.drive.Force = force
	ride.turn.Torque = torque
	ride.expected = velocity + (force / mass - Vector3.new(0, Workspace.Gravity, 0)) * dt
	DriveController.steer = ride.state.steer
	DriveController.telemetry = telemetry
end

function DriveController.start()
	player.CharacterAdded:Connect(stayPut)
	if player.Character then
		task.spawn(stayPut, player.Character)
	end
	RunService.PreSimulation:Connect(function(dt)
		local model, seat = currentSeat()
		local ride = DriveController.ride
		if ride and ride.model ~= model then
			DriveController.ride, DriveController.floating = nil, nil
			settle(ride)
			ride = nil
			for _, listener in listeners do
				task.spawn(listener, nil)
			end
		end
		if model and seat and not ride then
			ride = begin(model, seat)
			if ride then
				DriveController.ride = ride
				task.spawn(dropCharacterControls)
				for _, listener in listeners do
					task.spawn(listener, ride)
				end
			end
		end
		if ride then
			simulate(ride, dt)
		end
	end)
	-- new upgrades apply without getting out of the car
	Store.on("Profile", function(profile)
		overdrive = profile.passes ~= nil and profile.passes.Overdrive == true
		local ride = DriveController.ride
		if ride then
			ride.stats = resolve(ride.id)
			ride.live = table.clone(ride.stats)
		end
	end)
	Store.on("TownEvent", function(event)
		wet = if event and event.kind == "Rain" then EventConfig.Town.Rain.grip else 1
		local ride = DriveController.ride
		if ride then
			ride.stats = resolve(ride.id)
			ride.live = table.clone(ride.stats)
		end
	end)
end

return DriveController
