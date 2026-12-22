--!strict
-- Vehicle thumbnails rendered live from the real models.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PaintConfig = require(Shared.PaintConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)
local Kit = require(script.Parent.Kit)

local Preview = {}
local RunService = game:GetService("RunService")

function Preview.create(parent: Instance, id: string, paint: number?, props: { [string]: any }, spin: boolean?): ViewportFrame
	local g = VehicleGeometry[id]
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local distance = g.length * 1.75 + g.cargo[2] * 0.7
	local eye, aim = Vector3.new(-0.62, 0.38, -0.78).Unit * distance + Vector3.new(0, 2.2, 0), Vector3.new(0, g.cargo[2] * 0.45, 0)
	camera.CFrame = CFrame.lookAt(eye, aim)
	props.BackgroundTransparency = 1
	props.Ambient = Color3.fromRGB(170, 175, 190)
	props.LightColor = Color3.fromRGB(255, 248, 235)
	props.LightDirection = Vector3.new(0.5, -1, 0.7)
	props.CurrentCamera = camera
	props.Parent = parent
	local frame = Kit.new("ViewportFrame", props) :: ViewportFrame
	camera.Parent = frame
	local model = ReplicatedStorage:WaitForChild("Assets").Vehicles:FindFirstChild(id):Clone() :: Model
	local color = PaintConfig[paint or 0]
	if color then
		for _, part in (model:FindFirstChild("Body") :: Instance):GetChildren() do
			if part:GetAttribute("Paint") then
				(part :: BasePart).Color = color.color
			end
		end
	end
	model.Parent = frame
	if spin then
		-- orbiting the camera is cheaper than moving every part
		local started = os.clock()
		local connection: RBXScriptConnection
		connection = RunService.PreRender:Connect(function()
			if not frame.Parent then
				connection:Disconnect()
				return
			end
			camera.CFrame = CFrame.lookAt(CFrame.Angles(0, (os.clock() - started) * 0.45, 0) * eye, aim)
		end)
	end
	return frame
end

return Preview
