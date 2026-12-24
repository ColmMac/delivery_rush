--!strict
local GameConfig = require(script.Parent.GameConfig)
local P = GameConfig.Progression

local Progression = {}

function Progression.needed(level: number): number
	return P.BaseXP + P.StepXP * (level - 1) + P.CurveXP * (level - 1) ^ 2
end

-- total xp -> level, xp into that level, xp needed for the next one
function Progression.fromXP(xp: number): (number, number, number)
	local level, left = 1, math.max(0, xp)
	while level < P.MaxLevel and left >= Progression.needed(level) do
		left -= Progression.needed(level)
		level += 1
	end
	return level, left, Progression.needed(level)
end

-- All the XP it takes to reach the top level; what comes after counts towards courier stars
Progression.TopXP = 0
for level = 1, P.MaxLevel - 1 do
	Progression.TopXP += Progression.needed(level)
end

return Progression
