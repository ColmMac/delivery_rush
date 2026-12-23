--!strict
-- Pure pursuit logic for one raider car: follows roads towards the target, lunges when close.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RoadNetwork = require(Shared.RoadNetwork)

export type Raider = { x: number, z: number, heading: number, speed: number, side: number, contact: number, stalled: number }

local RaiderBrain = {}
local TURN_RATE = 2.9
local LUNGE = 75
local CONTACT, CONTACT_TIME, STALL_TIME = 13, 1.8, 3
local MOVING = 12
local ROAD_LIMIT = 21 -- never strays further than this from a road centreline

function RaiderBrain.new(x: number, z: number, heading: number, side: number): Raider
	return { x = x, z = z, heading = heading, speed = 0, side = side, contact = 0, stalled = 0 }
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- `tx, tz` target position, `vx, vz` its velocity, `top` the target car's top speed
function RaiderBrain.step(r: Raider, tx: number, tz: number, vx: number, vz: number, top: number, dt: number)
	local dx, dz = tx - r.x, tz - r.z
	local gap = math.sqrt(dx * dx + dz * dz)
	local ax, az
	if gap < LUNGE then
		-- aim beside the target, on this raider's side, with a little lead
		local v = math.sqrt(vx * vx + vz * vz)
		local px, pz = 0, 0
		if v > 5 then
			px, pz = -vz / v * 7 * r.side, vx / v * 7 * r.side
		end
		ax, az = tx + vx * 0.25 + px, tz + vz * 0.25 + pz
	else
		local points = RoadNetwork.route(r.x, r.z, tx, tz)
		ax, az = tx, tz
		for _, p in points do
			if (p.x - r.x) ^ 2 + (p.z - r.z) ^ 2 > 26 ^ 2 then
				ax, az = p.x, p.z
				break
			end
		end
	end
	-- heading 0 faces -Z, like a Roblox CFrame yaw
	local want = math.atan2(-(ax - r.x), -(az - r.z))
	local turn = wrap(want - r.heading)
	r.heading = wrap(r.heading + math.clamp(turn, -TURN_RATE * dt, TURN_RATE * dt))

	-- quick when far behind, a touch slower than the player's car up close: outrunnable, never free
	local cruise = if gap > 220 then top * 1.05 elseif gap > LUNGE then top * 0.94 else math.max(24, top * 0.84)
	cruise *= 1 - 0.7 * math.clamp(math.abs(turn) / 1.4, 0, 1)
	if gap < 10 then
		cruise = math.min(cruise, math.sqrt(vx * vx + vz * vz) + 6)
	end
	-- a couple of seconds alongside and it bounces off, leaving a window to boost away; nobody gets that sitting still
	if r.stalled > 0 then
		r.stalled -= dt
		cruise *= 0.3
	elseif gap < CONTACT and vx * vx + vz * vz > MOVING ^ 2 then
		r.contact += dt
		if r.contact > CONTACT_TIME then
			r.contact, r.stalled = 0, STALL_TIME
		end
	else
		r.contact = math.max(0, r.contact - dt * 0.5)
	end
	r.speed += math.clamp(cruise - r.speed, -90 * dt, 55 * dt)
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
