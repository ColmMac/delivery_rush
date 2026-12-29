--!strict
--[[
	Pure pursuit logic for one raider car: follows roads towards the target, then works to a plan once it is close.

	chase  sits on the back bumper
	side   draws level and leans on the door
	block  goes round to the front and brakes

	Around a car that has stopped they take the same places, which boxes it in. They never drive into the car: on the
	player's own computer they are solid (World/Raiders), and here they are kept outside it.

	Up close they are only just slower than the player's car at its best, so holding the throttle loses them slowly.
	Nitro is a lot faster than they are, corners cost them more than a good driver, and after a while alongside they all
	drop back.

	They keep to the roads until the player leaves them. Then they come along: from close by they cut straight across
	country, round whatever `open` says is in the way, and never stray much further from a road than the player has.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.EventConfig).Raid
local RoadNetwork = require(Shared.RoadNetwork)
local VehicleGeometry = require(Shared.VehicleGeometry)

export type Role = "chase" | "side" | "block"
export type Raider = {
	id: number, -- which of the player's raiders this is
	x: number,
	z: number,
	heading: number,
	speed: number,
	side: number,
	role: Role,
	contact: number, -- seconds it has been right beside the car
	hold: number, -- how long it holds on, against the usual; different every time
	tired: boolean, -- has just held on for as long as it can
	stalled: number,
	wait: number, -- seconds to its next shot
	clip: number, -- shots left
	shots: number, -- fired so far
	hit: boolean, -- whether the last one did
	shy: number, -- studs it keeps further off than it could
	back: number, -- and how far behind that place it hangs
	dodge: number, -- off the road: how far round something in the way it is steering, radians
}

-- The car they are after. `wide` and `long` are how close a raider's middle can come to its middle, beside and in line.
export type Body = { heading: number, wide: number, long: number }

-- Whether a car can drive from (x, z) to (x + dx, z + dz): no wall and no water in between
export type Open = (x: number, z: number, dx: number, dz: number) -> boolean

local RaiderBrain = {}
local HALF_WIDE, HALF_LONG = VehicleGeometry.SportsSedan.width / 2, VehicleGeometry.SportsSedan.length / 2
local TURN_RATE = 3
local LUNGE = 85
local STALL_PACE = 0.5 -- share of its speed while it recovers
local MOVING = 12
local ROAD_LIMIT = 21 -- never strays further than this from a road centreline while the player is on one
local FAR = 220 -- studs from which it hurries
local COME_BACK = 45 -- studs a second at which one that is too far off the road is brought back to it
local FEEL = 34 -- studs ahead that it looks for something in the way, off the road
local WAYS = { 0, 0.5, -0.5, 1.1, -1.1, 1.8, -1.8 } -- radians either side it tries, the straightest first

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
		hold = 1,
		tired = false,
		stalled = 0,
		wait = 1.5,
		clip = Config.Clip,
		shots = 0,
		hit = false,
		shy = 0,
		back = 0,
		dodge = 0,
	}
end

function RaiderBrain.body(size: { X: number, Z: number }, heading: number): Body
	return { heading = heading, wide = size.X / 2 + HALF_WIDE, long = size.Z / 2 + HALF_LONG }
end

-- Where a raider is as seen by the driver: studs ahead and to the right
local function seen(r: Raider, tx: number, tz: number, body: Body): (number, number)
	local dx, dz = r.x - tx, r.z - tz
	local fx, fz = -math.sin(body.heading), -math.cos(body.heading)
	return dx * fx + dz * fz, dz * fx - dx * fz
end

-- Is it within `reach` studs of the bodywork, and not on its way out?
function RaiderBrain.beside(r: Raider, tx: number, tz: number, body: Body, reach: number): boolean
	local ahead, right = seen(r, tx, tz, body)
	return r.stalled <= 0 and math.abs(ahead) < body.long + reach and math.abs(right) < body.wide + reach
end

-- The grab, from 0 to 1, after another `dt` seconds
function RaiderBrain.grab(meter: number, beside: boolean, gentle: boolean, dt: number, armoured: boolean?): number
	local rate = if beside
		then 1 / ((if gentle then Config.FirstGrabTime else Config.GrabTime) * (if armoured then Config.ArmouredGrab else 1))
		else -1 / Config.LetGo
	return math.clamp(meter + rate * dt, 0, 1)
