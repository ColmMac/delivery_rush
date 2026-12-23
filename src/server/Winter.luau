--!strict
--[[
	Winter dressing: snow on the roofs, wreaths, strings of lights and the big tree on the square.

	It is built into the town as parts named "Winter" and "WinterGlow". Outside the season they are taken away when the
	server starts. The rest of the game reads the Workspace attribute "Winter" (frosted trees, falling snow).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").GameConfig)

local Winter = {}

local MONTHS = { [12] = true, [1] = true, [2] = true }

function Winter.on(): boolean
	local choice = GameConfig.Winter
	return choice == "On" or (choice == "Auto" and MONTHS[os.date("!*t").month] == true)
end

function Winter.start()
	local on = Winter.on()
	Workspace:SetAttribute("Winter", on)
	local city = Workspace:FindFirstChild("City")
	if on or not city then
		return
	end
	for _, item in city:GetDescendants() do
		if item:IsA("BasePart") and (item.Name == "Winter" or item.Name == "WinterGlow") then
			item:Destroy()
		end
	end
end

return Winter
