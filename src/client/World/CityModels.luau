--!strict
-- Finds town models by asset name, including ones that arrive after this script starts.
local Workspace = game:GetService("Workspace")

local CityModels = {}

-- Calls back once for each matching model. Watchers stay connected for the whole session.
function CityModels.each(asset: string, callback: (Model) -> ())
	local function visit(model: Instance)
		if model:IsA("Model") and model:GetAttribute("Asset") == asset then
			callback(model)
		end
	end
	local function group(folder: Instance)
		if folder.Name == "Ground" then
			return
		end
		folder.ChildAdded:Connect(visit)
		for _, model in folder:GetChildren() do
			visit(model)
		end
	end
	task.spawn(function()
		local city = Workspace:WaitForChild("City")
		city.ChildAdded:Connect(group)
		for _, folder in city:GetChildren() do
			group(folder)
		end
	end)
end

return CityModels
