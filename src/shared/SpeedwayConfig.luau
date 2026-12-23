--!strict
--[[
	Time trials at the speedway: one lap from the start line, through every checkpoint and back to the line.
	Medal times follow the car you bring, so a small car can win gold too. Medals pay once a week.
]]
local CityData = require(script.Parent.CityData)

export type Gate = { x: number, z: number, dx: number, dz: number } -- dx, dz: unit direction of travel

local SpeedwayConfig = {
	Checkpoints = 12, -- between leaving the line and crossing it again
	Radius = 32, -- the track is 23 studs either side of its middle
	NearStart = 90, -- how close to the line the trial can be started from
	-- pace is the share of top speed to average over the whole lap, corners included
	Medals = {
		{ name = "Bronze", pace = 0.46, cash = 300, xp = 40 },
		{ name = "Silver", pace = 0.58, cash = 600, xp = 80 },
		{ name = "Gold", pace = 0.7, cash = 1200, xp = 140 },
	},
}

function SpeedwayConfig.week(): number
	return os.time() // 86400 // 7 -- the same week the quests use
end

-- The lap, starting and ending on the line
local gates: { Gate } = {}
do
	local track = CityData.Track
	local points = track.points
	local count = #points
	-- walk the loop from the point just after the start line
	local first, best = 1, math.huge
	for i, p in points do
		local q = points[i % count + 1]
		local dx, dz = q.x - p.x, q.z - p.z
		local t = math.clamp(((track.start.x - p.x) * dx + (track.start.z - p.z) * dz) / math.max(dx * dx + dz * dz, 1), 0, 1)
		local gap = (p.x + dx * t - track.start.x) ^ 2 + (p.z + dz * t - track.start.z) ^ 2
		if gap < best then
			first, best = i, gap
		end
	end
	local walk = { track.start }
	for i = 1, count do
		table.insert(walk, points[(first + i - 1) % count + 1])
	end
	table.insert(walk, track.start)
	local length = 0
	for i = 1, #walk - 1 do
		length += math.sqrt((walk[i + 1].x - walk[i].x) ^ 2 + (walk[i + 1].z - walk[i].z) ^ 2)
	end
	SpeedwayConfig.Length = length
	local legs = SpeedwayConfig.Checkpoints + 1
	local at, wanted = 0, 0
	for i = 1, #walk - 1 do
		local a, b = walk[i], walk[i + 1]
		local d = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
		while d > 0 and wanted <= at + d + 1e-6 and #gates <= legs do
			local t = (wanted - at) / d
			table.insert(gates, { x = a.x + (b.x - a.x) * t, z = a.z + (b.z - a.z) * t, dx = (b.x - a.x) / d, dz = (b.z - a.z) / d })
			wanted += length / legs - 1e-9
		end
		at += d
	end
end
SpeedwayConfig.Gates = gates

-- Seconds allowed for a medal in a car with this top speed
function SpeedwayConfig.goal(medal: number, topSpeed: number): number
	return math.ceil(SpeedwayConfig.Length / (topSpeed * SpeedwayConfig.Medals[medal].pace))
end

-- 0 when too slow for any medal
function SpeedwayConfig.medalFor(seconds: number, topSpeed: number): number
	for medal = #SpeedwayConfig.Medals, 1, -1 do
		if seconds <= SpeedwayConfig.goal(medal, topSpeed) then
			return medal
		end
	end
	return 0
end

return SpeedwayConfig
