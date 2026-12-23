--!strict
-- Interactive bits of the town: the dealership prompt.
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CityData = require(Shared.CityData)
local Analytics = require(script.Parent.Analytics)
local Network = require(script.Parent.Network)

local WorldService = {}

function WorldService.start()
	local dealer = CityData.Points.dealer
	-- reachable from the driver's seat at the kerb and on foot from the forecourt
	for i, offset in { Vector3.new(0, 3, 0), Vector3.new(0, 3, -34) } do
		local anchor = Instance.new("Part")
		anchor.Name = `DealershipPrompt{i}`
		anchor.Size = Vector3.one
		anchor.Transparency = 1
		anchor.Anchored = true
		anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = false, false, false
		anchor.Position = Vector3.new(dealer.x, 0, dealer.z) + offset
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Browse vehicles"
		prompt.ObjectText = "Rush Motors"
		prompt.MaxActivationDistance = if i == 1 then 20 else 24
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.B
		prompt.GamepadKeyCode = Enum.KeyCode.DPadUp
		prompt.Parent = anchor
		prompt.Triggered:Connect(function(player)
			Network.send(player, "OpenDealership", true)
			Analytics.showroomOpened(player)
		end)
		anchor.Parent = Workspace
	end
end

return WorldService
