--!strict
-- Closed loops for ambient traffic. A car's place is a pure function of server time, so every
-- client shows the same traffic without any networking.
local CityData = require(script.Parent.CityData)

export type Loop = { x0: number, x1: number, z0: number, z1: number, length: number }

local TrafficPaths = {}
local R = 14 -- corner radius
local L, H = CityData.Lines, CityData.HalfWidths

local exists: { [string]: boolean } = {}
for _, e in CityData.Edges do
	exists[`{e[1]}-{e[2]}`] = true
end
local function clear(c0: number, c1: number, r0: number, r1: number): boolean
	local function node(c: number, r: number): number
		return (r - 1) * 7 + c
	end
	for c = c0, c1 - 1 do
		if not exists[`{node(c, r0)}-{node(c + 1, r0)}`] or not exists[`{node(c, r1)}-{node(c + 1, r1)}`] then
			return false
		end
	end
	for r = r0, r1 - 1 do
		if not exists[`{node(c0, r)}-{node(c0, r + 1)}`] or not exists[`{node(c1, r)}-{node(c1, r + 1)}`] then
			return false
		end
	end
	return true
end

-- Clockwise seen from above: that keeps everyone in the left-hand (outer) lane.
local function lane(i: number): number
	return if H[i] > 22 then 12 else 9
end
TrafficPaths.Loops = {} :: { Loop }
for _, b in { { 1, 7, 1, 7 }, { 2, 6, 2, 6 }, { 3, 5, 2, 5 }, { 2, 4, 3, 6 }, { 4, 6, 3, 7 }, { 1, 3, 1, 4 }, { 1, 4, 4, 7 }, { 5, 7, 3, 6 } } do
	if clear(b[1], b[2], b[3], b[4]) then
		local x0, x1 = L[b[1]] - lane(b[1]), L[b[2]] + lane(b[2])
		local z0, z1 = L[b[3]] - lane(b[3]), L[b[4]] + lane(b[4])
		table.insert(TrafficPaths.Loops, { x0 = x0, x1 = x1, z0 = z0, z1 = z1, length = 2 * (x1 - x0 + z1 - z0) - 8 * R + 2 * math.pi * R })
	end
end

-- Position and heading (Roblox yaw) after `s` studs along the loop
function TrafficPaths.at(loop: Loop, s: number): (number, number, number)
	s %= loop.length
	local w, h, arc = loop.x1 - loop.x0 - 2 * R, loop.z1 - loop.z0 - 2 * R, math.pi * R / 2
	-- four sides: direction, start of the straight, centre of the corner that follows
	local sides = {
		{ 1, 0, loop.x0 + R, loop.z0, w, loop.x1 - R, loop.z0 + R },
		{ 0, 1, loop.x1, loop.z0 + R, h, loop.x1 - R, loop.z1 - R },
		{ -1, 0, loop.x1 - R, loop.z1, w, loop.x0 + R, loop.z1 - R },
		{ 0, -1, loop.x0, loop.z1 - R, h, loop.x0 + R, loop.z0 + R },
	}
	for _, d in sides do
		local dx, dz = d[1], d[2]
		if s <= d[5] then
			return d[3] + dx * s, d[4] + dz * s, math.atan2(-dx, -dz)
		end
		s -= d[5]
		if s <= arc then
			local a = s / R
			-- start at the outside of the corner (left of travel) and sweep right
			local ox, oz = dz * R, -dx * R
			local c, n = math.cos(a), math.sin(a)
			local hx, hz = dx * c - dz * n, dz * c + dx * n
			return d[6] + ox * c - oz * n, d[7] + oz * c + ox * n, math.atan2(-hx, -hz)
		end
		s -= arc
	end
	return loop.x0 + R, loop.z0, math.atan2(-1, 0)
end

return TrafficPaths
