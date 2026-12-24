--!strict
--[[
	What a player is busy with: raiders, a breakdown or a next minute delivery. Only one of them goes on at a time, and
	DeliveryService decides when the next one comes round. Also who is hanging in the beam of a saucer.
]]
local Moments = {}
local busy: { [Player]: string } = {}
local heldUntil: { [Player]: number } = {}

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

function Moments.removePlayer(player: Player)
	busy[player], heldUntil[player] = nil, nil
end

return Moments
