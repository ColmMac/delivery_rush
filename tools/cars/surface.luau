-- How high the top of a car is, measured from the meshes the game ships (assets/roblox/CarMeshes.rbxm). Used by roofs.luau and
-- by the tests. Heights are from the road, in the model's own space: x to the side, z towards the back.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local STEP, LEFT, FRONT = 0.1, -2, -10 -- studs between samples, and where they start
local ACROSS, ALONG = 41, 201

local VALUE = {}
for i, c in string.split("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", "") do
	VALUE[c:byte()] = i - 1
end
local function unbase64(text: string): string
	local out, n, bytes = buffer.create(#text // 4 * 3), 0, 0
	for i = 1, #text, 4 do
		local a, b, c, d = text:byte(i, i + 3)
		n = VALUE[a] * 262144 + VALUE[b] * 4096 + (VALUE[c] or 0) * 64 + (VALUE[d] or 0)
		buffer.writeu8(out, bytes, n // 65536)
		buffer.writeu8(out, bytes + 1, n // 256 % 256)
		buffer.writeu8(out, bytes + 2, n % 256)
		bytes += 3
	end
	return buffer.readstring(out, 0, bytes - (if text:sub(-2) == "==" then 2 elseif text:sub(-1) == "=" then 1 else 0))
end

local store
local Surface = {}

export type Surface = { [number]: number }

function Surface.names(): { string }
	store = store or roblox.deserializeModel(fs.readFile("assets/roblox/CarMeshes.rbxm"))[1]
	local names = {}
	for _, value in store:GetChildren() do
		if value.Name ~= "Wheels" then
			table.insert(names, value.Name)
		end
	end
	table.sort(names)
	return names
end

-- The highest point of the car over every spot of a grid
function Surface.read(id: string): Surface
	Surface.names()
	local data = buffer.fromstring(serde.decompress("zstd", unbase64(store:FindFirstChild(id).Value)))
	local top: Surface = {}
	local at = 4
	for _ = 1, buffer.readu32(data, 0) do
		at += 1 + buffer.readu8(data, at)
		local length = buffer.readu32(data, at)
		at += 4
		local vertices, triangles = buffer.readu32(data, at), buffer.readu32(data, at + 4)
		local X, Y, Z = table.create(vertices), table.create(vertices), table.create(vertices)
		for axis, list in { X, Y, Z } do
			local centre, size = buffer.readf32(data, at + 4 + axis * 4), buffer.readf32(data, at + 16 + axis * 4)
			for i = 0, vertices - 1 do
				list[i] = centre + (buffer.readu16(data, at + 32 + i * 6 + (axis - 1) * 2) / 65535 - 0.5) * size
			end
		end
		local f = at + 32 + vertices * 9
		for i = 0, triangles - 1 do
			local a, b, c = buffer.readu16(data, f + i * 6), buffer.readu16(data, f + i * 6 + 2), buffer.readu16(data, f + i * 6 + 4)
			local ax, bx, cx, az, bz, cz = X[a], X[b], X[c], Z[a], Z[b], Z[c]
			local flat = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
			if math.abs(flat) > 1e-9 then
				for row = math.max(0, math.ceil((math.min(az, bz, cz) - FRONT) / STEP)), math.min(ALONG - 1, (math.max(az, bz, cz) - FRONT) // STEP) do
					local z = FRONT + row * STEP
					for column = math.max(0, math.ceil((math.min(ax, bx, cx) - LEFT) / STEP)), math.min(ACROSS - 1, (math.max(ax, bx, cx) - LEFT) // STEP) do
						local x = LEFT + column * STEP
						local u = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / flat
						local v = ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / flat
						if u > -1e-6 and v > -1e-6 and u + v < 1 + 1e-6 then
							local spot = row * ACROSS + column
							top[spot] = math.max(top[spot] or -math.huge, u * Y[a] + v * Y[b] + (1 - u - v) * Y[c])
						end
					end
				end
			end
		end
		at += length
	end
	return top
end

-- Under a box with its middle at z: the highest spot, the lowest, and the average of them all. The lowest is -inf off the car
function Surface.under(top: Surface, z: number, width: number, long: number): (number, number, number)
	local highest, lowest, sum, count = -math.huge, math.huge, 0, 0
	for row = math.ceil((z - long / 2 - FRONT) / STEP - 1e-6), math.floor((z + long / 2 - FRONT) / STEP + 1e-6) do
		for column = math.ceil((-width / 2 - LEFT) / STEP - 1e-6), math.floor((width / 2 - LEFT) / STEP + 1e-6) do
			local y = top[row * ACROSS + column] or -math.huge
			highest, lowest, sum, count = math.max(highest, y), math.min(lowest, y), sum + y, count + 1
		end
	end
	return highest, lowest, sum / count
end

return Surface
