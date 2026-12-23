--!strict
--[[
	Runs the local player's car: reads input, casts the four suspension rays and feeds
	Shared.VehicleDynamics into the chassis' VectorForce and Torque every physics frame.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local EventConfig = require(Shared.EventConfig)
local Dynamics = require(Shared.VehicleDynamics)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleStats = require(Shared.VehicleStats)

local Input = require(script.Parent.Input)
local Store = require(script.Parent.Parent.Store)

local NITRO_SPEED, NITRO_ACCEL = 1.2, 1.7
local NITRO_DRAIN, NITRO_REGEN, NITRO_DRIFT = 0.34, 0.035, 0.22

local player = Players.LocalPlayer

export type Ride = {
	model: Model,
	chassis: BasePart,
	seat: Seat,
	id: string,
	stats: any,
	nitroStats: any,
	wheelbase: number,
	mounts: { Vector3 }, -- chassis space
	rest: number,
	drive: VectorForce,
	turn: Torque,
	state: Dynamics.State,
	params: RaycastParams,
}

local DriveController = {}
DriveController.ride = nil :: Ride?
DriveController.telemetry = { forwardSpeed = 0, sideSpeed = 0, grounded = 0, steerAngle = 0, slip = 0 } :: Dynamics.Telemetry
DriveController.drops = { 0, 0, 0, 0 } -- wheel travel below ride height, for the animator
DriveController.nitro = 1
DriveController.nitroActive = false
DriveController.throttle = 0

local listeners: { (Ride?) -> () } = {}
function DriveController.onChanged(callback: (Ride?) -> ())
	table.insert(listeners, callback)
end

-- Called with the speed lost (studs/s) whenever the car hits something hard
local impactListeners: { (number) -> () } = {}
function DriveController.onImpact(callback: (number) -> ())
	table.insert(impactListeners, callback)
end

local wet = 1 -- grip multiplier while it rains
local overdrive = false -- gamepass
local controls: any = nil
local lastVelocity: Vector3? = nil
local lastImpact = 0
DriveController.stuckFor = 0 -- seconds of throttle without moving
DriveController.upendedFor = 0 -- seconds spent lying on the roof or a side
local function setCharacterControls(enabled: boolean)
	-- the default PlayerModule would jump out of the seat on Space and draw its own thumbstick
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
		if enabled then
			controls:Enable()
		else
			controls:Disable()
		end
	end)
end

-- Near misses top the nitro up
function DriveController.addNitro(amount: number)
	DriveController.nitro = math.clamp(DriveController.nitro + amount, 0, 1)
end

local function resolve(id: string): (any, any)
	local profile = Store.get("Profile")
	local stats = VehicleStats.effective(id, profile and profile.upgrades and profile.upgrades[id])
	stats.grip *= wet
	-- a heavy parcel weighs the car down until it is delivered
	local delivery = Store.get("Delivery")
	local twist = delivery and delivery.stage == "ToDropoff" and delivery.job.modifier and DeliveryConfig.Modifiers[delivery.job.modifier]
	if twist then
		stats.accel *= twist.accel or 1
		stats.grip *= twist.grip or 1
	end
	local nitroStats = table.clone(stats)
	nitroStats.topSpeed *= NITRO_SPEED
	nitroStats.accel *= NITRO_ACCEL
	return stats, nitroStats
end

local function begin(model: Model, seat: Seat): Ride?
	local id = model:GetAttribute("VehicleId")
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	local drive = chassis and chassis:FindFirstChild("Drive")
	local turn = chassis and chassis:FindFirstChild("Turn")
	if type(id) ~= "string" or not chassis or not drive or not turn then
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
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { Workspace:FindFirstChild("Vehicles") :: Instance, player.Character :: Instance }
	local stats, nitroStats = resolve(id)
	return {
		model = model,
		chassis = chassis,
		seat = seat,
		id = id,
		stats = stats,
		nitroStats = nitroStats,
		wheelbase = g.axles[2] - g.axles[1],
		mounts = mounts,
		rest = rest,
		drive = drive :: VectorForce,
		turn = turn :: Torque,
		state = Dynamics.newState(),
		params = params,
	}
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

local function simulate(ride: Ride, dt: number)
	local chassis = ride.chassis
	if chassis.Anchored then
		ride.drive.Force, ride.turn.Torque = Vector3.zero, Vector3.zero
		lastVelocity = nil
		return -- the server is moving us
	end
	local input = Input.read()
	local velocity = chassis.AssemblyLinearVelocity
	if lastVelocity and os.clock() - lastImpact > 0.35 then
		-- more speed gone in one frame than the brakes and tyres could take
		local lost = (Vector3.new(lastVelocity.X, 0, lastVelocity.Z) - Vector3.new(velocity.X, 0, velocity.Z)).Magnitude - ride.stats.brake * 2 * dt
		if lost > 9 and velocity.Magnitude < lastVelocity.Magnitude - 4 then
			lastImpact = os.clock()
			for _, listener in impactListeners do
				task.spawn(listener, lost)
			end
		end
	end
	lastVelocity = velocity
	DriveController.stuckFor = if math.abs(input.throttle) > 0.5 and velocity.Magnitude < 3 then DriveController.stuckFor + dt else 0
	local cf = chassis.CFrame
	DriveController.upendedFor = if cf.UpVector.Y < 0.35 and velocity.Magnitude < 8 then DriveController.upendedFor + dt else 0
	local com = chassis.AssemblyCenterOfMass
	local mass = chassis.AssemblyMass
	local s = chassis.Size
	local up = cf.UpVector

	local mounts, contacts = {}, {}
	local reach = ride.rest + Dynamics.RayTravel
	for i, mount in ride.mounts do
		local origin = cf * mount
		mounts[i] = cf:VectorToObjectSpace(origin - com)
		local hit = Workspace:Raycast(origin, -up * reach, ride.params)
		if hit then
			contacts[i] = { distance = hit.Distance, normal = hit.Normal }
		end
		DriveController.drops[i] = math.clamp((if hit then hit.Distance else reach) - ride.rest, -0.7, Dynamics.RayTravel * 0.6)
	end

	local moving = DriveController.telemetry.forwardSpeed
	local boosting = input.nitro and input.throttle > 0 and DriveController.nitro > 0.01 and moving > 5
	local size = ride.stats.nitroSize
	local drifting = DriveController.telemetry.slip > 0.35 and moving > 30
	DriveController.nitro = math.clamp(
		DriveController.nitro
			+ dt / size * (if boosting then -NITRO_DRAIN elseif drifting then NITRO_DRIFT else NITRO_REGEN) * (if overdrive and not boosting then 2 else 1),
		0,
		1
	)
	DriveController.nitroActive = boosting
	DriveController.throttle = input.throttle

	local force, torque, telemetry = Dynamics.step(if boosting then ride.nitroStats else ride.stats, ride.wheelbase, mounts, ride.rest, {
		cframe = cf.Rotation + com,
		velocity = chassis.AssemblyLinearVelocity,
		angularVelocity = chassis.AssemblyAngularVelocity,
		mass = mass,
		inertia = Vector3.new(s.Y ^ 2 + s.Z ^ 2, s.X ^ 2 + s.Z ^ 2, s.X ^ 2 + s.Y ^ 2) * (mass / 12),
	}, input, contacts, ride.state, math.clamp(dt, 1 / 240, 1 / 20))
	ride.drive.Force = force
	ride.turn.Torque = torque
	DriveController.telemetry = telemetry
end

function DriveController.start()
	RunService.PreSimulation:Connect(function(dt)
		local model, seat = currentSeat()
		local ride = DriveController.ride
		if ride and ride.model ~= model then
			DriveController.ride = nil
			DriveController.nitroActive = false
			DriveController.telemetry = { forwardSpeed = 0, sideSpeed = 0, grounded = 0, steerAngle = 0, slip = 0 }
			ride, lastVelocity = nil, nil
			DriveController.stuckFor, DriveController.upendedFor = 0, 0
			task.spawn(setCharacterControls, true)
			for _, listener in listeners do
				task.spawn(listener, nil)
			end
		end
		if model and seat and not ride then
			ride = begin(model, seat)
			if ride then
				DriveController.ride = ride
				task.spawn(setCharacterControls, false)
				for _, listener in listeners do
					task.spawn(listener, ride)
				end
			end
		end
		if ride then
			simulate(ride, dt)
		end
	end)
	local function refresh()
		local ride = DriveController.ride
		if ride then
			ride.stats, ride.nitroStats = resolve(ride.id)
		end
	end
	Store.on("Delivery", refresh)
	-- new upgrades apply without getting out of the car
	Store.on("Profile", function(profile)
		overdrive = profile.passes ~= nil and profile.passes.Overdrive == true
		refresh()
	end)
	Store.on("TownEvent", function(event)
		wet = if event and event.kind == "Rain" then EventConfig.Town.Rain.grip else 1
		refresh()
	end)
end

return DriveController
