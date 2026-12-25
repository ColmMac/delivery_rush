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
local Paintwork = require(script.Parent.Parent.World.Paintwork)
local Quality = require(script.Parent.Parent.World.Quality)
local CarEffects = require(script.Parent.Parent.Drive.CarEffects)
local Kit = require(script.Parent.Kit)

local Preview = {}

local VIEW = CFrame.lookAt(Vector3.new(-0.66, 0.32, -0.78), Vector3.zero).Rotation
local FOV = 24

-- Lights and pictures on the road do not draw inside a ViewportFrame, so the light there is thin discs that grow and fade
local function dress(model: Model, id: string, style: StyleConfig.Style?)
	StyleConfig.apply(model, id, style)
	local tone = model:FindFirstChild("Underglow") and model:GetAttribute("GlowTone")
	if not tone then
		return
	end
	local g, rings = VehicleGeometry[id], 7
	for i = 1, rings do
		local spread = 0.4 + (i / rings) ^ 1.3 * 4.6
		local disc = Instance.new("Part")
		disc.Name = "Shine"
		disc.Anchored, disc.CastShadow = true, false
		disc.Material, disc.Color, disc.Transparency = Enum.Material.Neon, tone :: Color3, 0.94
		disc.Size = Vector3.new(g.width + spread, 0.02, g.length + spread)
		disc.CFrame = model:GetPivot() * CFrame.new(0, 0.12 - i * 0.015, (g.front + g.back) / 2)
		local round = Instance.new("SpecialMesh")
		round.MeshType = Enum.MeshType.Sphere
		round.Parent = disc
		disc.Parent = model
	end
end

-- Moves the camera as close as it can be with the whole car still in the picture, whatever its shape
local function fill(camera: Camera, id: string, shape: Vector2, style: StyleConfig.Style?)
	local g, top = VehicleGeometry[id], KitFits[id].roof.Y
	local tall = math.tan(math.rad(FOV / 2)) * 1.04 -- no car reaches into the corners of its box
	local wide = tall * shape.X / shape.Y
	local left, right, low, high = math.huge, -math.huge, math.huge, -math.huge
	local boxes = { -- the body, the narrower cabin with its roof sign, and a wing if there is one
		{ g.width, 0, g.bodyTop, g.front, g.back },
		{ g.width * 0.7, top, top + 0.6, g.front * 0.15, g.back * 0.6 },
	}
	if style and style.topper then
		table.insert(boxes, { 2, top, top + 3.5, KitFits[id].roof.Z - 1, KitFits[id].roof.Z + 1 })
	end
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
		fill(camera, id, shape, style)
	end, function()
		local model = VehicleTemplates.clone(id)
		Paintwork.small(function()
			dress(model, id, style)
		end)
		Paintwork.finished(model) -- the picture is copied several times, so its wrap has to be on it first
		return model
	end)
end

-- A tuning part, wheel or body kit from ReplicatedStorage.Assets, seen from `look`
function Preview.part(source: Instance?, frame: Frame, look: Vector3)
	if not source then
		return
	end
	local model = Instance.new("Model")
	for _, piece in if source:IsA("BasePart") then { source } else source:GetChildren() do
		if piece:IsA("BasePart") then
			local copy = piece:Clone()
			copy.Anchored = true
			if piece.Name == "Paint" then
				copy.Color = Color3.fromRGB(214, 66, 70)
			end
			copy.Parent = model
		end
	end
	-- kits are kept a stud wide or long until they are fitted, so stretch them for the picture
	local stretch = if source.Name:match("^Spoiler") or source.Name:match("^Bumper")
		then Vector3.new(6, 1, 1)
		elseif source.Name:match("^Skirts") then Vector3.new(1, 1, 5)
		else Vector3.one
	for _, piece in model:GetChildren() do
		if piece:IsA("BasePart") then
			piece.Size *= stretch
			piece.CFrame = piece.CFrame.Rotation + piece.Position * stretch
		end
	end
	local box, size = model:GetBoundingBox()
	Preview.picture(frame, { Size = UDim2.fromScale(1, 1), ZIndex = 2 }, function(camera)
		camera.FieldOfView = 24
		camera.CFrame = CFrame.lookAt(box.Position + look.Unit * size.Magnitude * 2.25, box.Position)
	end, function()
		return model
	end)
end

