--!strict
--[[
	Arcade vehicle model. Pure maths (no Instances), so it can be unit-tested outside Studio.

	Four raycast springs hold the body up; drive, brake and grip act on the centre of mass, and yaw is
	steered towards the rate a real car would have at that wheel angle. The caller applies the returned
	force and torque with a VectorForce and a Torque.
]]
local Dynamics = {}

export type Contact = { distance: number, normal: Vector3 }
export type Input = { throttle: number, steer: number, handbrake: boolean }
export type Body = {
	cframe: CFrame, -- centre of mass
	velocity: Vector3,
	angularVelocity: Vector3,
	mass: number,
	inertia: Vector3, -- principal moments in body axes
}
export type State = { steer: number, airTime: number }
export type Telemetry = {
	forwardSpeed: number,
	sideSpeed: number,
	grounded: number,
	steerAngle: number,
	slip: number,
}

local GRAVITY = 196.2
local SAG = 0.55 -- spring compression at rest, studs
local DAMPING_RATIO = 0.65
Dynamics.RayTravel = 1.1 -- how far a wheel can drop below its rest position

function Dynamics.newState(): State
	return { steer = 0, airTime = 0 }
end

local function forces(
	stats: any,
	wheelbase: number,
	mounts: { Vector3 },
	rest: number,
	body: Body,
	input: Input,
	contacts: { [number]: Contact },
	state: State,
	dt: number
): (Vector3, Vector3, Telemetry)
	local cf, vel, angVel, mass = body.cframe, body.velocity, body.angularVelocity, body.mass
	local up = cf.UpVector
	local force, torque = Vector3.zero, Vector3.zero

	-- suspension ---------------------------------------------------------------------------------
	local grounded, normal = 0, Vector3.zero
	local static = mass * GRAVITY / 4
	local k = static / SAG
	local c = 2 * DAMPING_RATIO * math.sqrt(k * mass / 4)
	for i, mount in mounts do
		local hit = contacts[i]
		if hit then
			grounded += 1
			normal += hit.normal
			local r = cf:VectorToWorldSpace(mount)
			local pointVel = vel + angVel:Cross(r)
			local f = k * (rest + SAG - hit.distance) - c * pointVel:Dot(up)
			-- the road pushes back along its own normal. Pushing along the car's axis would let a parked car
			-- creep, because the driver's weight always tilts it slightly.
			local along = if hit.normal:Dot(up) > 0.7 then hit.normal else up
			local push = along * math.clamp(f, 0, static * 4)
			force += push
			torque += r:Cross(push)
		end
	end

	-- steering -----------------------------------------------------------------------------------
	-- the wheel turns in more gently at speed, so a tapped key nudges the car instead of darting
	local pace = math.clamp(math.abs(vel:Dot(cf.LookVector)) / stats.topSpeed, 0, 1)
	local steerRate = (if math.abs(input.steer) > math.abs(state.steer) then 5.2 - 1.9 * pace else 7) * (stats.steerRate or 1)
	state.steer += math.clamp(input.steer - state.steer, -steerRate * dt, steerRate * dt)

	local contact = grounded / 4
	normal = if grounded > 0 then normal.Unit else Vector3.yAxis
	local forward = cf.LookVector - normal * cf.LookVector:Dot(normal)
	forward = if forward.Magnitude > 0.05 then forward.Unit else cf.LookVector
	local right = forward:Cross(normal)
	local vf, vr = vel:Dot(forward), vel:Dot(right)
	local speed = math.abs(vf)
	local top = stats.topSpeed
	local blend = math.clamp(speed / top, 0, 1) ^ 0.7
	local angle = math.rad(stats.steerLow + (stats.steerHigh - stats.steerLow) * blend) * state.steer

	local localAng = cf:VectorToObjectSpace(angVel)
	local inertia = body.inertia
	local slip = 0
	if contact > 0 then
		-- longitudinal ---------------------------------------------------------------------------
		local a = 0
		local throttle = math.clamp(input.throttle, -1, 1)
		if throttle > 0.02 then
			if vf < -1.5 then
				a = stats.brake * throttle
			else
				a = stats.accel * throttle * math.max(0, 1 - (math.max(vf, 0) / top) ^ 2.2)
			end
		elseif throttle < -0.02 then
			if vf > 1.5 then
				a = stats.brake * throttle
			else
				a = stats.accel * 0.8 * throttle * math.max(0, 1 - (math.max(-vf, 0) / stats.reverseSpeed) ^ 2)
			end
		else
			a = -math.sign(vf) * math.min(9 + speed * 0.12, speed / dt * 0.5)
		end
		if input.handbrake then
			a -= math.sign(vf) * math.min(stats.brake * 0.55, speed / dt * 0.5)
		end
		if speed > top then
			a -= math.sign(vf) * (speed - top) * 1.5
		end

		-- lateral grip ---------------------------------------------------------------------------
		local grip = stats.grip * (if input.handbrake then stats.drift or 0.42 else 1)
		local side = math.clamp(-vr * 11, -grip, grip)
		slip = math.clamp((math.abs(vr) - 4) / 14, 0, 1)
		force += (forward * a + right * side) * mass * contact

		-- yaw ------------------------------------------------------------------------------------
		local yaw = vf * math.tan(angle) / wheelbase
		local limit = grip * 0.92 / math.max(speed, 6)
		if input.handbrake then
			limit = stats.grip * 1.05 / math.max(speed, 6)
			yaw *= 1.35
		end
		yaw = math.clamp(yaw, -limit, limit)
		local yawTorque = (-yaw - localAng.Y) * 9 * inertia.Y * contact

		-- body language: squat under power, dive on the brakes, lean out of corners
		local lean = stats.lean or 1
		local pitch = math.clamp(a / 90, -1, 1) * 9 * lean * inertia.X
		local roll = math.clamp(-side / 150, -1, 1) * 11 * lean * inertia.Z
		torque += cf:VectorToWorldSpace(Vector3.new(pitch, yawTorque, -roll))
		state.airTime = 0
	else
		-- airborne: self-right gently and stop tumbling
		state.airTime += dt
		local level = up:Cross(Vector3.yAxis)
		local want = cf:VectorToObjectSpace(level) * 14 - localAng * 3
		torque += cf:VectorToWorldSpace(Vector3.new(want.X * inertia.X, want.Y * inertia.Y, want.Z * inertia.Z))
	end

	return force, torque, {
		forwardSpeed = vf,
		sideSpeed = vr,
		grounded = grounded,
		steerAngle = angle,
		slip = if contact > 0 then slip else 0,
	}
