--!strict
-- Thin wrapper over the remotes: every client request is rate limited and error-contained.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StateEvent = Remotes:WaitForChild("State") :: RemoteEvent

local Network = {}
local lastCall: { [Player]: { [string]: number } } = {}

-- handler(player, ...) -> ok: boolean, message: string?
function Network.handle(name: string, cooldown: number, handler: (Player, ...any) -> (boolean, any?))
	local remote = Remotes:WaitForChild(name) :: RemoteFunction
	remote.OnServerInvoke = function(player: Player, ...: any)
		local calls = lastCall[player]
		if not calls then
			calls = {}
			lastCall[player] = calls
		end
		local now = os.clock()
		if calls[name] and now - calls[name] < cooldown then
			return false, "Slow down a moment"
		end
		calls[name] = now
		local success, ok, message = pcall(handler, player, ...)
		if not success then
			warn(`[Network] {name} failed for {player.Name}: {ok}`)
			return false, "Something went wrong"
		end
		return ok, message
	end
end

function Network.send(player: Player, topic: string, payload: any)
	if player.Parent then
		StateEvent:FireClient(player, topic, payload)
	end
end

function Network.forget(player: Player)
	lastCall[player] = nil
end

return Network
