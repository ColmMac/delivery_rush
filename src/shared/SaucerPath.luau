--!strict
-- Where a saucer of an invasion is: up and down one lane of a road, by the server's clock. The server and every player
-- work it out for themselves, so nothing has to be sent while it moves.
export type Saucer = {
	id: number,
	map: string,
	y: number, -- the road
	ax: number, -- from here...
	az: number,
	bx: number, -- ...to here and back
	bz: number,
	phase: number,
}

local SaucerPath = {}
local PACE = 0.13 -- radians a second: a walking pace on the longest stretch

function SaucerPath.at(s: Saucer, now: number): (number, number)
	local t = (math.sin(now * PACE + s.phase) + 1) / 2
	return s.ax + (s.bx - s.ax) * t, s.az + (s.bz - s.az) * t
end

return SaucerPath