-- Looks that move or have no shape of their own, drawn as a little picture in the middle of `frame`
function Preview.effect(frame: Frame, slot: string, option: any)
	local colors: { Color3 } = option.colors or option.ramp
	local middle = Vector2.new(0.5, 0.5)
	local function shape(x: number, y: number, w: number, h: number, props: { [string]: any }, children: { Instance }?): Frame
		props.Parent, props.AnchorPoint, props.Position, props.Size = frame, middle, UDim2.new(0.5, x, 0.5, y), UDim2.fromOffset(w, h)
		props.ZIndex = props.ZIndex or 3
		return Kit.new("Frame", props, children) :: Frame
	end
	local function blend(rotation: number, list: { Color3 }): UIGradient
		return Kit.new("UIGradient", { Rotation = rotation, Color = CarEffects.sequence(list) }) :: UIGradient
	end
	-- what flies off it: specks, stars or electric dashes
	local function bits(places: { { number } })
		local kind = if option.bits then option.bits.kind elseif option.glitter then "glitter" else nil
		for i, at in if kind then places else {} do
			local size = 4 + i % 3 * 2
			local color = if option.bits then option.bits.color else Color3.new(1, 1, 1)
			if kind == "streak" then
				shape(at[1], at[2], size * 2.6, 2.5, { BackgroundColor3 = color, Rotation = at[2] * 3 + 20, ZIndex = 5 })
			elseif kind == "star" then -- four points: two thin diamonds crossed
				for _, turn in { 0, 90 } do
					shape(at[1], at[2], size * 2.4, 2, { BackgroundColor3 = color, Rotation = turn, ZIndex = 5 })
				end
				shape(at[1], at[2], size * 0.8, size * 0.8, { BackgroundColor3 = color, Rotation = 45, ZIndex = 5 })
			else
				shape(at[1], at[2], size, size, { BackgroundColor3 = color, Rotation = 45, ZIndex = 5 }, if kind == "ember" then { Kit.corner(size) } else nil)
			end
		end
	end
	-- a zigzag line down through these corners
	local function bolt(corners: { Vector2 }, thick: number, color: Color3)
		for i = 1, #corners - 1 do
			local from, to = corners[i], corners[i + 1]
			local way, at = to - from, (from + to) / 2
			shape(at.X, at.Y, way.Magnitude + thick * 0.6, thick, {
				BackgroundColor3 = color,
				Rotation = math.deg(math.atan2(way.Y, way.X)),
				ZIndex = 4,
			}, { Kit.corner(thick / 2) })
		end
	end
	if slot == "smoke" then
		-- puffs growing and fading away from the tyre
		for i = 5, 0, -1 do
			local size = 22 + i * 7
			shape(-38 + i * 15, 12 - i * 5, size, size, {
				BackgroundColor3 = colors[math.min(math.floor(i / 6 * #colors) + 1, #colors)],
				BackgroundTransparency = 0.12 + i * 0.09,
			}, {
				Kit.corner(size / 2),
				Kit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 172, 182)) }),
			})
		end
		if option.core then -- light inside the cloud, next to the tyre
			for i, size in { 30, 20, 11 } do
				shape(-36 + i, 12, size, size, {
					BackgroundColor3 = option.core[1]:Lerp(option.core[2], 1 - i / 3),
					BackgroundTransparency = 0.6 - i * 0.18,
				}, { Kit.corner(size / 2) })
			end
		end
		bits({ { -30, -16 }, { -8, 18 }, { 10, -26 }, { 30, 14 }, { 44, -18 } })
	elseif slot == "flame" then
		for i, wide in { 0, 1 } do
			local flame = Kit.icon(frame, "@flame", 0, 0, 62 - wide * 28, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 0.5, 31 - wide * 3),
				ZIndex = 2 + i,
			})
			blend(-90, if wide == 1 then (option.core or { colors[1], colors[1]:Lerp(Color3.new(1, 1, 1), 0.5) }) else colors).Parent = flame
		end
		if option.arcs then
			bolt({ Vector2.new(-30, 24), Vector2.new(-36, 6), Vector2.new(-26, 0), Vector2.new(-32, -22) }, 3, option.arcs)
			bolt({ Vector2.new(30, 26), Vector2.new(24, 8), Vector2.new(35, 0), Vector2.new(28, -20) }, 3, option.arcs)
		end
		bits({ { -34, -6 }, { 32, 10 }, { 26, -24 }, { -26, 20 } })
	elseif slot == "marks" then
		for _, x in { -15, 15 } do
			shape(x, 0, 11, 70, { BackgroundColor3 = Color3.new(1, 1, 1), Rotation = 14 }, {
				Kit.new("UIGradient", { Rotation = -90, Color = CarEffects.sequence(colors), Transparency = NumberSequence.new(0, 0.7) }),
			})
			if option.zigzag then
				bolt({
					Vector2.new(x - 11, 33),
					Vector2.new(x - 3, 21),
					Vector2.new(x - 6, 8),
					Vector2.new(x + 4, -3),
					Vector2.new(x + 1, -16),
					Vector2.new(x + 9, -30),
				}, 2.5, option.core[1])
			elseif option.core then
				shape(x - 5, 21, 3, 26, { BackgroundColor3 = option.core[1], Rotation = 14, ZIndex = 4 }, {
					Kit.new("UIGradient", { Rotation = -90, Transparency = NumberSequence.new(0, 1) }),
				})
			end
		end
		if option.bits then
			bits({ { -36, -8 }, { 1, 14 }, { 34, 20 }, { 6, -22 }, { 38, -20 } })
		end
	elseif slot == "glowStyle" then -- a car from above with the light spilling out all round it
		if option.flow then -- there and back, so both ends of the car are lit
			colors = { colors[1], colors[2], colors[3], colors[2], colors[1] }
		end
		for i = 4, 1, -1 do
			shape(0, 0, 60 + i * 11, 34 + i * 11, { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.1 + i * 0.17 }, {
				Kit.corner(12 + i * 4),
				blend(20, colors),
			})
		end
		shape(0, 0, 62, 32, { BackgroundColor3 = Color3.fromRGB(16, 17, 23) }, { Kit.corner(10) })
		shape(-4, 0, 26, 24, { BackgroundColor3 = Color3.fromRGB(48, 52, 64) }, { Kit.corner(6) })
		if option.flow and option.flow.stars then
			option = { bits = { kind = "star", color = Color3.new(1, 1, 1) } }
			bits({ { -46, -18 }, { 44, 20 }, { 46, -16 }, { -40, 22 } })
		end
	else -- a band of its colours
		shape(0, 2, 88, 46, { BackgroundColor3 = Color3.new(1, 1, 1) }, { Kit.corner(12), Kit.stroke(Color3.fromRGB(14, 15, 20), 3), blend(20, colors) })
	end
end

return Preview
