--!strict
-- Road graph queries used by the server (pay, spawning) and the client (GPS line, minimap).
-- Works in the XZ plane; points are { x: number, z: number }.
local CityData = require(script.Parent.CityData)

export type Point = { x: number, z: number }
export type Snap = { a: number, b: number, x: number, z: number, t: number, off: number }

local RoadNetwork = {}
local Nodes, Edges = CityData.Nodes, CityData.Edges

local neighbours: { [number]: { { to: number, len: number } } } = {}
for i in Nodes do
	neighbours[i] = {}
end
for _, e in Edges do
	local a, b = Nodes[e[1]], Nodes[e[2]]
	local len = math.abs(a.x - b.x) + math.abs(a.z - b.z)
	table.insert(neighbours[e[1]], { to = e[2], len = len })
	table.insert(neighbours[e[2]], { to = e[1], len = len })
end

local LocationById = {}
for _, l in CityData.Locations do
	LocationById[l.id] = l
end
RoadNetwork.LocationById = LocationById

-- Closest point on any road centreline
function RoadNetwork.snap(x: number, z: number): Snap
	local best: Snap? = nil
	for _, e in Edges do
		local a, b = Nodes[e[1]], Nodes[e[2]]
		local dx, dz = b.x - a.x, b.z - a.z
		local len2 = dx * dx + dz * dz
		local t = math.clamp(((x - a.x) * dx + (z - a.z) * dz) / len2, 0, 1)
		local px, pz = a.x + dx * t, a.z + dz * t
		local off = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
		if not best or off < best.off then
			best = { a = e[1], b = e[2], x = px, z = pz, t = t, off = off }
		end
	end
	return best :: Snap
end

-- Shortest paths between every pair of junctions, worked out once at load. Making a set of job offers
-- measures hundreds of distances, so each lookup has to be cheap.
local pathLength: { { number } } = {}
local previous: { { number } } = {} -- previous[from][to] = junction visited just before `to`
for source in Nodes do
	local cost: { number }, from: { number } = table.create(#Nodes, math.huge), table.create(#Nodes, 0)
	local done: { [number]: boolean } = {}
	cost[source] = 0
	while true do
		local cur, curCost = 0, math.huge
		for n, c in cost do
			if not done[n] and c < curCost then
				cur, curCost = n, c
			end
		end
		if cur == 0 then
			break
		end
		done[cur] = true
		for _, link in neighbours[cur] do
			if curCost + link.len < cost[link.to] then
				cost[link.to] = curCost + link.len
				from[link.to] = cur
			end
		end
	end
	pathLength[source], previous[source] = cost, from
end

local function toNode(node: number, p: Snap): number
	local n = Nodes[node]
	return math.abs(n.x - p.x) + math.abs(n.z - p.z)
end

-- Best pair of junctions to leave the first road and join the second by
local function link(s: Snap, g: Snap): (number, number, number)
	local bestA, bestB, best = s.a, g.a, math.huge
	for _, a in { s.a, s.b } do
		for _, b in { g.a, g.b } do
			local total = toNode(a, s) + pathLength[a][b] + toNode(b, g)
			if total < best then
				bestA, bestB, best = a, b, total
			end
		end
	end
	return bestA, bestB, best
end

-- Returns the polyline from start to goal along the roads and its length.
function RoadNetwork.route(x1: number, z1: number, x2: number, z2: number): ({ Point }, number)
	local s, g = RoadNetwork.snap(x1, z1), RoadNetwork.snap(x2, z2)
	local start: Point, goal: Point = { x = s.x, z = s.z }, { x = g.x, z = g.z }
	if s.a == g.a and s.b == g.b then
		return { start, goal }, math.abs(s.x - g.x) + math.abs(s.z - g.z)
	end
	local first, node, length = link(s, g)
	local reversed: { Point } = { goal }
	while node ~= 0 do
		table.insert(reversed, { x = Nodes[node].x, z = Nodes[node].z })
		node = previous[first][node]
	end
	table.insert(reversed, start)
	local points: { Point } = {}
	for i = #reversed, 1, -1 do
		local p, last = reversed[i], points[#points]
		if not last or math.abs(p.x - last.x) + math.abs(p.z - last.z) > 0.5 then
			table.insert(points, p)
		end
	end
	return points, length
end

function RoadNetwork.distance(x1: number, z1: number, x2: number, z2: number): number
	local s, g = RoadNetwork.snap(x1, z1), RoadNetwork.snap(x2, z2)
	if s.a == g.a and s.b == g.b then
		return math.abs(s.x - g.x) + math.abs(s.z - g.z)
	end
	local _, _, length = link(s, g)
	return length
end

-- A spot in the left-hand lane near (x, z), shifted `along` studs down the road.
-- Returns position and the direction of travel (UK side of the road).
function RoadNetwork.laneSpot(x: number, z: number, along: number): (Point, Point)
	local s = RoadNetwork.snap(x, z)
	local a, b = Nodes[s.a], Nodes[s.b]
	local len = math.abs(a.x - b.x) + math.abs(a.z - b.z)
	local dx, dz = (b.x - a.x) / len, (b.z - a.z) / len
	-- which side of the centreline are we on? drive in the lane on that side
	local side = (z - s.z) * dx - (x - s.x) * dz -- > 0: right-hand side when facing a -> b
	local dir = if side > 0 then -1 else 1
	local t = math.clamp(s.t * len + along, 40, len - 40)
	local cx, cz = a.x + dx * t, a.z + dz * t
	local hx, hz = dx * dir, dz * dir
	-- left of heading (hx, hz) is (hz, -hx)
	return { x = cx + hz * 11, z = cz - hx * 11 }, { x = hx, z = hz }
end

return RoadNetwork
