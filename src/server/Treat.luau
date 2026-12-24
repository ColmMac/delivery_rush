--!strict
-- "Treat the Town": 2x delivery cash for everybody in the server, for as long as somebody has paid for it.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Network = require(script.Parent.Network)

local Treat = {}
local endsAt, by = 0, ""

function Treat.active(): boolean
	return Workspace:GetServerTimeNow() < endsAt
end

function Treat.push(player: Player)
	Network.send(player, "Treat", { endsAt = endsAt, by = by })
end

-- One bought during another goes on the end of it
function Treat.add(minutes: number, name: string)
	endsAt = math.max(endsAt, Workspace:GetServerTimeNow()) + minutes * 60
	by = name
	for _, player in Players:GetPlayers() do
		Treat.push(player)
		Network.send(player, "Notice", {
			icon = "heart",
			title = `{name} is treating the town!`,
			body = `2x delivery cash for everybody for {minutes} minutes`,
			tone = "good",
			sound = "Event",
		})
	end
end

return Treat
