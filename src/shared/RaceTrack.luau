--!strict
--[[
	The speedway measured along the lap. `s` is studs from the start line in the racing direction: it goes on counting
	after a lap and is negative on the grid. `side` is studs to the right of the middle of the track.
	CityData.Track.racing holds the lap at even steps (tools/assets/speedway.py writes it) and this fills in what lies
	between, smoothly enough to drive a car along. No Instances.
]]
local CityData = require(script.Parent.CityData)

local ROWS = CityData.Track.racing
local LENGTH = CityData.Track.length
local STEP = LENGTH / #ROWS
local BACK, AHEAD = 12, 24 -- rows looked at round where a car was last seen

local RaceTrack = {
	Length = LENGTH, -- of a lap
	Half = CityData.Track.half,
	Steps = #ROWS,
	Step = STEP, -- studs between two of them
}

-- The rows before and after a distance, and how far it is from one to the other (0 to 1)
local function between(s: number): (any, any, number)
	local at = s % LENGTH / STEP
	local i = math.floor(at)
	return ROWS[i % #ROWS + 1], ROWS[(i + 1) % #ROWS + 1], at - i
end

-- The place, and the heading of a car going round there: 0 faces north, and it grows to the left
function RaceTrack.at(s: number, side: number): (number, number, number)
	local a, b, t = between(s)
	-- a curve through both rows that leaves each one the way the track goes there
	local t2, t3 = t * t, t * t * t
	local fromA, outA, toB, inB = 2 * t3 - 3 * t2 + 1, (t3 - 2 * t2 + t) * STEP, 3 * t2 - 2 * t3, (t3 - t2) * STEP
	local x = a.x * fromA + a.dx * outA + b.x * toB + b.dx * inB
	local z = a.z * fromA + a.dz * outA + b.z * toB + b.dz * inB
	local dx, dz = a.dx + (b.dx - a.dx) * t, a.dz + (b.dz - a.dz) * t
	local length = math.sqrt(dx * dx + dz * dz)
	dx, dz = dx / length, dz / length
	return x - dz * side, z + dx * side, math.atan2(-dx, -dz)
end

-- How far to the right of the middle the fast way round is
function RaceTrack.line(s: number): number
	local a, b, t = between(s)
	return a.off + (b.off - a.off) * t
end

-- How sharply the middle of the track bends there: radians per stud, more than 0 to the right
function RaceTrack.bend(s: number): number
	local a, b = between(s)
	return (a.dx * b.dz - a.dz * b.dx) / STEP
end

-- From one distance to another by the shorter way round, for cars that are on different laps
function RaceTrack.gap(from: number, to: number): number
	return (to - from + LENGTH / 2) % LENGTH - LENGTH / 2
end

--[[
	The other way round: how far along the lap a place is, and how far to the right of the middle.
	With `from`, a distance the car had a moment ago, only the track near there is looked at and the answer goes on
	counting from it: a car is never taken for one on the far side of a wall, and laps add up.
]]
function RaceTrack.near(x: number, z: number, from: number?): (number, number)
	local first, count = 0, #ROWS
	if from then
		first, count = math.floor(from / STEP) - BACK, BACK + AHEAD
	end
	local best, nearest = first, math.huge
	for i = first, first + count - 1 do
		local row = ROWS[i % #ROWS + 1]
		local gap = (row.x - x) ^ 2 + (row.z - z) ^ 2
		if gap < nearest then
			best, nearest = i, gap
		end
	end
	local s, side = best * STEP, 0
	for _ = 1, 4 do -- settles on the spot exactly beside the car, in bends too
		local cx, cz, heading = RaceTrack.at(s, 0)
		local dx, dz = -math.sin(heading), -math.cos(heading)
		s += (x - cx) * dx + (z - cz) * dz
		side = (z - cz) * dx - (x - cx) * dz
	end
	return s, side
end

-- Where the middle of a car goes on the grid, `long` studs from nose to tail. Place 1 is at the front; the boxes are
-- painted on the tarmac by speedway.py.
function RaceTrack.slot(place: number, long: number): (number, number)
	return -12 * (place - 1) - 6.6 - long / 2, if place % 2 == 1 then -9 else 9
end

return RaceTrack