end

-- Keeps two raiders out of each other
function RaiderBrain.spread(raiders: { Raider })
	for i, a in raiders do
		for k = i + 1, #raiders do
			local b = raiders[k]
			local dx, dz = b.x - a.x, b.z - a.z
			local gap = math.sqrt(dx * dx + dz * dz)
			local room = HALF_WIDE * 2 + 1
			if gap < room and (a.x ~= 0 or a.z ~= 0) and (b.x ~= 0 or b.z ~= 0) then
				local ux, uz = if gap > 0.1 then dx / gap else 1, if gap > 0.1 then dz / gap else 0
				local push = (room - gap) / 2
				a.x, a.z, b.x, b.z = a.x - ux * push, a.z - uz * push, b.x + ux * push, b.z + uz * push
			end
		end
	end
end

-- When one of them cannot hold on any longer they all drop back for a while: the moment to get away
function RaiderBrain.regroup(raiders: { Raider }, rng: Random)
	local tired, longest = false, 0
	for _, r in raiders do
		tired = tired or r.tired
		longest = math.max(longest, r.contact)
	end
	for _, r in raiders do
		r.contact = longest -- taking turns does not make it last longer
	end
	if tired then
		for _, r in raiders do
			r.tired, r.hold = false, rng:NextNumber(0.75, 1.3)
			RaiderBrain.stall(r, Config.Regroup)
		end
	end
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

