--!strict
-- The finished car models. The server fits each one's meshes shortly after it starts, so asking may yield.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VehicleTemplates = {}

function VehicleTemplates.isReady(id: string): boolean
	local folder = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Vehicles")
	local template = folder:FindFirstChild(id)
	return template ~= nil and template:GetAttribute("Ready") == true
end

function VehicleTemplates.clone(id: string): Model
	local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Vehicles"):WaitForChild(id)
	local deadline = os.clock() + 30
	while not template:GetAttribute("Ready") and os.clock() < deadline do
		task.wait()
	end
	return template:Clone() :: Model
end

return VehicleTemplates
