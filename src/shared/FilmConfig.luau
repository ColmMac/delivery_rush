--!strict
--[[
	The chase trailer (Studio only, see client/Film): the song, the shot list and the road the car drives by itself.
	Everything is in seconds from the first cut, read from the song's own playback position.

	The song measures 90 beats a minute: a bar is 2.667 seconds and its drums hit on every half bar. They start straight
	away and stay level, so there is no quiet part before a drop. The loudest hit of all is at 18.873 seconds; it is used
	as the drop, four bars in.
]]
export type Shot = { name: string, at: number, view: number } -- at: in half bars. view: 1 the first time, 2 from another angle
export type Corner = { x: number, z: number, radius: number, drift: boolean? }

local HALF = 4 / 3 -- half a bar

local FilmConfig = {
	Song = 1845015046, -- "Run For Your Life (15s)", APM Music
	SongStart = 8.206,
	SongVolume = 0.8,
	WorldVolume = 0.55, -- engines and tyres, against how loud they normally are
	HalfBar = HALF,
	Countdown = 3,
	Drop = 8 * HALF,
	Length = 20 * HALF, -- 26.667 seconds
	Hold = 1.6, -- the last picture stays this much longer, while the song fades

	Shots = {
		{ name = "HighStreet", at = 0, view = 1 },
		{ name = "Wheel", at = 3, view = 1 },
		{ name = "LookBack", at = 6, view = 1 },
		{ name = "LowFront", at = 8, view = 1 }, -- the drop
		{ name = "Alongside", at = 10, view = 1 },
		{ name = "Roadside", at = 11, view = 1 },
		{ name = "Drift", at = 12, view = 1 },
		{ name = "LowFront", at = 14, view = 2 },
		{ name = "Alongside", at = 15, view = 2 },
		{ name = "Roadside", at = 16, view = 2 },
		{ name = "Drift", at = 17, view = 2 },
		{ name = "Rise", at = 18, view = 1 },
	} :: { Shot },

	-- A little left of the middle of the road, clear of the cars coming the other way.
	-- North up Main Street past the Dispatch HQ, right at the square and along the shopfronts, round the block, and across the high street again
	Route = {
		{ x = -34, z = 600, radius = 0 },
		{ x = -4, z = 480, radius = 300 },
		{ x = -4, z = -7, radius = 44, drift = true },
		{ x = 486, z = -6, radius = 44, drift = true },
		{ x = 473, z = 130, radius = 300 },
		{ x = 431, z = 254, radius = 40, drift = true },
		{ x = 368, z = 245, radius = 300 },
		{ x = 234, z = 244, radius = 42, drift = true },
		{ x = 234, z = -240, radius = 0 },
	} :: { Corner },
	-- When the car should reach a corner (its number in Route): it speeds up or eases off to be there in time
	Marks = { { corner = 3, at = 10.1 }, { corner = 4, at = 16.9 }, { corner = 8, at = 23.2 } },
	Nitro = { { 8 * HALF, 8 * HALF + 1.7 }, { 24.2, 28 } },
	Quiet = { x = 431, z = 254, radius = 75 }, -- no traffic here: the raiders need the whole corner
	RaidersBehind = { 120, 138 }, -- studs along the road behind the car that they start from
}

return FilmConfig
