--!strict
--[[
	What a player is busy with: raiders, a breakdown or a next minute delivery. Only one of them goes on at a time, and
	DeliveryService decides when the next one comes round. Also who is hanging in the beam of a saucer, and who is in a
	race: everything else a player was doing waits until it is over.
]]
local Moments = {}
local busy: { [Player]: string } = {}
local heldUntil: { [Player]: number } = {}
local racers: { [Player]: boolean } = {}

function Moments.begin(player: Player, kind: string)
	busy[player] = kind
end

-- Only the kind that is going on can end it, so a late "over" from one thing never ends another
function Moments.finish(player: Player, kind: string)
	if busy[player] == kind then
		busy[player] = nil
	end
end

function Moments.current(player: Player): string?
	return busy[player]
end

-- In a beam nobody is shot at and nothing breaks
function Moments.hold(player: Player, untilTime: number)
	heldUntil[player] = untilTime
end

function Moments.held(player: Player): boolean
	return workspace:GetServerTimeNow() < (heldUntil[player] or 0)
end

-- From being taken to the grid until being taken back (RaceService)
function Moments.race(player: Player, on: boolean)
	racers[player] = if on then true else nil
end

function Moments.racing(player: Player): boolean
	return racers[player] == true
end

function Moments.removePlayer(player: Player)
	busy[player], heldUntil[player], racers[player] = nil, nil, nil
end

return Moments
