--!strict
-- Vehicle thumbnails rendered live from the real models.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StyleConfig = require(Shared.StyleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleTemplates = require(Shared.VehicleTemplates)
local Kit = require(script.Parent.Kit)

local Preview = {}

-- Surface lights do not draw inside a ViewportFrame, so the pool under the car becomes a glowing disc
local function dress(model: Model, id: string, style: StyleConfig.Style?)
	StyleConfig.apply(model, id, style)
	local pool = model:FindFirstChild("Pool", true)
	if pool and pool:IsA("BasePart") and not pool:FindFirstChildOfClass("SpecialMesh") then
		local disc = Instance.new("SpecialMesh")
		disc.MeshType = Enum.MeshType.Sphere
		disc.Parent = pool
		pool.Transparency = 0.15
	end
end

function Preview.create(parent: Instance, id: string, style: StyleConfig.Style?, props: { [string]: any }): ViewportFrame
	local g = VehicleGeometry[id]
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local top = g.cargo[2] -- the roof
	local distance = math.max(g.length, 11) * 1.5 + math.max(0, top - 6) * 1.2
	camera.CFrame = CFrame.lookAt(Vector3.new(-0.62, 0.38, -0.78).Unit * distance + Vector3.new(0, 2.2, 0), Vector3.new(0, top * 0.45, 0))
	props.BackgroundTransparency = 1
	props.Ambient = Color3.fromRGB(170, 175, 190)
	props.LightColor = Color3.fromRGB(255, 248, 235)
	props.LightDirection = Vector3.new(0.5, -1, 0.7)
	props.CurrentCamera = camera
	props.Parent = parent
	local frame = Kit.new("ViewportFrame", props) :: ViewportFrame
	camera.Parent = frame
	local function show()
		local model = VehicleTemplates.clone(id)
		dress(model, id, style)
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				item.Anchored = true
			end
		end
		model.Parent = frame
	end
	if VehicleTemplates.isReady(id) then
		show()
	else
		task.spawn(show)
	end
	return frame
end

-- Changes the look of a car already on show
function Preview.restyle(frame: ViewportFrame, id: string, style: StyleConfig.Style?)
	local model = frame:FindFirstChild(id)
	if model and model:IsA("Model") then
		dress(model, id, style)
	end
end

return Preview
