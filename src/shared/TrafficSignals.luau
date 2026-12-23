--!strict
-- Traffic light timing. A pure function of server time, so lights and cars agree on every client.
local TrafficSignals = {}

TrafficSignals.Period = 24
local GREEN, AMBER, HALF = 9, 11, 12 -- seconds into each direction's half of the cycle

export type Light = "Green" | "Amber" | "Red"

-- axis is the direction of travel: "NS" goes first, "EW" half a cycle later
function TrafficSignals.state(axis: string, t: number): Light
	local phase = (t + (if axis == "EW" then HALF else 0)) % TrafficSignals.Period
	return if phase < GREEN then "Green" elseif phase < AMBER then "Amber" else "Red"
end

-- Seconds since this direction last turned green
function TrafficSignals.sinceGreen(axis: string, t: number): number
	return (t + (if axis == "EW" then HALF else 0)) % TrafficSignals.Period
end

return TrafficSignals
