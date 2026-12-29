--!strict
--[[
	Drives the racers that fill the grid (RaceService): cars as plain numbers, measured along the lap of RaceTrack.
	Each goes round about as fast as its car could without sliding: flat out where it can, braking for the bends. They
	keep off each other and off the players, pass where there is room, and wait behind where there is not. The field is
	held together a little: one that is well ahead of the player it is up against takes it easier, one that is behind
	tries harder. No Instances.
]]
local RaceTrack = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").RaceTrack)

export type Stats = { topSpeed: number, accel: number, brake: number, grip: number }
export type Racer = {
	s: number, -- of its middle, along the lap
	side: number, -- studs to the right of the middle of the track
	speed: number,
	slide: number, -- studs a second to the right
	top: number,
	accel: number,
	brake: number,
	limits: { number }, -- the fastest it can go at each row of the track
	taste: number, -- how far beside the fast way round it likes to be
	wait: number, -- seconds until it notices the green light
	stuck: number, -- seconds it has been standing still; less than 0 while it drives on regardless
	down: number, -- seconds until it drives on after a takedown
}
export type Other = { s: number, side: number, speed: number } -- any car on the track

local RaceDriver = {}

local GRIP, BRAKE, PULL = 0.8, 0.55, 0.92 -- share of what a car can do that a good driver uses
local ROOM = RaceTrack.Half - 5.5 -- how far from the middle they go
local LONG, WIDE = 19, 9 -- studs that two cars need, nose to tail and side by side
local ACROSS = 16 -- the fastest they move over, studs a second
local HOLD, EASE, PUSH = 3000, 0.08, 0.05 -- studs apart for all of it, the most they slow down and speed up
local THROWN = 130 -- how quickly one that has been blown up loses its speed, studs a second squared
local PATIENCE, BARGE = 3, 2.5 -- seconds stood still before it stops minding the others, and for how long
local CURVE = 3 -- rows either side that a bend is measured over

-- How sharply the fast way round bends at each row
local bends: { number } = {}
do
	local function at(i: number): (number, number)
		local s = i * RaceTrack.Step
		local x, z = RaceTrack.at(s, RaceTrack.line(s))
		return x, z
	end
	for i = 0, RaceTrack.Steps - 1 do
		local ax, az = at(i - CURVE)
		local bx, bz = at(i)
		local cx, cz = at(i + CURVE)
		local ux, uz, vx, vz, wx, wz = bx - ax, bz - az, cx - bx, cz - bz, cx - ax, cz - az
		local product = math.sqrt((ux * ux + uz * uz) * (vx * vx + vz * vz) * (wx * wx + wz * wz))
		bends[i + 1] = 2 * math.abs(ux * vz - uz * vx) / product
	end
end

-- The fastest a car can be going at each row, with the next bends in mind
local function limitsOf(top: number, grip: number, brake: number): { number }
	local limits = {}
	for i, bend in bends do
		limits[i] = math.min(top, math.sqrt(grip / math.max(bend, 1e-5)))
	end
	for i = #limits * 2, 1, -1 do -- twice round, because the last bend is followed by the first
		local here, after = (i - 1) % #limits + 1, i % #limits + 1
		limits[here] = math.min(limits[here], math.sqrt(limits[after] ^ 2 + 2 * brake * RaceTrack.Step))
	end
	return limits
end

-- `pace`: 1 drives the car as well as a good player would, without nitro
function RaceDriver.new(stats: Stats, pace: number, s: number, side: number, rng: Random): Racer
	local top, brake = stats.topSpeed * pace, stats.brake * BRAKE
	return {
		s = s,
		side = side,
		speed = 0,
		slide = 0,
		top = top,
		accel = stats.accel * PULL * pace,
		brake = brake,
		limits = limitsOf(top, stats.grip * GRIP * pace * pace, brake),
		taste = rng:NextNumber(-3.5, 3.5),
		wait = rng:NextNumber(0.1, 0.45),
		stuck = 0,
		down = 0,
	}
end

-- Blown up: it comes down on its wheels where it was, and has to start again
function RaceDriver.takeDown(r: Racer, seconds: number)
	r.down = seconds
end

