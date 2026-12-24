--!strict
-- Studio only: lets a test command (see the server's DevTools) be typed with the command bar set to Client too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DevCommands = {}

function DevCommands.start()
	if not RunService:IsStudio() then
		return
	end
	Workspace:GetAttributeChangedSignal("Dev"):Connect(function()
		local text = Workspace:GetAttribute("Dev")
		if type(text) ~= "string" then
			return
		end
		-- The server clears its own commands at once, so one that stays was typed on this side
		task.wait(0.5)
		if Workspace:GetAttribute("Dev") == text then
			Workspace:SetAttribute("Dev", nil)
			local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DevCommand") :: RemoteEvent
			remote:FireServer(text)
		end
	end)
end

return DevCommands
