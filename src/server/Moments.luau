--!strict
--[[
	What a player is busy with: raiders, a breakdown or a next minute delivery. Only one of them goes on at a time, and
	the saucers leave a busy player alone. DeliveryService decides when the next one comes round.
]]
local Moments = {}
local busy: { [Player]: string } = {}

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

function Moments.removePlayer(player: Player)
	busy[player] = nil
end

return Moments
