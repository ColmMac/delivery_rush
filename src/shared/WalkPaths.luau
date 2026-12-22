--!strict
-- Pavement loops for pedestrians, one round each block that has road on all four sides.
local CityData = require(script.Parent.CityData)

export type Loop = { x0: number, x1: number, z0: number, z1: number, length: number }

local WalkPaths = {}
local INSET = 7.4 -- studs from the kerb: past lamps and trees, short of the shop fronts
local L, H = CityData.Lines, CityData.HalfWidths

local exists: { [string]: boolean } = {}
for _, e in CityData.Edges do
	exists[`{e[1]}-{e[2]}`] = true
end
local function node(c: number, r: number): number
	return (r - 1) * 7 + c
end

WalkPaths.Loops = {} :: { Loop }
for r = 1, 6 do
	for c = 1, 6 do
		if
			exists[`{node(c, r)}-{node(c + 1, r)}`]
			and exists[`{node(c, r + 1)}-{node(c + 1, r + 1)}`]
			and exists[`{node(c, r)}-{node(c, r + 1)}`]
			and exists[`{node(c + 1, r)}-{node(c + 1, r + 1)}`]
		then
			local x0, x1 = L[c] + H[c] + INSET, L[c + 1] - H[c + 1] - INSET
			local z0, z1 = L[r] + H[r] + INSET, L[r + 1] - H[r + 1] - INSET
			table.insert(WalkPaths.Loops, { x0 = x0, x1 = x1, z0 = z0, z1 = z1, length = 2 * (x1 - x0 + z1 - z0) })
		end
	end
end

-- Position and heading `s` studs round the loop, and the direction pointing into the block
function WalkPaths.at(loop: Loop, s: number): (number, number, number, number, number)
	s %= loop.length
	local w, h = loop.x1 - loop.x0, loop.z1 - loop.z0
	if s < w then
		return loop.x0 + s, loop.z0, -math.pi / 2, 0, 1
	elseif s < w + h then
		return loop.x1, loop.z0 + s - w, math.pi, -1, 0
	elseif s < 2 * w + h then
		return loop.x1 - (s - w - h), loop.z1, math.pi / 2, 0, -1
	end
	return loop.x0, loop.z1 - (s - 2 * w - h), 0, 1, 0
end

return WalkPaths
