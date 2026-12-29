--!strict
--[[
	Drives the car along the film route by giving the same input a player does: steering, gas, handbrake and nitro. The
	car's own physics do the rest, so it can be knocked about, and steers back.

	It aims for a point down the road, goes round traffic, slows down for corners and picks a speed that brings it to
	each corner when the song wants it there. If it gets stuck it backs out.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local FilmConfig = require(Shared.FilmConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Input = require(script.Parent.Parent.Drive.Input)
local Traffic = require(script.Parent.Parent.World.Traffic)
local Route = require(script.Parent.Route)

local Autopilot = {}
Autopilot.Tune = { limit = 1.1, early = 0.18, straight = 45, least = 0.15, lead = 0.25 }

local SLOWEST, FASTEST = 62, 200 -- the speeds it may pick to be on time
local GENTLE = 0.72 -- the most it steers outside a drift: more would start one
local BITE = 1.06 / math.rad(24) -- how a slide's angle bends the path, as in VehicleDynamics
local GATHER = 24 -- studs over which it comes back to its line
local ROOM = 8.6 -- studs between the middle of our car and that of one it passes
local STUCK, BACK = 0.9, 1.1 -- seconds of going nowhere before it backs up, and how long it does

export type Pilot = {
	path: Route.Path,
	s: number, -- how far along
	side: number, -- studs right of the line
	aside: number, -- eased: how far it means to be, to pass traffic
	slow: number,
	back: number, -- seconds of reversing left
	zone: Route.Zone?, -- the corner it is drifting round
	since: number, -- seconds into it
	last: number,
}

function Autopilot.new(path: Route.Path): Pilot
	return { path = path, s = 0, side = 0, aside = 0, slow = 0, back = 0, zone = nil, since = 0, last = os.clock() }
end

-- How far `b` points to the right of `a`
local function angle(a: Vector3, b: Vector3): number
	return math.atan2(a.X * b.Z - a.Z * b.X, a:Dot(b))
end

-- Which way to lean to get past the traffic ahead
local function dodge(pilot: Pilot, speed: number): number
	local half = 0
	local aside, nearest = 0, math.huge
	for _, car in Traffic.cars do
		if car.visible then
			local at = car.pose.Position
			local s, side = Route.near(pilot.path, at.X, at.Z, pilot.s + 40, 40, 70)
			local gap = s - pilot.s
			if gap > -12 and gap < 30 + speed * 0.9 and gap < nearest and math.abs(side) < ROOM then
				nearest = gap
				local p = Route.at(pilot.path, s)
				half = RoadNetwork.snap(p.X, p.Z).half
				aside = side + (if side > 0 then -ROOM else ROOM)
			end
		end
	end
	local most = math.max(0, half - 6)
	return math.clamp(aside, -most, most)
end

-- The speed that gets it to the next mark on time
local function pace(pilot: Pilot, t: number): number
	for _, mark in FilmConfig.Marks do
		local zone = pilot.path.corners[mark.corner]
		if zone and pilot.s < zone.middle - 4 then
			return math.clamp((zone.middle - pilot.s) / math.max(mark.at - t, 0.4), SLOWEST, FASTEST)
		end
	end
	return FASTEST
end

-- `t`: seconds into the film. Before it starts the car stands on its brakes
function Autopilot.read(pilot: Pilot, t: number): Input.Reading
	local input = { throttle = 0, steer = 0, handbrake = false, nitro = false, analog = true }
	local ride = DriveController.ride
	local now = os.clock()
	local dt = math.clamp(now - pilot.last, 0, 0.1)
	pilot.last = now
	if not ride then
		return input
	end
	local speed = DriveController.telemetry.forwardSpeed
	if t < 0 then
		input.throttle = math.clamp(-speed / 6, -1, 1)
		return input
	end
	local path, chassis = pilot.path, ride.chassis
	local cf = chassis.CFrame
	pilot.s, pilot.side = Route.near(path, cf.X, cf.Z, pilot.s)
	pilot.aside += ((if pilot.zone then 0 else dodge(pilot, speed)) - pilot.aside) * (1 - math.exp(-3.5 * dt))

	-- how sharply to bend the way the car travels, per stud and to the right: like the road just ahead, plus whatever
	-- brings it back onto its line. In a drift the nose points elsewhere, so it goes by the way the car is moving
	local v = chassis.AssemblyLinearVelocity
	v = Vector3.new(v.X, 0, v.Z)
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
	local travel = if v.Magnitude > 15 and v:Dot(look) > 0 then v.Unit else look
	local _, way = Route.at(path, pilot.s)
	local off = pilot.side - pilot.aside
	local astray = angle(way, travel)
	local lead = pilot.s + Autopilot.Tune.lead * math.abs(speed)
	local _, before = Route.at(path, lead - 4)
	local _, after = Route.at(path, lead + 4)
	local bend = angle(before, after) / 8 - math.clamp(off, -12, 12) / GATHER ^ 2 - astray * 2 / GATHER

	-- stuck against something: back out with the wheel the other way
	pilot.slow = if math.abs(speed) < 7 and t > 1.5 then pilot.slow + dt else 0
	if pilot.slow > STUCK then
		pilot.back, pilot.slow = BACK, 0
	end
	if pilot.back > 0 then
		pilot.back -= dt
		input.throttle, input.steer = -1, if bend > 0 then -0.8 else 0.8
		return input
	end

	-- corners: brake in time, then throw it in
	local grip = ride.stats.grip
	local want = pace(pilot, t)
	local zone: Route.Zone? = nil
	for _, corner in path.corners do
		if corner.radius < 80 and pilot.s < corner.to - 0.12 * speed then
			local limit = math.sqrt(grip * Autopilot.Tune.limit * corner.radius)
			want = math.min(want, math.sqrt(limit ^ 2 + 2 * ride.stats.brake * 0.6 * math.max(0, corner.from - 10 - pilot.s)))
			if corner.drift and pilot.s > corner.from - Autopilot.Tune.early * speed then
				-- let go just before the nose points the way out: the car goes on turning towards its nose for a moment
				local _, out = Route.at(path, corner.to + 6)
				local left = angle(look, out) * corner.turn
				if left > math.rad(Autopilot.Tune.straight) or pilot.s < corner.middle - corner.radius * 0.4 then
					zone = corner
				end
			end
		end
	end
	if zone ~= pilot.zone then
		pilot.zone, pilot.since = zone, 0
	end
	local lost = math.abs(pilot.side) > 14
	if lost then -- knocked off the road: back to it first
		want = math.min(want, 42)
	end
	for _, window in FilmConfig.Nitro do
		if t >= window[1] and t < window[2] and not lost and not (zone and pilot.s < zone.middle) then
			input.nitro = true
		end
	end
	input.throttle = math.clamp((want - speed) / 6, -1, 1)
	if input.nitro then
		input.throttle = 1
	end
	if zone and speed > 24 and not lost then
		-- the slide bends the path by how far the car hangs out, and the wheel sets that
		pilot.since += dt
		local lean = bend * v.Magnitude ^ 2 / (grip * BITE)
		local share = lean * zone.turn / math.rad(24)
		input.steer = zone.turn * math.clamp(((share - 0.35) / 0.65) * 2 - 1, Autopilot.Tune.least, 1)
		if pilot.since < 0.3 then -- held hard over, which is what swings the tail out
			input.steer = zone.turn
		end
		if not DriveController.telemetry.drifting and pilot.since > 0.1 then -- a dab of handbrake if that was not enough
			input.steer, input.handbrake = zone.turn, true
		end
		input.throttle = math.max(input.throttle, 0.45) -- off the gas it would straighten up
	else
		local lock =
			math.rad(ride.stats.steerLow + (ride.stats.steerHigh - ride.stats.steerLow) * math.clamp(math.abs(speed) / ride.stats.topSpeed, 0, 1) ^ 0.7)
		local over = chassis.AssemblyAngularVelocity.Y + bend * v.Magnitude -- less than 0: turning right faster than it means to
		input.steer = math.clamp(math.atan(bend * ride.wheelbase) / lock * 1.15 + over * 0.12, -GENTLE, GENTLE)
	end
	return input
end

return Autopilot
