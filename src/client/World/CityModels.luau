--!strict
-- Finds town models by asset name, including ones that arrive after this script starts.
local Workspace = game:GetService("Workspace")

local CityModels = {}

-- Calls back for each matching model. With `once`, a model that streams out and back in is not repeated.
function CityModels.each(asset: string, callback: (Model) -> (), once: boolean?)
	local seen: { [string]: boolean } = {}
	local watched: { [Instance]: boolean } = {} -- a group that streams out comes back as the same object
	local function visit(model: Instance)
		if model:IsA("Model") and model:GetAttribute("Asset") == asset then
			local key = tostring(model:GetAttribute("Base"))
			if not once or not seen[key] then
				seen[key] = true
				callback(model)
			end
		end
	end
	local function group(folder: Instance)
		if folder.Name == "Ground" then
			return
		end
		if not watched[folder] then
			watched[folder] = true
			folder.ChildAdded:Connect(visit)
		end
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
