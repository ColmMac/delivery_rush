--!strict
--[[
	Still pictures of cars and parts, drawn live from the real models.

	A ViewportFrame has no edge smoothing at all, so door lines and spokes come out jagged and half missing in a picture
	the size of a card. Here the same picture is drawn several times, each a fraction of a pixel off, and averaged.
	A picture nobody changes is drawn once and kept, so the extra copies cost next to nothing afterwards.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local KitFits = require(Shared.KitFits)
local StyleConfig = require(Shared.StyleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleTemplates = require(Shared.VehicleTemplates)
local Quality = require(script.Parent.Parent.World.Quality)
local Kit = require(script.Parent.Kit)

local Preview = {}

local VIEW = CFrame.lookAt(Vector3.new(-0.66, 0.32, -0.78), Vector3.zero).Rotation
local FOV = 24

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

-- Moves the camera as close as it can be with the whole car still in the picture, whatever the picture's shape
local function fill(camera: Camera, id: string, shape: Vector2)
	local g, top = VehicleGeometry[id], KitFits[id].roof.Y
	local tall = math.tan(math.rad(FOV / 2)) * 1.04 -- no car reaches into the corners of its box
	local wide = tall * shape.X / shape.Y
	local left, right, low, high = math.huge, -math.huge, math.huge, -math.huge
	local boxes = { -- the body, the narrower cabin with its roof sign, and a wing if there is one
		{ g.width, 0, g.bodyTop, g.front, g.back },
		{ g.width * 0.7, top, top + 0.6, g.front * 0.15, g.back * 0.6 },
	}
	if KitFits[id].wing then
		table.insert(boxes, { g.width, top, g.cargo[2], g.back - 1.5, g.back + 0.4 })
	end
	for _, box in boxes do
		for _, x in { -box[1] / 2, box[1] / 2 } do
			for _, y in { box[2], box[3] } do
				for _, z in { box[4], box[5] } do
					local p = VIEW:PointToObjectSpace(Vector3.new(x, y, z))
					left, right = math.min(left, p.X - wide * p.Z), math.max(right, p.X + wide * p.Z)
					low, high = math.min(low, p.Y - tall * p.Z), math.max(high, p.Y + tall * p.Z)
				end
			end
		end
	end
	local away = math.max((right - left) / (2 * wide), (high - low) / (2 * tall))
	camera.FieldOfView = FOV
	camera.CFrame = VIEW * CFrame.new((left + right) / 2, (low + high) / 2, away)
end

-- Where the k-th copy looks within the pixel, -0.5 to 0.5: spread evenly however many copies there are
local function nudge(k: number, base: number): number
	local part, at = 1, 0
	while k > 0 do
		part /= base
		at += part * (k % base)
		k //= base
	end
	return at - 0.5
end

-- A smooth picture of whatever `make` returns (it may yield). aim points the camera, given the picture's shape in pixels.
function Preview.picture(parent: Instance, props: { [string]: any }, aim: (Camera, Vector2) -> (), make: () -> Model): Frame
	props.Name = "Preview"
	props.BackgroundTransparency = 1
	props.Parent = parent
	local frame = Kit.new("Frame", props) :: Frame
	local cameras: { Camera } = {}
	local function refit()
		local shape = frame.AbsoluteSize
		if shape.X < 1 or shape.Y < 1 then
			shape = Vector2.new(140, 84)
		end
		for k, camera in cameras do
			aim(camera, shape)
			local pixel = 2 * math.tan(math.rad(camera.FieldOfView / 2)) / shape.Y
			camera.CFrame *= CFrame.Angles(nudge(k, 2) * pixel, nudge(k, 3) * pixel, 0)
		end
	end
	local function layer(k: number, model: Model)
		local camera = Instance.new("Camera")
		cameras[k] = camera
		refit()
		local view = Kit.new("ViewportFrame", {
			Name = `Layer{k}`,
			Parent = frame,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ImageTransparency = 1 - 1 / k, -- makes the stack an even average
			Ambient = Color3.fromRGB(112, 116, 130),
			LightColor = Color3.fromRGB(232, 226, 214),
			LightDirection = Vector3.new(0.75, -1, 0.35),
			CurrentCamera = camera,
			ZIndex = frame.ZIndex,
		})
		camera.Parent = view
		model.Parent = view
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	task.spawn(function()
		local model = make()
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				item.Anchored = true
			end
		end
		layer(1, model)
		for k = 2, if Quality.level > 1 then 4 else 6 do
			task.wait() -- one copy a frame keeps opening the garage smooth
			if not frame:IsDescendantOf(game) then
				return
			end
			layer(k, model:Clone())
		end
	end)
	return frame
end

function Preview.create(parent: Instance, id: string, style: StyleConfig.Style?, props: { [string]: any }): Frame
	return Preview.picture(parent, props, function(camera, shape)
		fill(camera, id, shape)
	end, function()
		local model = VehicleTemplates.clone(id)
		dress(model, id, style)
		return model
	end)
end

return Preview
