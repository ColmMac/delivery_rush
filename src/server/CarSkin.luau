--!strict
--[[
	Works out which part of a wrap (tools/wraps) goes where on a car's bodywork, whatever its shape.

	Every wrap is one 1024 x 512 picture: the sides in rows 0-223, the top in 224-415 from the middle of the car out to
	its edge, and nose and tail side by side in 416-511. The two halves of a car share the same pixels, so a triangle
	that crosses the middle is cut in two there.
]]
export type Triangle = { number } -- three places in the lists of positions and normals

local CarSkin = {}

local HEIGHT = 512
local SIDE, TOP, ENDS = { 0, 224 }, { 224, 416 }, { 416, 512 }
local FLAT = 0.6 -- how far a face has to look up before it counts as the top

local function rows(band: { number }, t: number): number -- half a pixel in from the edge, so the next band never shows
	return (band[1] + 0.5 + math.clamp(t, 0, 1) * (band[2] - band[1] - 1)) / HEIGHT
end

-- Cuts triangles along x = 0. Adds the new corners to `positions` and `normals`.
local function halve(positions: { Vector3 }, normals: { Vector3 }, triangles: { Triangle }): { Triangle }
	local out = {}
	local cuts: { [number]: number } = {} -- corners already made, so neighbours share them
	local count = #positions
	local function cut(a: number, b: number): number
		local key = math.min(a, b) * 100000 + math.max(a, b)
		if not cuts[key] then
			local p, q = positions[a], positions[b]
			local t = p.X / (p.X - q.X)
			local at = p:Lerp(q, t)
			table.insert(positions, Vector3.new(0, at.Y, at.Z))
			table.insert(normals, normals[a]:Lerp(normals[b], t).Unit)
			count += 1
			cuts[key] = count
		end
		return cuts[key]
	end
	for _, triangle in triangles do
		local x = { positions[triangle[1]].X, positions[triangle[2]].X, positions[triangle[3]].X }
		if math.min(x[1], x[2], x[3]) > -0.01 or math.max(x[1], x[2], x[3]) < 0.01 then
			table.insert(out, triangle)
			continue
		end
		-- walk round the triangle, collecting what lies on each side of the middle
		local left, right = {}, {}
		for i = 1, 3 do
			local a, b = triangle[i], triangle[i % 3 + 1]
			local xa, xb = positions[a].X, positions[b].X
			if xa <= 0 then
				table.insert(left, a)
			end
			if xa >= 0 then
				table.insert(right, a)
			end
			if (xa < 0 and xb > 0) or (xa > 0 and xb < 0) then
				local middle = cut(a, b)
				table.insert(left, middle)
				table.insert(right, middle)
			end
		end
		for _, piece in { left, right } do
			for i = 2, #piece - 1 do
				table.insert(out, { piece[1], piece[i], piece[i + 1] })
			end
		end
	end
	return out
end

-- Returns the triangles to use, the picture coordinates, and for each triangle its three places in that list.
-- The mesh is centred on the origin and `size` big, nose towards -Z.
function CarSkin.lay(positions: { Vector3 }, normals: { Vector3 }, triangles: { Triangle }, size: Vector3): ({ Triangle }, { Vector2 }, { Triangle })
	local faces = halve(positions, normals, triangles)
	local uvs: { Vector2 }, corners: { Triangle } = {}, table.create(#faces)
	local known: { [number]: number } = {}
	local count = 0
	for i, face in faces do
		local a, b, c = positions[face[1]], positions[face[2]], positions[face[3]]
		local across = (b - a):Cross(c - a)
		local n = if across.Magnitude > 1e-9 then across.Unit else Vector3.yAxis
		local band = if math.abs(n.Y) > FLAT then 1 elseif math.abs(n.X) >= math.abs(n.Z) then 2 elseif n.Z < 0 then 3 else 4
		local corner = table.create(3)
		for k = 1, 3 do
			local key = face[k] * 4 + band - 1
			if not known[key] then
				local p = positions[face[k]]
				local along, out, down = p.Z / size.Z + 0.5, math.abs(p.X) / size.X * 2, 0.5 - p.Y / size.Y
				local uv
				if band == 1 then
					uv = Vector2.new(along, rows(TOP, out))
				elseif band == 2 then
					uv = Vector2.new(along, rows(SIDE, down))
				else
					uv = Vector2.new((if band == 3 then 0 else 0.5) + math.clamp(out, 0.004, 0.996) * 0.5, rows(ENDS, down))
				end
				table.insert(uvs, uv)
				count += 1
				known[key] = count
			end
			corner[k] = known[key]
		end
		corners[i] = corner
	end
	return faces, uvs, corners
end

return CarSkin
