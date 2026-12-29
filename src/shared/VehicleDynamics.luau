--!strict
--[[
	Arcade vehicle model. Pure maths (no Instances), so it can be unit-tested outside Studio.

	Four raycast springs hold the body up; drive, brake and grip act on the centre of mass, and yaw is
	steered towards the rate a real car would have at that wheel angle. The caller applies the returned
	force and torque with a VectorForce and a Torque.

	Drifting is its own mode rather than a loss of grip. Turning in and keeping the wheel over swings the tail out
	within a quarter of a second. A tap, a stick held part of the way, and weaving from side to side only turn: a turn
	that follows one the other way is a correction, so it has to be held much longer to count as asking for a slide.
	The handbrake swings the tail at once, and further. A controller holds the angle, so a slide never turns into a
	spin. Letting go of the wheel, steering the other way or braking straightens the car in about half a second.

	On a touch screen there is no handbrake: the wheel does both (UI/Controls). `swing` says how far past full lock the
	thumb is, 0 to 1. There the car answers at once, only a swing starts a slide, and the further it goes the wider the tail
	hangs out.
]]
local Dynamics = {}

export type Contact = { distance: number, normal: Vector3 }
export type Input = { throttle: number, steer: number, handbrake: boolean, analog: boolean?, swing: number? }
export type Body = {
	cframe: CFrame, -- centre of mass
	velocity: Vector3,
	angularVelocity: Vector3,
	mass: number,
	inertia: Vector3, -- principal moments in body axes
}
export type State = {
	steer: number, -- eased wheel position, -1 to 1
	throttle: number, -- eased pedal
	loose: number, -- how much grip the handbrake has taken away, 0 to 1
	side: number, -- drift direction: 1 right, -1 left, 0 not drifting
	drift: number, -- blend between gripping and drifting
	angle: number, -- slide angle being held, radians
	idle: number, -- seconds without steering into the drift
	counter: number, -- seconds of full opposite lock while drifting
	held: number, -- seconds the wheel has been held hard over
	last: number, -- side last steered to
	since: number, -- seconds since the wheel was over to that side
	weaving: boolean, -- this turn came straight after one the other way
	age: number, -- seconds this slide has been asked for; a young one is called off by letting go
	wide: number, -- 0 for a slide started by steering, 1 for one opened up with the handbrake
	airTime: number,
	heave: number, -- eased acceleration, for squat and dive
	lean: number, -- eased cornering force, for body roll
}
export type Telemetry = {
	forwardSpeed: number,
	sideSpeed: number,
	grounded: number,
	steerAngle: number,
	slip: number,
	drift: number,
	drifting: boolean,
	slideAngle: number, -- how far the nose points away from the direction of travel, radians
}

local GRAVITY = 196.2
Dynamics.RayTravel = 1.1 -- how far a wheel can drop below its rest position

local DRIFT_MIN_SPEED, DRIFT_END_SPEED = 22, 15
local SWING_SPEED, SWING_TIME = 34, 0.2 -- steering alone starts a slide above this speed, after this long
local WEAVE_GAP, WEAVE_TIME = 0.8, 0.6 -- a turn this soon after one the other way has to be held this long instead
local DRIFT_ANGLE, WIDE_ANGLE = math.rad(24), math.rad(41) -- by steering alone, and with the handbrake
local SWAP_TIME = 0.08 -- seconds of opposite lock that swing a slide over to the other side, with the handbrake on
local THUMB_TIME = 0.1 -- the same for a thumb past full lock on a touch screen
local THUMB_WIDE = 0.55 -- how wide a thumb can open a slide: 0 is as by steering alone, 1 as with the handbrake
local THUMB_RATE, THUMB_TURN = 26, 1.3 -- how quickly the wheel follows a thumb, and how much quicker the car then turns in
local SWING_RATE = 16 -- how quickly the tail swings out to its angle
local COMMIT_TIME = 0.45 -- seconds until a slide carries on for a moment after the wheel is let go
local DRIFT_TURN = 2.1 -- fastest a drift can bend the car's path, radians per second
local DRIFT_BITE = 1.06 -- a slide turns a little tighter than the same car would with grip

