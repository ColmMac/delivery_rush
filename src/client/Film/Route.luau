--!strict
-- The road the car follows in film mode, with its corners rounded off, as closely spaced points.
local Route = {}

export type Corner = { x: number, z: number, radius: number, drift: boolean? }
export type Zone = { from: number, to: number, middle: number, drift: boolean, radius: number, turn: number }
-- where a corner is along the way. turn: 1 to the right, -1 to the left
export type Path = { x: { number }, z: { number }, length: number, corners: { [number]: Zone } }

Route.Step = 2 -- studs from one point to the next

function Route.build(corners: { Corner }): Path
	local rough: { { number } } = {}
	local spans: { [number]: { number } } = {}
	local walked = 0
	local function add(x: number, z: number)
		local last = rough[#rough]
		if last then
			local d = math.sqrt((x - last[1]) ^ 2 + (z - last[2]) ^ 2)
			if d < 0.01 then
				return
			end
			walked += d
		end
		table.insert(rough, { x, z, walked })
	end
	for i, c in corners do
		local a, b = corners[i - 1], corners[i + 1]
		if not a or not b or c.radius <= 0 then
			add(c.x, c.z)
			continue
		end
		local ax, az, bx, bz = a.x - c.x, a.z - c.z, b.x - c.x, b.z - c.z
		local la, lb = math.sqrt(ax * ax + az * az), math.sqrt(bx * bx + bz * bz)
		ax, az, bx, bz = ax / la, az / la, bx / lb, bz / lb
		local half = math.acos(math.clamp(ax * bx + az * bz, -1, 1)) / 2 -- of the angle between the two roads
		if half > 1.55 then
			add(c.x, c.z)
			continue
		end
		local cut = math.min(c.radius / math.tan(half), la * 0.45, lb * 0.45)
		local radius = cut * math.tan(half)
		local mx, mz = ax + bx, az + bz
		local ml = math.sqrt(mx * mx + mz * mz)
		local away = radius / math.sin(half)
		local ox, oz = c.x + mx / ml * away, c.z + mz / ml * away
		local from = math.atan2(c.z + az * cut - oz, c.x + ax * cut - ox)
		local sweep = (math.atan2(c.z + bz * cut - oz, c.x + bx * cut - ox) - from + math.pi) % (2 * math.pi) - math.pi
		add(c.x + ax * cut, c.z + az * cut)
		local start = walked
		for k = 1, 16 do
			local angle = from + sweep * k / 16
			add(ox + math.cos(angle) * radius, oz + math.sin(angle) * radius)
		end
		spans[i] = { start, walked, radius, math.sign(sweep) }
	end
	local path: Path = { x = {}, z = {}, length = walked, corners = {} }
	local k = 1
	for s = 0, walked, Route.Step do
		while k < #rough - 1 and rough[k + 1][3] < s do
			k += 1
		end
		local p, q = rough[k], rough[k + 1]
		local t = math.clamp((s - p[3]) / (q[3] - p[3]), 0, 1)
		table.insert(path.x, p[1] + (q[1] - p[1]) * t)
		table.insert(path.z, p[2] + (q[2] - p[2]) * t)
	end
	for i, span in spans do
		path.corners[i] = { from = span[1], to = span[2], middle = (span[1] + span[2]) / 2, drift = corners[i].drift == true, radius = span[3], turn = span[4] }
	end
	return path
end

-- Position, and the way the road goes there, `s` studs along
function Route.at(path: Path, s: number): (Vector3, Vector3)
	local n = #path.x
	local f = math.clamp(s / Route.Step, 0, n - 1.001)
	local i = math.floor(f)
	local t = f - i
	local a = Vector3.new(path.x[i + 1], 0, path.z[i + 1])
	local b = Vector3.new(path.x[i + 2], 0, path.z[i + 2])
	return a + (b - a) * t, (b - a).Unit
end

-- How far along somebody at (x, z) is, looking only near `last`, and how far to the right of the line
function Route.near(path: Path, x: number, z: number, last: number, back: number?, ahead: number?): (number, number)
	local best, found = math.huge, last
	for s = math.max(0, last - (back or 30)), math.min(path.length, last + (ahead or 60)), Route.Step do
		local i = math.floor(s / Route.Step) + 1
		local px, pz = path.x[i], path.z[i]
		if px then
			local d = (px - x) ^ 2 + (pz - z) ^ 2
			if d < best then
				best, found = d, (i - 1) * Route.Step
			end
		end
	end
	local p, way = Route.at(path, found)
	local dx, dz = x - p.X, z - p.Z
	return found + dx * way.X + dz * way.Z, dz * way.X - dx * way.Z
end

return Route
