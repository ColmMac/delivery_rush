--!strict
--[[
	Closed loops for ambient traffic, made from the lists of junctions in CityData.Loops. Each loop keeps to the
	left-hand lane, rounds its corners off smoothly and follows curved roads.
]]
local CityData = require(script.Parent.CityData)
local MapConfig = require(script.Parent.MapConfig)

type Piece = { at: number, length: number, x: number, z: number, dx: number, dz: number, radius: number, turn: number }
-- radius 0: a straight from (x, z) along (dx, dz). Otherwise an arc that starts there; turn is 1 right, -1 left.
export type Stop = { at: number, axis: string } -- where to wait at a light, and the direction being driven
export type Loop = { map: string, length: number, speed: number, pieces: { Piece }, stops: { Stop } }

local TrafficPaths = {}
local Nodes = CityData.Nodes

local width: { [number]: number } = {}
for _, e in CityData.Edges do
	width[e[1] * 10000 + e[2]], width[e[2] * 10000 + e[1]] = e[3], e[3]
end
local signals: { [number]: boolean } = {}
for _, node in CityData.Signals do
	signals[node] = true
end

-- Distance from the middle of the road to the middle of the lane used
function TrafficPaths.lane(half: number): number
	return if half >= 30 then half * 0.6 else half * 0.46
end

local function build(route: { number }): Loop
	local n = #route
	local dirs, sides, halves = {}, {}, {}
	for i = 1, n do
		local a, b = Nodes[route[i]], Nodes[route[i % n + 1]]
		local dx, dz = b.x - a.x, b.z - a.z
		local len = math.sqrt(dx * dx + dz * dz)
		dirs[i] = { dx / len, dz / len }
		halves[i] = assert(width[route[i] * 10000 + route[i % n + 1]], "traffic loop leaves the road")
		sides[i] = TrafficPaths.lane(halves[i])
	end
	-- corners of the path: where the lane lines either side of each junction cross
	local corners = {}
	for i = 1, n do
		local before, node = (i - 2) % n + 1, Nodes[route[i]]
		local a, b = dirs[before], dirs[i]
		local cross = a[1] * b[2] - a[2] * b[1]
		-- left of travel (dx, dz) is (dz, -dx)
		local ax, az = node.x + a[2] * sides[before], node.z - a[1] * sides[before]
		local bx, bz = node.x + b[2] * sides[i], node.z - b[1] * sides[i]
		if math.abs(cross) < 0.05 then
			corners[i] = { (ax + bx) / 2, (az + bz) / 2 }
		else
			local t = ((bx - ax) * b[2] - (bz - az) * b[1]) / cross
			corners[i] = { ax + a[1] * t, az + a[2] * t }
		end
	end
	local lines = {}
	for i = 1, n do
		local a, b = corners[i], corners[i % n + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dx * dx + dz * dz)
		lines[i] = { dx / len, dz / len, len }
	end
	-- how much of each line a rounded corner uses up
	local cuts, radii, turns = {}, {}, {}
	for i = 1, n do
		local a, b = lines[(i - 2) % n + 1], lines[i]
		local angle = math.atan2(a[1] * b[2] - a[2] * b[1], a[1] * b[1] + a[2] * b[2])
		local room, half = 0.48 * math.min(a[3], b[3]), math.tan(math.abs(angle) / 2)
		if math.abs(angle) < 0.004 then
			cuts[i], radii[i], turns[i] = 0, 0, 0
		else
			local radius = if math.abs(angle) > 0.7 then math.min(if angle > 0 then 24 else 15, room / half) else room / half
			cuts[i], radii[i], turns[i] = radius * half, radius, math.sign(angle)
		end
	end
	local pieces: { Piece }, stops: { Stop }, at, widest = {}, {}, 0, 0
	for i = 1, n do
		local line, after = lines[i], i % n + 1
		local x, z = corners[i][1] + line[1] * cuts[i], corners[i][2] + line[2] * cuts[i]
		local length = line[3] - cuts[i] - cuts[after]
		if length > 0 then
			table.insert(pieces, { at = at, length = length, x = x, z = z, dx = line[1], dz = line[2], radius = 0, turn = 0 })
		end
		if signals[route[after]] then
			local back = halves[after] + 12 - cuts[after]
			table.insert(stops, { at = at + math.max(0, length - math.max(0, back)), axis = if math.abs(line[2]) > math.abs(line[1]) then "NS" else "EW" })
		end
		at += math.max(0, length)
		if radii[after] > 0 then
			local angle = 2 * math.atan2(cuts[after], radii[after])
			table.insert(pieces, {
				at = at,
				length = radii[after] * angle,
				x = corners[after][1] - line[1] * cuts[after],
				z = corners[after][2] - line[2] * cuts[after],
				dx = line[1],
				dz = line[2],
				radius = radii[after],
				turn = turns[after],
			})
			at += radii[after] * angle
		end
		widest = math.max(widest, halves[i])
	end
	return { map = MapConfig.at(Nodes[route[1]].x).id, length = at, speed = if widest >= 30 then 66 else 36, pieces = pieces, stops = stops }
end

TrafficPaths.Loops = {} :: { Loop }
for _, route in CityData.Loops do
	table.insert(TrafficPaths.Loops, build(route))
end

-- Position, heading (Roblox yaw) and corner radius (0 on a straight) after `s` studs along the loop
function TrafficPaths.at(loop: Loop, s: number): (number, number, number, number)
	s %= loop.length
	local pieces = loop.pieces
	local lo, hi = 1, #pieces
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if pieces[mid].at <= s then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local p = pieces[lo]
	s -= p.at
	local dx, dz = p.dx, p.dz
	if p.radius == 0 then
		return p.x + dx * s, p.z + dz * s, math.atan2(-dx, -dz), 0
	end
	local a, r, t = s / p.radius, p.radius, p.turn
	local c, n = math.cos(a), math.sin(a)
	-- right of travel is (-dz, dx); the centre of the arc is on the inside of the turn
	local rx, rz = -dz * t, dx * t
	return p.x + dx * r * n + rx * r * (1 - c), p.z + dz * r * n + rz * r * (1 - c), math.atan2(-(dx * c + rx * n), -(dz * c + rz * n)), r
end

return TrafficPaths