function Dynamics.newState(): State
	return {
		steer = 0,
		throttle = 0,
		loose = 0,
		side = 0,
		drift = 0,
		angle = 0,
		idle = 0,
		counter = 0,
		held = 0,
		last = 0,
		since = math.huge,
		weaving = false,
		age = 0,
		wide = 0,
		airTime = 0,
		heave = 0,
		lean = 0,
	}
end

function Dynamics.newTelemetry(): Telemetry
	return { forwardSpeed = 0, sideSpeed = 0, grounded = 0, steerAngle = 0, slip = 0, drift = 0, drifting = false, slideAngle = 0 }
end

-- How sharp a car feels, from a loaded van (0) to a hypercar (1)
function Dynamics.agility(stats: any): number
	return math.clamp((stats.grip - 110) / 115, 0, 1)
end

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function approach(from: number, to: number, step: number): number
	return from + math.clamp(to - from, -step, step)
end

-- Decides whether the car is drifting, and eases it in and out. Returns true while the slide is held.
local function updateDrift(state: State, input: Input, vf: number, planar: number, dt: number): boolean
	local power = input.throttle > -0.1
	local way = if math.abs(input.steer) > 0.3 then math.sign(input.steer) else 0
	if way == 0 then
		state.since += dt
	else
		if way ~= state.last then
			state.weaving = state.last ~= 0 and state.since < WEAVE_GAP
		elseif state.since > WEAVE_GAP then
			state.weaving = false
		end
		state.last, state.since = way, 0
	end
	local swing = input.swing
	local over = math.abs(input.steer) > 0.8 and input.steer * state.steer > 0 and (not swing or swing > 0)
	state.held = if over and vf > SWING_SPEED and input.throttle > 0.3 then state.held + dt else 0
	local yanked = input.handbrake and vf > DRIFT_MIN_SPEED and math.abs(input.steer) > 0.2 and power
	if state.side == 0 or (state.idle >= 1 and (yanked or state.held > 0)) then
		if yanked or state.held > (if state.weaving then WEAVE_TIME elseif swing then THUMB_TIME else SWING_TIME) then
			local side = math.sign(input.steer)
			if state.side ~= side then
				state.wide = 0
			end
			state.age = 0
			state.side, state.idle, state.counter = side, 0, 0
		end
	end
	if state.side == 0 then
		return false
	end
	local lean = state.steer * state.side
	local commit = math.min(1, state.age / COMMIT_TIME) ^ 2
	local on = planar > DRIFT_END_SPEED and vf > 0 and power and state.idle < 1
	if on then
		-- with the handbrake on, opposite lock swings the car straight into a slide on that side; without, it catches it
		-- (on a touch screen: the thumb thrown right across to the other end)
		local grab = input.handbrake or (swing ~= nil and swing > 0.3)
		state.counter = if grab and lean < -0.6 and input.throttle > 0.1 then state.counter + dt else 0
		if state.counter > SWAP_TIME then
			state.side, state.counter, state.idle = -state.side, 0, 0
			lean = -lean
		end
		state.idle = if grab or (input.steer * state.side > 0.1 and input.throttle > 0.1) then 0 else state.idle + dt
		on = state.idle < 0.01 + 0.2 * commit
	end
	if on then
		state.age += dt
		local open = if input.handbrake then 1 elseif swing then swing * THUMB_WIDE else 0
		state.wide += (open - state.wide) * (1 - math.exp(-(if input.handbrake then 9 elseif swing then 4 else 0.9) * dt))
		state.drift = math.min(1, state.drift + 12 * dt)
		local lock = math.clamp((lean + 1) / 2, 0, 1)
		local goal = mix(DRIFT_ANGLE, WIDE_ANGLE, state.wide) * mix(0.35, 1, lock) * state.side
		state.angle += (goal - state.angle) * (1 - math.exp(-SWING_RATE * dt))
	else
		state.idle = 1 -- let go: only a fresh swing of the wheel or the handbrake catches it again
		state.angle *= math.exp(-mix(26, 7, commit) * dt)
		state.drift = math.max(0, state.drift - mix(4, 2.8, commit) * dt)
		if state.drift == 0 then
			state.side, state.angle, state.wide = 0, 0, 0
		end
	end
	return on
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
	local agility = Dynamics.agility(stats)

	-- suspension: vans wallow on long soft springs, supercars sit on short stiff ones ---------------
	local grounded, normal = 0, Vector3.zero
	local sag = mix(0.62, 0.45, agility) -- spring compression at rest, studs
	local static = mass * GRAVITY / 4
	local k = static / sag
	local critical = 2 * math.sqrt(k * mass / 4)
	for i, mount in mounts do
		local hit = contacts[i]
		if hit then
			grounded += 1
			normal += hit.normal
			local r = cf:VectorToWorldSpace(mount)
			local rise = (vel + angVel:Cross(r)):Dot(up)
			-- soft on the way in, firm on the way out: bumps are swallowed and landings do not bounce
			local f = k * (rest + sag - hit.distance) - critical * (if rise < 0 then 0.6 else 0.85) * rise
			-- straight up from the road: along the leaning body it would push the car sideways out of corners
			local push = (if up:Dot(hit.normal) > 0.7 then hit.normal else up) * math.clamp(f, 0, static * 4)
			force += push
			torque += r:Cross(push)
		end
	end

	local contact = math.min(1, grounded / 3) -- one wheel in the air costs nothing
	normal = if grounded > 0 then normal.Unit else Vector3.yAxis
	local forward = cf.LookVector - normal * cf.LookVector:Dot(normal)
	forward = if forward.Magnitude > 0.05 then forward.Unit else cf.LookVector
	local right = forward:Cross(normal)
	local vf, vr = vel:Dot(forward), vel:Dot(right)
	local speed = math.abs(vf)
	local top = stats.topSpeed

	-- steering: keys are eased, more gently at speed; a stick already is what the player wants --------
	local blend = math.clamp(speed / (stats.steerTop or top), 0, 1) ^ 0.7
	local steerRate = mix(7.5, 4.6, blend) * mix(0.88, 1.2, agility)
	if input.swing then
		steerRate = THUMB_RATE -- full lock within two or three frames
	elseif input.analog then
		steerRate = 12
	elseif math.abs(input.steer) < math.abs(state.steer) or input.steer * state.steer < 0 then
		steerRate = 10
	end
	state.steer = approach(state.steer, input.steer, steerRate * dt)
	local angle = math.rad(mix(stats.steerLow, stats.steerHigh, blend)) * state.steer
	local throttle = math.clamp(input.throttle, -1, 1)
	state.throttle = approach(state.throttle, throttle, (if throttle > state.throttle and throttle > 0 then 9 else 40) * dt)
	throttle = state.throttle

	local localAng = cf:VectorToObjectSpace(angVel)
	local inertia = body.inertia
	local slip, slide, drifting = 0, 0, false
	if contact > 0 then
		local planar = math.sqrt(vf * vf + vr * vr)
		drifting = updateDrift(state, input, vf, planar, dt)
		local w = state.drift
		state.loose += ((if input.handbrake then 1 else 0) - state.loose) * (1 - math.exp(-(if input.handbrake then 14 else 5) * dt))

		-- longitudinal ---------------------------------------------------------------------------
		local a = 0
		if throttle > 0.02 then
			if vf < -1.5 then
				a = stats.brake * throttle
			else
				-- an extra shove off the line that has gone by town speed
				local launch = 1 + 0.35 * math.exp(-(vf / 24) ^ 2)
				a = stats.accel * launch * throttle * math.max(0, 1 - (math.max(vf, 0) / top) ^ 2.2)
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
		if input.handbrake and throttle > -0.5 then
			local bite = stats.brake * 0.55 * (1 - w * (if throttle > 0.1 then 1 else 0.6))
			a -= math.sign(vf) * math.min(bite, speed / dt * 0.5)
		end
		if speed > top then
			a -= math.sign(vf) * (speed - top) * 0.8 -- ease back down after nitro
		end

		-- lateral grip ---------------------------------------------------------------------------
		local grip = stats.grip * (1 - 0.58 * state.loose)
		-- leaning on the wheel at speed lets the tail move a degree or two even without a real drift
		local side = math.clamp(-vr * mix(17, 15, math.abs(state.steer) * math.clamp(speed / 60, 0, 1)), -grip, grip)
		slip = math.clamp((math.abs(vr) - 4) / 14, 0, 1)
		local push = forward * a + right * side

		-- yaw ------------------------------------------------------------------------------------
		local yaw = vf * math.tan(angle) / wheelbase * (1 + 0.35 * state.loose)
		local limit = stats.grip * mix(0.96, 1.05, state.loose) / math.max(speed, 6)
		yaw = math.clamp(yaw, -limit, limit)

		if planar > 1 then
			slide = math.atan2(-vr, math.max(vf, 0.01))
		end
		if w > 0 and planar > 1 then
			-- the path bends with the angle being held, and the nose is steered to that angle
			local travel = (forward * vf + right * vr) / planar
			local lean = math.clamp(state.angle / DRIFT_ANGLE, -1.15, 1.15)
			local bend = math.clamp(stats.grip * DRIFT_BITE * lean, -DRIFT_TURN * planar, DRIFT_TURN * planar)
			-- sliding costs a little speed, so a long drift settles at about nine tenths of top speed
			local scrub = stats.accel * 0.2 * math.min(1.3, math.abs(state.angle) / DRIFT_ANGLE) * math.min(1, planar / 40)
			local along = (travel + forward).Unit
			push = push:Lerp(along * (a * 0.9 - scrub) + travel:Cross(normal) * bend, w)
			yaw = mix(yaw, bend / planar + (state.angle - slide) * 9, w)
			side = mix(side, bend, w)
		end
		force += push * mass * contact
		local yawTorque = (-yaw - localAng.Y) * mix(9, 13, agility) * (if input.swing then THUMB_TURN else 1) * inertia.Y * contact

		-- body language: squat under power, dive on the brakes, lean out of corners
		local ease = 1 - math.exp(-9 * dt)
		state.heave += (math.clamp(a / 90, -1, 1) - state.heave) * ease
		state.lean += (math.clamp(side / 150, -1.2, 1.2) - state.lean) * ease
		local pitch = state.heave * mix(25, 13, agility) * inertia.X
		local roll = -state.lean * mix(72, 32, agility) * inertia.Z
		torque += cf:VectorToWorldSpace(Vector3.new(pitch, yawTorque, -roll))
		state.airTime = 0
	else
		-- airborne: self-right gently, stop tumbling and allow a little steering
		state.airTime += dt
		local level = up:Cross(Vector3.yAxis)
		if up.Y < -0.2 and level.Magnitude < 0.4 then
			level = cf.LookVector * 0.6 -- flat on the roof there is no shortest way back, so roll
		end
		local strength = 14
		if state.airTime > 0.8 and up.Y < 0.75 and vel.Magnitude < 18 then
			-- lying on its side or roof: pick the car up and turn it over
			strength = 40
			force += Vector3.new(0, mass * (GRAVITY + (7 - vel.Y) * 8), 0)
		end
		local want = cf:VectorToObjectSpace(level) * strength - localAng * (if strength > 14 then 7 else 3)
		local spin = want.Y - state.steer * 2.5
		torque += cf:VectorToWorldSpace(Vector3.new(want.X * inertia.X, spin * inertia.Y, want.Z * inertia.Z))
	end

	return force,
		torque,
		{
			forwardSpeed = vf,
			sideSpeed = vr,
			grounded = grounded,
			steerAngle = angle,
			slip = slip,
			drift = state.drift,
			drifting = drifting,
			slideAngle = slide,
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
