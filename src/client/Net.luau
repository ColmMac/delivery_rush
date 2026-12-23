--!strict
-- Client side of the remotes. `call` never throws and always returns ok, message.
local Remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")

local Net = {}

function Net.call(name: string, ...: any): (boolean, any?)
	local remote = Remotes:WaitForChild(name) :: RemoteFunction
	local args = table.pack(...)
	local success, ok, message = pcall(function()
		return remote:InvokeServer(table.unpack(args, 1, args.n))
	end)
	if not success then
		return false, "Connection problem"
	end
	return ok, message
end

function Net.listen(callback: (string, any) -> ())
	(Remotes:WaitForChild("State") :: RemoteEvent).OnClientEvent:Connect(callback)
end

return Net
