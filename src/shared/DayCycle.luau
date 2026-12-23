--!strict
-- Time of day as a pure function of server time, so everybody sees the same sky.
local DayCycle = {}

DayCycle.Length = 1200 -- seconds; about two thirds is daylight
-- seconds into the cycle -> clock hour (hours past midnight continue above 24)
local KEYS = { { 0, 8.5 }, { 760, 17 }, { 900, 19.2 }, { 1080, 28.6 }, { 1200, 32.5 } }

function DayCycle.hour(t: number): number
	local at = t % DayCycle.Length
	for i = 1, #KEYS - 1 do
		local a, b = KEYS[i], KEYS[i + 1]
		if at <= b[1] then
			return (a[2] + (b[2] - a[2]) * (at - a[1]) / (b[1] - a[1])) % 24
		end
	end
	return 8.5
end

-- clock hour -> seconds into the cycle, the other way round
function DayCycle.secondsAt(hour: number): number
	local h = if hour < KEYS[1][2] then hour + 24 else hour
	for i = 1, #KEYS - 1 do
		local a, b = KEYS[i], KEYS[i + 1]
		if h <= b[2] then
			return a[1] + (b[1] - a[1]) * (h - a[2]) / (b[2] - a[2])
		end
	end
	return 0
end

-- 0 in full daylight, 1 at night, easing through dusk and dawn
function DayCycle.darkness(hour: number): number
	if hour > 12 then
		return math.clamp((hour - 17.4) / 1.4, 0, 1)
	end
	return math.clamp((6.8 - hour) / 1.4, 0, 1)
end

return DayCycle