end

local STEP = 1 / 120

--[[
	`mounts` are suspension tops relative to the centre of mass, `rest` the ray length at ride height.

	Roblox holds our force for the whole frame. At 30 fps that is long enough to make a stiff spring
	overshoot, so the frame is predicted in short steps and the average force is returned. The car
	therefore handles the same on a slow phone as on a gaming PC.
]]
function Dynamics.step(
	stats: any,
	wheelbase: number,
	mounts: { Vector3 },
	rest: number,
	body: Body,
	input: Input,
	contacts: { [number]: Contact },
	state: State,
	dt: number
): (Vector3, Vector3, Telemetry)
	local count = math.max(1, math.ceil(dt / STEP - 0.01))
	local h = dt / count
	local cf, vel, ang = body.cframe, body.velocity, body.angularVelocity
	local inertia = body.inertia
	-- treat the ground under each wheel as a plane for the length of the frame
	local touch: { [number]: Vector3 } = {}
	for i, hit in contacts do
		touch[i] = cf * mounts[i] - cf.UpVector * hit.distance
	end
	local force, torque, telemetry = Vector3.zero, Vector3.zero, nil :: Telemetry?
	local current = contacts
	for n = 1, count do
		local f, t, info = forces(stats, wheelbase, mounts, rest, {
			cframe = cf,
			velocity = vel,
			angularVelocity = ang,
			mass = body.mass,
			inertia = inertia,
		}, input, current, state, h)
		telemetry = telemetry or info
		force += f / count
		torque += t / count
		if n == count then
			break
		end
		vel += (f / body.mass - Vector3.new(0, GRAVITY, 0)) * h
		local lt, la = cf:VectorToObjectSpace(t), cf:VectorToObjectSpace(ang)
		ang = cf:VectorToWorldSpace(la + Vector3.new(lt.X / inertia.X, lt.Y / inertia.Y, lt.Z / inertia.Z) * h)
		local turn = ang.Magnitude * h
		local rotation = if turn > 1e-6 then CFrame.fromAxisAngle(ang.Unit, turn) * cf.Rotation else cf.Rotation
		cf = rotation + (cf.Position + vel * h)
		current = {}
		local up = cf.UpVector
		for i, point in touch do
			local normal = contacts[i].normal
			local facing = up:Dot(normal)
			if facing > 0.05 then
				local distance = (cf * mounts[i] - point):Dot(normal) / facing
				if distance < rest + Dynamics.RayTravel then
					current[i] = { distance = math.max(distance, 0), normal = normal }
				end
			end
		end
	end
	return force, torque, telemetry :: Telemetry
end

return Dynamics
