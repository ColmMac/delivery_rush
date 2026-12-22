--!strict
-- Supply crates on the road during a CrateDrop event (visual only; the server decides who collects).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Store = require(script.Parent.Parent.Store)

local Crates = {}
local shown: { [number]: { model: Model, x: number, z: number } } = {}

function Crates.start()
	Store.on("TownEvent", function(event)
		local live = {}
		for _, crate in event and event.crates or {} do
			live[crate.id] = crate
			if not shown[crate.id] then
				local model = ReplicatedStorage:WaitForChild("Assets").Props.DeliveryBox:Clone() :: Model
				model:ScaleTo(1.7)
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") then
						part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
					end
				end
				local glow = Instance.new("Highlight")
				glow.FillTransparency = 0.7
				glow.FillColor = Color3.fromRGB(247, 201, 72)
				glow.OutlineColor = Color3.fromRGB(247, 201, 72)
				glow.Parent = model
				model.Parent = Workspace
				shown[crate.id] = { model = model, x = crate.x, z = crate.z }
			end
		end
		for id, crate in shown do
			if not live[id] then
				crate.model:Destroy()
				shown[id] = nil
			end
		end
	end)
	RunService.PreRender:Connect(function()
		local t = os.clock()
		for _, crate in shown do
			crate.model:PivotTo(CFrame.new(crate.x, 1.6 + math.sin(t * 2) * 0.5, crate.z) * CFrame.Angles(0, t * 1.4, 0))
		end
	end)
end

return Crates
