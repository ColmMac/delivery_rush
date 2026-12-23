--!strict
-- Road graph queries used by the server (pay, spawning) and the client (GPS line, maps).
-- Works in the XZ plane; points are { x: number, z: number }.
local CityData = require(script.Parent.CityData)

export type Point = { x: number, z: number }
export type Snap = { a: number, b: number, x: number, z: number, t: number, off: number, half: number }

local RoadNetwork = {}
local Nodes, Edges = CityData.Nodes, CityData.Edges
RoadNetwork.Motorway = 30 -- roads at least this wide (half width) are motorways

local neighbours: { [number]: { { to: number, len: number } } } = {}
for i in Nodes do
	neighbours[i] = {}
end
for _, e in Edges do
	local a, b = Nodes[e[1]], Nodes[e[2]]
	local len = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
	table.insert(neighbours[e[1]], { to = e[2], len = len })
	table.insert(neighbours[e[2]], { to = e[1], len = len })
end

local LocationById = {}
for _, l in CityData.Locations do
	LocationById[l.id] = l
end
RoadNetwork.LocationById = LocationById

-- Squared distance from a point to a stretch of road, and how far along it (0-1) the nearest spot is
local function offRoad(e: { number }, x: number, z: number): (number, number)
	local a, b = Nodes[e[1]], Nodes[e[2]]
	local dx, dz = b.x - a.x, b.z - a.z
	local t = math.clamp(((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz), 0, 1)
	local ox, oz = x - a.x - dx * t, z - a.z - dz * t
	return ox * ox + oz * oz, t
end

-- The few roads that can be the nearest one to somewhere in a square of the map, worked out when first asked for
local CELL = 64
local nearby: { [number]: { number } } = {}
local function candidates(x: number, z: number): { number }
	local cx, cz = x // CELL, z // CELL
	local key = cx * 65536 + cz
	local known = nearby[key]
	if known then
		return known
	end
	local mx, mz = (cx + 0.5) * CELL, (cz + 0.5) * CELL
	local away, closest = {}, math.huge
	for i, e in Edges do
		away[i] = math.sqrt((offRoad(e, mx, mz)))
		closest = math.min(closest, away[i])
	end
	local list = {}
	for i, d in away do
		if d <= closest + CELL * 1.42 then -- the square's diagonal: anything further loses everywhere in it
			table.insert(list, i)
		end
	end
	nearby[key] = list
	return list
end

-- Closest point on any road centreline
function RoadNetwork.snap(x: number, z: number): Snap
	local best, bestEdge, bestT = math.huge, 1, 0
	for _, i in candidates(x, z) do
		local d, t = offRoad(Edges[i], x, z)
		if d < best then
			best, bestEdge, bestT = d, i, t
		end
	end
	local e = Edges[bestEdge]
	local a, b = Nodes[e[1]], Nodes[e[2]]
	return { a = e[1], b = e[2], x = a.x + (b.x - a.x) * bestT, z = a.z + (b.z - a.z) * bestT, t = bestT, off = math.sqrt(best), half = e[3] }
end

-- The roads never change, so the shortest ways out of a junction are worked out once and remembered
type Tree = { cost: { [number]: number }, from: { [number]: number } }
local trees: { [number]: Tree } = {}
local function treeFrom(source: number): Tree
	local known = trees[source]
	if known then
		return known
	end
	local cost: { [number]: number }, from: { [number]: number } = { [source] = 0 }, {}
	local heap: { { number } } = { { 0, source } } -- cheapest first
	local function push(c: number, n: number)
		local i = #heap + 1
		while i > 1 and heap[i // 2][1] > c do
			heap[i] = heap[i // 2]
			i //= 2
		end
		heap[i] = { c, n }
	end
	local function pop(): (number, number)
		local top, last = heap[1], table.remove(heap) :: { number }
		local size = #heap
		if size > 0 then
			local i = 1
			while true do
				local child = i * 2
				if child > size then
					break
				elseif child < size and heap[child + 1][1] < heap[child][1] then
					child += 1
				end
				if heap[child][1] >= last[1] then
					break
				end
				heap[i] = heap[child]
				i = child
			end
			heap[i] = last
		end
		return top[1], top[2]
	end
	while #heap > 0 do
		local c, n = pop()
		if c <= cost[n] then
			for _, link in neighbours[n] do
				local d = c + link.len
				if d < (cost[link.to] or math.huge) then
					cost[link.to], from[link.to] = d, n
					push(d, link.to)
				end
			end
		end
	end
	local tree = { cost = cost, from = from }
	trees[source] = tree
	return tree
end

-- Cheapest pair of ends to leave and enter by. Trees start at the goal's ends, as many starts share a goal.
local function best(s: Snap, g: Snap): (number, number, number)
	local function dist(node: number, p: Snap): number
		local n = Nodes[node]
		return math.sqrt((n.x - p.x) ^ 2 + (n.z - p.z) ^ 2)
	end
	local total, leave, enter = math.huge, s.a, g.a
	for _, goal in { g.a, g.b } do
		local cost, last = treeFrom(goal).cost, dist(goal, g)
		for _, start in { s.a, s.b } do
			local d = dist(start, s) + (cost[start] or math.huge) + last
			if d < total then
				total, leave, enter = d, start, goal
			end
		end
	end
	return total, leave, enter
end

function RoadNetwork.distance(x1: number, z1: number, x2: number, z2: number): number
	local s, g = RoadNetwork.snap(x1, z1), RoadNetwork.snap(x2, z2)
	if s.a == g.a and s.b == g.b then
		return math.sqrt((s.x - g.x) ^ 2 + (s.z - g.z) ^ 2)
	end
	return (best(s, g))
end

-- Returns the polyline from start to goal along the roads and its length
function RoadNetwork.route(x1: number, z1: number, x2: number, z2: number): ({ Point }, number)
	local s, g = RoadNetwork.snap(x1, z1), RoadNetwork.snap(x2, z2)
	local points: { Point } = { { x = s.x, z = s.z } }
	local function add(p: Point)
		local last = points[#points]
		if math.abs(p.x - last.x) + math.abs(p.z - last.z) > 0.5 then
			table.insert(points, { x = p.x, z = p.z })
		end
	end
	if s.a == g.a and s.b == g.b then
		table.insert(points, { x = g.x, z = g.z })
		return points, math.sqrt((s.x - g.x) ^ 2 + (s.z - g.z) ^ 2)
	end
	local total, leave, enter = best(s, g)
	local from = treeFrom(enter).from
	local node: number? = leave
	while node do
		add(Nodes[node])
		node = from[node]
	end
	add({ x = g.x, z = g.z })
	return points, total
end

-- A spot in the left-hand lane near (x, z), shifted `along` studs down the road.
-- Returns position and the direction of travel (UK side of the road).
function RoadNetwork.laneSpot(x: number, z: number, along: number): (Point, Point)
	local s = RoadNetwork.snap(x, z)
	local a, b = Nodes[s.a], Nodes[s.b]
	local len = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
	local dx, dz = (b.x - a.x) / len, (b.z - a.z) / len
	-- which side of the centreline are we on? drive in the lane on that side
	local side = (z - s.z) * dx - (x - s.x) * dz -- > 0: right-hand side when facing a -> b
	local dir = if side > 0 then -1 else 1
	local margin = math.min(40, len / 2) -- clear of the junctions
	local t = math.clamp(s.t * len + along, margin, len - margin)
	local cx, cz = a.x + dx * t, a.z + dz * t
	local hx, hz = dx * dir, dz * dir
	local lane = math.min(11, s.half * 0.5)
	-- left of heading (hx, hz) is (hz, -hx)
	return { x = cx + hz * lane, z = cz - hx * lane }, { x = hx, z = hz }
end

return RoadNetwork