-- `tx, tz` target position, `vx, vz` its velocity, `top` the target car's top speed. Without `open` nothing is in the way.
function RaiderBrain.step(r: Raider, tx: number, tz: number, vx: number, vz: number, top: number, body: Body, dt: number, open: Open?): number
	local dx, dz = tx - r.x, tz - r.z
	local gap = math.sqrt(dx * dx + dz * dz)
	local v = math.sqrt(vx * vx + vz * vz)
	local under, theirs = RoadNetwork.snap(r.x, r.z), RoadNetwork.snap(tx, tz)
	local astray = math.max(0, theirs.off - theirs.half) -- how far off the road the player is
	local rough = under.off > ROAD_LIMIT + 2 or (astray > 4 and gap < Config.Cut)
	local wx, wz -- where it wants to go, and how fast
	local cruise
	if gap < LUNGE then
		-- its place in the formation, and the speed that closes on it
		local fx, fz = -math.sin(body.heading), -math.cos(body.heading)
		if v > 5 then
			fx, fz = vx / v, vz / v
		end
		local along = -(dx * fx + dz * fz) -- how far in front it is already
		local ahead, beside = 0, (body.wide + 0.4 + r.shy) * r.side
		if v <= 5 then
			r.stalled = 0 -- nobody backs off from a car that has stopped
		end
		if r.stalled > 0 then
			-- out of the way, by the side, and back
			ahead, beside = -45, (if along > -body.long - 2 then body.wide + 3 else 2) * r.side
		elseif r.role == "chase" then
			ahead, beside = -body.long - 0.6 - r.shy, 1.5 * r.side
			if along > -body.long + 1 then
				beside = (body.wide + 2.5) * r.side -- in front or level: let the car by first
			end
		elseif r.role == "block" then
			ahead, beside = body.long + 0.6, 1.5 * r.side
			if along < body.long - 1 then
				beside = (body.wide + 2.5) * r.side -- round the side first
			end
		end
		ahead -= r.back
		local gx, gz = tx + fx * ahead - fz * beside - r.x, tz + fz * ahead + fx * beside - r.z
		if v > 5 then
			-- in front already: stand on the brakes
			local brake = if r.stalled > 0 then 0.75 elseif r.role == "block" and along > body.long - 1 and gap < 40 then 0.6 else 1
			wx, wz = vx * brake + gx * 1.7, vz * brake + gz * 1.7
			cruise = math.min(math.sqrt(wx * wx + wz * wz), math.max(26, top * Config.ClosePace))
		else
			local off = math.sqrt(gx * gx + gz * gz)
			wx, wz = gx, gz
			cruise = if off < 2 then 0 else math.min(off * 1.8, 40)
		end
	else
		wx, wz = dx, dz
		if not (astray > 4 and gap < Config.Cut) then -- by road, unless the player is out in the fields close by
			for _, p in RoadNetwork.route(r.x, r.z, tx, tz) do
				if (p.x - r.x) ^ 2 + (p.z - r.z) ^ 2 > 26 ^ 2 then
					wx, wz = p.x - r.x, p.z - r.z
					break
				end
			end
		end
		-- once in sight they close in at a pace that depends on yours, so a slower driver is not caught again at once
		cruise = if gap > FAR then top * Config.FarPace else math.min(top * Config.NearPace, math.max(Config.Slowest, v * Config.Gain + 10))
	end
	-- off the road there are trees, houses and ponds: the straightest way that is open
	if rough and open and cruise > 1 then
		local far = math.sqrt(wx * wx + wz * wz)
		local ux, uz = wx / math.max(far, 0.1), wz / math.max(far, 0.1)
		local look = math.min(FEEL, math.max(far, 8))
		local want = r.dodge * 0.6 -- nothing is open: carry on the way it was going
		for _, way in WAYS do
			local c, s = math.cos(way), math.sin(way)
			if open(r.x, r.z, (ux * c - uz * s) * look, (ux * s + uz * c) * look) then
				want = way
				break
			end
		end
		r.dodge += math.clamp(want - r.dodge, -5 * dt, 5 * dt)
		local c, s = math.cos(r.dodge), math.sin(r.dodge)
		wx, wz = (ux * c - uz * s) * far, (ux * s + uz * c) * far
	else
		r.dodge = 0
	end
	if rough then
		cruise *= Config.RoughPace
	end
	-- heading 0 faces -Z, like a Roblox CFrame yaw
	local turn = if cruise > 1 then wrap(math.atan2(-wx, -wz) - r.heading) else 0
	r.heading = wrap(r.heading + math.clamp(turn, -TURN_RATE * dt, TURN_RATE * dt))
	cruise *= 1 - 0.75 * math.clamp(math.abs(turn) / 1.4, 0, 1)

	if r.stalled > 0 then
		r.stalled -= dt
		if gap >= LUNGE then
			cruise *= STALL_PACE
		end
	end
	r.speed += math.clamp(cruise - r.speed, -110 * dt, 65 * dt)
	r.x -= math.sin(r.heading) * r.speed * dt
	r.z -= math.cos(r.heading) * r.speed * dt

	-- No further from the road than the player goes, and back to it bit by bit once they have
	local s = RoadNetwork.snap(r.x, r.z)
	local limit = if gap < Config.Cut then math.max(ROAD_LIMIT, theirs.off + Config.Margin) else ROAD_LIMIT
	if s.off > limit then
		local k = math.max(limit, s.off - COME_BACK * dt) / s.off
		r.x, r.z = s.x + (r.x - s.x) * k, s.z + (r.z - s.z) * k
	end
	-- never inside the car: out by the shorter way
	local ahead, right = seen(r, tx, tz, body)
	local deep, wide = body.long - math.abs(ahead), body.wide - math.abs(right)
	if deep > 0 and wide > 0 then
		local fx, fz = -math.sin(body.heading), -math.cos(body.heading)
		if wide < deep then
			local push = if right < 0 then -wide else wide
			r.x, r.z = r.x - fz * push, r.z + fx * push
		else
			local push = if ahead < 0 then -deep else deep
			r.x, r.z = r.x + fx * push, r.z + fz * push
		end
	end
	-- the slower the car, the longer it holds on; one that sits still is never let go
	if v > MOVING and RaiderBrain.beside(r, tx, tz, body, Config.GrabReach) then
		r.contact += dt
		local pace = math.clamp((v / top - 0.2) / 0.7, 0, 1)
		r.tired = r.contact > (Config.HoldSlow + (Config.HoldFast - Config.HoldSlow) * pace) * r.hold
	else
		r.contact = math.max(0, r.contact - dt * 0.5)
	end
	return gap
end

return RaiderBrain
