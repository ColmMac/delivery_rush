--!strict
--[[
	Gives the garage's models (engines, tyres, spoilers, hats...) their smooth meshes when the server starts, the
	same way CarMeshes does for the cars. ReplicatedStorage.Assets.Parts gets an attribute per group, "Kits" and
	"Tuning", once that group is finished. A mesh that cannot be made is left out rather than shown as a block.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeshStore = require(script.Parent.MeshStore)

local PartMeshes = {}
local FOLDER = "PartMeshes"

function PartMeshes.start()
	local assets = (ReplicatedStorage:WaitForChild("Assets") :: any).Parts :: Folder
	local groups: { [string]: { BasePart } } = { Kits = {}, Tuning = {} }
	for _, item in assets:GetDescendants() do
		local key = item:GetAttribute("Mesh")
		if type(key) == "string" and item:IsA("BasePart") then
			MeshStore.want(key, FOLDER)
			table.insert(groups[key:split("/")[1]], item)
		end
	end
	for name, parts in groups do
		task.spawn(function()
			MeshStore.load(name)
			for _, part in parts do
				local source = MeshStore.get(part:GetAttribute("Mesh") :: string)
				if source then
					MeshStore.replace(part, source:Clone())
				else
					part:Destroy()
				end
			end
			assets:SetAttribute(name, true)
			local problem = MeshStore.problem(FOLDER)
			if problem then
				warn(`[PartMeshes] Some garage models are missing. In a published game, turn on "Allow Mesh / Image APIs". ({problem})`)
			end
		end)
	end
end

return PartMeshes