local function limitAt(r: Racer): number
	local at = r.s % RaceTrack.Length / RaceTrack.Step
	local i = math.floor(at)
	local a, b = r.limits[i % #r.limits + 1], r.limits[(i + 1) % #r.limits + 1]
	return a + (b - a) * (at - i)
end

-- Whether it can move over to a line: nobody beside it there, or just ahead. Those behind on its own line do not matter.
local function free(r: Racer, others: { Other }, side: number): boolean
	if math.abs(side) > ROOM then
		return false
	end
	local moving = math.abs(side - r.side) > 3
	for _, other in others do
		if other ~= r :: any and math.abs(other.side - side) < WIDE - 1 then
			local ahead = RaceTrack.gap(r.s, other.s)
			if ahead < LONG + 5 and ahead > (if moving then -LONG else 0) then
				return false
			end
		end
	end
	return true
end

--[[
	One step. `others` are all cars on the track, this one may be among them. `rival` is how far along the player is that
	this racer is up against, if any. `cool` is for after the finish. `extra`: how much faster than usual it tries to be,
	as a share, to catch a player who has run away with the race.
]]
function RaceDriver.step(r: Racer, others: { Other }, rival: number?, cool: boolean, dt: number, extra: number?)
	if r.wait > 0 then
		r.wait -= dt
		return
	elseif r.down > 0 then
		r.down -= dt
		r.speed, r.slide = math.max(0, r.speed - THROWN * dt), 0
		r.s += r.speed * dt
		return
	end
	r.stuck = if r.stuck < 0 then math.min(0, r.stuck + dt) elseif r.speed < 3 then r.stuck + dt else 0
	if r.stuck > PATIENCE then
		r.stuck = -BARGE
	end
	if r.stuck < 0 then -- no jam lasts, whatever the players park across the track
		others = {}
	end
	local effort = if cool then 0.6 elseif rival then 1 + math.clamp((rival - r.s) / HOLD, -EASE, PUSH) + (extra or 0) else 1
	local limit = limitAt(r) * effort
	local goal = math.clamp(RaceTrack.line(r.s + 10 + r.speed * 0.35) + r.taste, -ROOM, ROOM)

	-- whoever is in the way first
	local first, nearest = nil :: Other?, math.huge
	for _, other in others do
		if other ~= r :: any then
			local ahead = RaceTrack.gap(r.s, other.s)
			local look = LONG + 8 + r.speed * 0.15 + math.max(0, r.speed - other.speed) * 1.1
			if ahead >= LONG and ahead < look and ahead < nearest and math.abs(other.side - goal) < WIDE then
				first, nearest = other, ahead
			end
		end
	end
	if first then
		local left, right = first.side - WIDE - 0.5, first.side + WIDE + 0.5
		local nearer, further = left, right
		if math.abs(right - r.side) < math.abs(left - r.side) then
			nearer, further = right, left
		end
		if free(r, others, nearer) then
			goal = nearer
		elseif free(r, others, further) then
			goal = further
		elseif math.abs(first.side - r.side) < WIDE - 1 then -- no way past: stay behind
			limit = math.min(limit, first.speed + (nearest - LONG) * 1.2)
		else
			goal = r.side
		end
	end
	for _, other in others do
		if other == r :: any then
			continue
		end
		local ahead, beside = RaceTrack.gap(r.s, other.s), r.side - other.side
		if math.abs(ahead) < LONG then -- side by side: keep to our own side of them
			goal = if beside >= 0 then math.max(goal, other.side + WIDE) else math.min(goal, other.side - WIDE)
		end
		if ahead > 0 and ahead < LONG + 14 and math.abs(beside) < WIDE - 1.5 then
			-- not past them yet; behind one that has stopped, creep up while pulling out
			limit = math.min(limit, math.max(other.speed + (ahead - LONG) * 1.6, if ahead > LONG + 1 then 7 else 0))
		end
	end
	goal = math.clamp(goal, -ROOM, ROOM)

	local across = math.min(ACROSS, 3 + r.speed * 0.28)
	local want = math.clamp((goal - r.side) * 1.7, -across, across)
	r.slide += math.clamp(want - r.slide, -45 * dt, 45 * dt)
	r.side = math.clamp(r.side + r.slide * dt, -ROOM, ROOM)
	limit = math.max(0, limit)
	if r.speed < limit then
		local launch = 1 + 0.35 * math.exp(-(r.speed / 24) ^ 2) -- the same as the players' cars (VehicleDynamics)
		local top = r.top * math.max(effort, 1)
		r.speed = math.min(limit, r.speed + r.accel * launch * math.max(0, 1 - (r.speed / top) ^ 2.2) * dt)
	else
		r.speed = math.max(limit, r.speed - r.brake * 1.6 * dt)
	end
	-- the inside of a bend is the shorter way
	r.s += r.speed * dt / math.max(0.5, 1 - r.side * RaceTrack.bend(r.s))
end

return RaceDriver
