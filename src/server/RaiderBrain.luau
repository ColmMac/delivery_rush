--!strict
--[[
	Pure pursuit logic for one raider car: follows roads towards the target, then works to a plan once it is close.

	chase  sits on the back bumper
	side   draws level and leans on the door
	block  gets in front and brakes

	Up close they match the player's speed, so simply holding the throttle does not lose them. Nitro is faster than
	they are, corners cost them more than a good driver, and after a while alongside they bounce off and drop back.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.EventConfig).Raid
local RoadNetwork = require(Shared.RoadNetwork)

export type Role = "chase" | "side" | "block"
export type Raider = {
	id: number, -- which of the player's raiders this is
	x: number,
	z: number,
	heading: number,
	speed: number,
	side: number,
	role: Role,
	contact: number,
	stalled: number,
	wait: number, -- seconds to its next shot
	clip: number, -- shots left
	shots: number, -- fired so far
	hit: boolean, -- whether the last one did
}

local RaiderBrain = {}
local TURN_RATE = 3
local LUNGE = 85
local CONTACT, CONTACT_TIME, STALL_TIME = 14, 2.6, 3.5
local STALL_PACE = 0.5 -- share of its speed while it recovers
local MOVING = 12
local ROAD_LIMIT = 21 -- never strays further than this from a road centreline
local SLOWEST, GAIN = 45, 1.35 -- the least they close in at, and that against the player's speed
local FAR, FAR_PACE, NEAR_PACE, CLOSE_PACE = 220, 1.25, 1.1, 1.02 -- top speeds as a share of the player's

function RaiderBrain.new(x: number, z: number, heading: number, side: number, role: Role?, id: number?): Raider
	return {
		id = id or 1,
		x = x,
		z = z,
		heading = heading,
		speed = 0,
		side = side,
		role = role or "chase",
		contact = 0,
		stalled = 0,
		wait = 1.5,
		clip = Config.Clip,
		shots = 0,
		hit = false,
	}
end

-- Knocks it out of the chase for a moment
function RaiderBrain.stall(r: Raider, seconds: number)
	r.contact, r.stalled = 0, math.max(r.stalled, seconds)
end

-- Its gun, for one step at `gap` studs from the target. True if it has just fired; `hit` then says whether it hit,
-- which it never does while the target is `safe`.
-- After a clip it reloads, and drops back while it does unless the target is `still`.
function RaiderBrain.shoot(r: Raider, tx: number, tz: number, gap: number, still: boolean, safe: boolean, dt: number, rng: Random): boolean
	r.wait -= dt
	if r.wait > 0 or gap > Config.Range then
		return false
	end
	-- he cannot turn round to fire at somebody behind
	local ahead = (-math.sin(r.heading) * (tx - r.x) - math.cos(r.heading) * (tz - r.z)) / math.max(gap, 1)
	if gap > 8 and ahead < -0.3 then
		return false
	end
	local near = 1 - math.clamp((gap - 12) / (Config.Range - 12), 0, 1)
	r.hit = not safe and rng:NextNumber() < (if still then Config.HitStill else Config.HitFar + (Config.HitNear - Config.HitFar) * near)
	r.shots += 1
	r.clip -= 1
	r.wait = rng:NextNumber(Config.ShotEvery[1], Config.ShotEvery[2])
	if r.clip <= 0 then
		r.clip, r.wait = Config.Clip, if still then Config.Reload / 2 else Config.Reload
		if not still then
			RaiderBrain.stall(r, Config.Reload)
		end
	end
	return true
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- `tx, tz` target position, `vx, vz` its velocity, `top` the target car's top speed
function RaiderBrain.step(r: Raider, tx: number, tz: number, vx: number, vz: number, top: number, dt: number)
	local dx, dz = tx - r.x, tz - r.z
	local gap = math.sqrt(dx * dx + dz * dz)
	local v = math.sqrt(vx * vx + vz * vz)
	local wx, wz -- where it wants to go, and how fast
	local cruise
	if gap < LUNGE and v > 5 then
		-- its place in the formation, and the speed that closes on it
		local fx, fz = vx / v, vz / v
		local ahead, beside = 0, 7 * r.side
		if r.role == "chase" then
			ahead, beside = -9, 3 * r.side
		elseif r.role == "block" then
			ahead, beside = 14, 1.5 * r.side
		end
		local gx, gz = tx + fx * ahead - fz * beside - r.x, tz + fz * ahead + fx * beside - r.z
		-- in front already: stand on the brakes
		local in_front = -(dx * fx + dz * fz)
		local brake = if r.role == "block" and in_front > 4 and gap < 40 then 0.6 else 1
		wx, wz = vx * brake + gx * 1.7, vz * brake + gz * 1.7
		cruise = math.min(math.sqrt(wx * wx + wz * wz), math.max(26, top * CLOSE_PACE))
	elseif gap < LUNGE then
		wx, wz = dx, dz
		cruise = if gap < 9 then 0 else math.min(gap * 1.6, math.max(26, top * CLOSE_PACE))
	else
		wx, wz = dx, dz
		for _, p in RoadNetwork.route(r.x, r.z, tx, tz) do
			if (p.x - r.x) ^ 2 + (p.z - r.z) ^ 2 > 26 ^ 2 then
				wx, wz = p.x - r.x, p.z - r.z
				break
			end
		end
		-- once in sight they close in at a pace that depends on yours, so a slower driver is not caught again at once
		cruise = if gap > FAR then top * FAR_PACE else math.min(top * NEAR_PACE, math.max(SLOWEST, v * GAIN + 10))
	end
	-- heading 0 faces -Z, like a Roblox CFrame yaw
	local turn = if cruise > 1 then wrap(math.atan2(-wx, -wz) - r.heading) else 0
	r.heading = wrap(r.heading + math.clamp(turn, -TURN_RATE * dt, TURN_RATE * dt))
	cruise *= 1 - 0.75 * math.clamp(math.abs(turn) / 1.4, 0, 1)

	-- some seconds alongside and it bounces off, leaving a window to boost away; nobody gets that sitting still
	if r.stalled > 0 then
		r.stalled -= dt
		cruise *= STALL_PACE
	elseif gap < CONTACT and v > MOVING then
		r.contact += dt
		if r.contact > CONTACT_TIME then
			RaiderBrain.stall(r, STALL_TIME)
		end
	else
		r.contact = math.max(0, r.contact - dt * 0.5)
	end
	r.speed += math.clamp(cruise - r.speed, -110 * dt, 65 * dt)
	r.x -= math.sin(r.heading) * r.speed * dt
	r.z -= math.cos(r.heading) * r.speed * dt

	local s = RoadNetwork.snap(r.x, r.z)
	if s.off > ROAD_LIMIT then
		local k = ROAD_LIMIT / s.off
		r.x, r.z = s.x + (r.x - s.x) * k, s.z + (r.z - s.z) * k
	end
	return gap
end

return RaiderBrain
