--!strict
-- City Sprint: one checkpoint route a week, the same for everyone. Medal times follow the car you bring.
local CityData = require(script.Parent.CityData)
local RoadNetwork = require(script.Parent.RoadNetwork)

export type Course = { points: { RoadNetwork.Point }, length: number }

local SprintConfig = {
	MinLevel = 3,
	Checkpoints = 9, -- including the start line and the finish
	Radius = 26,
	LegMin = 380,
	LegMax = 900,
	-- pace is the share of top speed to average over the whole route, corners included
	Medals = {
		{ name = "Bronze", icon = "🥉", pace = 0.4, cash = 300, xp = 40 },
		{ name = "Silver", icon = "🥈", pace = 0.5, cash = 600, xp = 80 },
		{ name = "Gold", icon = "🥇", pace = 0.6, cash = 1200, xp = 140 },
	},
}

function SprintConfig.week(): number
	return os.time() // 86400 // 7 -- the same week the quests use
end

local cached: { [number]: Course } = {}
function SprintConfig.course(week: number): Course
	if cached[week] then
		return cached[week]
	end
	-- a small generator of our own, so server and clients always agree
	local seed = (week * 7919 + 104729) % 2147483647
	local function roll(n: number): number
		seed = seed * 48271 % 2147483647
		return seed // 7 % n + 1
	end
	local hq = CityData.Points.hq
	local start = RoadNetwork.snap(hq.x, hq.z)
	local points: { RoadNetwork.Point } = { { x = start.x, z = start.z } }
	local used: { [number]: boolean } = {}
	local length = 0
	while #points < SprintConfig.Checkpoints do
		local from = points[#points]
		local options = {}
		for i, node in CityData.Nodes do
			if not used[i] then
				local d = RoadNetwork.distance(from.x, from.z, node.x, node.z)
				if d >= SprintConfig.LegMin and d <= SprintConfig.LegMax then
					table.insert(options, { i, d })
				end
			end
		end
		local pick = options[roll(#options)]
		local node = CityData.Nodes[pick[1]]
		used[pick[1]] = true
		length += pick[2]
		table.insert(points, { x = node.x, z = node.z })
	end
	cached[week] = { points = points, length = length }
	return cached[week]
end

-- Seconds allowed for a medal in a car with this top speed
function SprintConfig.goal(week: number, medal: number, topSpeed: number): number
	return math.floor(SprintConfig.course(week).length / (topSpeed * SprintConfig.Medals[medal].pace))
end

-- 0 when too slow for any medal
function SprintConfig.medalFor(week: number, seconds: number, topSpeed: number): number
	for medal = #SprintConfig.Medals, 1, -1 do
		if seconds <= SprintConfig.goal(week, medal, topSpeed) then
			return medal
		end
	end
	return 0
end

return SprintConfig
