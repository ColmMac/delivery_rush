--!strict
--[[
	The room behind the garage menu: a brick workshop with a turntable, built on this player's device only and well
	out of sight above the town. The car on show is a copy dressed with whatever look is being tried on, so nothing
	on the real car changes until something is bought. A second stand shows the engine, tyre or other part being
	looked at.

	UI/Garage says what to show; this module only puts it there, turns it and points the camera.
]]
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberPlates = require(Shared.NumberPlates)
local StyleConfig = require(Shared.StyleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleTemplates = require(Shared.VehicleTemplates)
local Store = require(script.Parent.Parent.Store)
local CarEffects = require(script.Parent.Parent.Drive.CarEffects)
local Underglow = require(script.Parent.Parent.Drive.Underglow)

local Workshop = {}

local ORIGIN = CFrame.new(0, 1400, 5200)
local TABLE_TOP = 0.7
local SPIN = math.rad(16) -- a second
local REST = 5 -- seconds the turntable waits after the player has turned the car
local INDOORS = Color3.fromRGB(112, 114, 124)
local STAND = Vector3.new(-9.5, 0, 9)

export type View = "car" | "part" | "wheels"
local room: Model? = nil
local open = false
local car: Model? = nil
local shown: string? = nil -- vehicle id
local demo: CarEffects.Demo? = nil
local effect: string? = nil -- the slot whose effect is running: "smoke", "flame" or "marks"
local wanted = 0 -- newest request, so a slow model never replaces a later choice
local part: Model? = nil
local view: View = "car"
local yaw, aim, still = math.rad(-32), nil :: number?, 0
local eye, focus = CFrame.identity, 0
local middle, widen = 0.38, 1 -- where the free part of the screen is, and how much wider to look to fit it

local function block(parent: Instance, size: Vector3, at: Vector3, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.Color, p.Material = size, color, material or Enum.Material.SmoothPlastic
	p.CFrame = ORIGIN * CFrame.new(at)
	for key, value in props or {} do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
end

-- A flat round disc
local function disc(parent: Instance, diameter: number, height: number, at: Vector3, color: Color3, material: Enum.Material?): Part
	local p = block(parent, Vector3.new(height, diameter, diameter), at, color, material, { Shape = Enum.PartType.Cylinder })
	p.CFrame = ORIGIN * CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	return p
end

-- A pipe or tube lying along x
local function rod(parent: Instance, length: number, thick: number, at: Vector3, color: Color3, material: Enum.Material?): Part
	return block(parent, Vector3.new(length, thick, thick), at, color, material, { Shape = Enum.PartType.Cylinder })
end

local function sign(wall: Part, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness = face, 0, 2.2
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 32
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	label.Font, label.TextScaled, label.Text, label.TextColor3 = Enum.Font.BuilderSansExtraBold, true, text, color
	label.Parent = gui
	gui.Parent = wall
end

-- A model from the parts catalogue, used as set dressing or on the stand
local function catalogue(name: string, parent: Instance, at: CFrame, scale: number): Model?
	local parts = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Parts")
	local source = parts and parts:FindFirstChild(name)
	if not source or not source:IsA("Model") then
		return nil
	end
	local model = source:Clone()
	-- The parts are modelled standing on the origin but saved without a pivot. Roblox would then use the middle of
	-- the model, and half of it would sink into whatever it stands on.
	model.WorldPivot = CFrame.identity
	model:ScaleTo(scale)
	model:PivotTo(ORIGIN * at)
	model.Parent = parent
	return model
end

local function build(): Model
	local model = Instance.new("Model")
	model.Name = "Workshop"
	local brick, dark, steel = Color3.fromRGB(150, 84, 66), Color3.fromRGB(34, 37, 46), Color3.fromRGB(92, 98, 112)
	local amber, red = Color3.fromRGB(255, 190, 40), Color3.fromRGB(196, 44, 40)
	-- the camera backs away for long cars, so the room runs a good way behind it
	local W, D, H = 76, 100, 24
	local FAR = -25 -- the wall behind the car
	local MID = FAR + D / 2

	block(model, Vector3.new(W, 1, D), Vector3.new(0, -0.5, MID), Color3.fromRGB(70, 74, 84), Enum.Material.Concrete, { Reflectance = 0.04 })
	block(model, Vector3.new(W, 1, D), Vector3.new(0, H + 0.5, MID), dark)
	block(model, Vector3.new(W, H, 1), Vector3.new(0, H / 2, FAR), brick, Enum.Material.Brick)
	block(model, Vector3.new(W, H, 1), Vector3.new(0, H / 2, FAR + D), dark)
	for _, side in { -1, 1 } do
		block(model, Vector3.new(1, H, D), Vector3.new(side * W / 2, H / 2, MID), brick, Enum.Material.Brick)
		block(model, Vector3.new(0.6, 5, D), Vector3.new(side * (W / 2 - 0.6), 2.5, MID), dark)
		block(model, Vector3.new(0.7, 0.3, D), Vector3.new(side * (W / 2 - 0.7), 5.1, MID), amber)
	end
	block(model, Vector3.new(W, 5, 0.6), Vector3.new(0, 2.5, -24.4), dark)
	block(model, Vector3.new(W, 0.3, 0.7), Vector3.new(0, 5.1, -24.3), amber)
	for _, x in { -30, -11, 11, 30 } do
		block(model, Vector3.new(1.6, H, 1), Vector3.new(x, H / 2, -24.1), steel, Enum.Material.Metal)
	end
	for _, z in { -14, -2, 10, 22 } do -- roof beams with lamps hung from them
		block(model, Vector3.new(W, 1.1, 1.1), Vector3.new(0, H - 0.6, z), steel, Enum.Material.Metal)
	end
	for _, x in { -18, 0, 18 } do
		for _, z in { -8, 10 } do
			rod(model, 10, 0.5, Vector3.new(x, H - 3.2, z), Color3.fromRGB(255, 246, 226), Enum.Material.Neon)
			block(model, Vector3.new(10.6, 0.35, 1.3), Vector3.new(x, H - 2.8, z), dark)
			local lamp = block(model, Vector3.one, Vector3.new(x, H - 3.6, z), dark, nil, { Transparency = 1 })
			local light = Instance.new("SpotLight")
			light.Face, light.Angle, light.Range = Enum.NormalId.Bottom, 130, 44
			light.Brightness, light.Color, light.Shadows = 0.8, Color3.fromRGB(255, 238, 212), x == 0
			light.Parent = lamp
		end
	end

	-- the turntable, and lines on the floor round it
	disc(model, 25.4, 0.36, Vector3.new(0, 0.18, 0), Color3.fromRGB(238, 240, 246), Enum.Material.Neon)
	disc(model, 24.6, 0.5, Vector3.new(0, 0.25, 0), Color3.fromRGB(20, 21, 26))
	disc(model, 23.6, TABLE_TOP, Vector3.new(0, TABLE_TOP / 2, 0), Color3.fromRGB(38, 40, 48), Enum.Material.Metal).Reflectance = 0.08
	for _, x in { -17, 17 } do
		block(model, Vector3.new(0.5, 0.06, 44), Vector3.new(x, 0.03, 5), amber)
	end
	for i = 0, 6 do
		local stripe = block(model, Vector3.new(0.5, 0.06, 3.4), Vector3.new(-9 + i * 3, 0.03, 19), amber)
		stripe.CFrame *= CFrame.Angles(0, math.rad(45), 0)
	end

	-- neon sign
	local board = block(model, Vector3.new(20, 5, 0.4), Vector3.new(0, 16, -24.2), Color3.fromRGB(26, 24, 38))
	sign(board, Enum.NormalId.Back, "DELIVER OR GET ROBBED!", Color3.fromRGB(255, 92, 170))
	for _, y in { 13.2, 18.8 } do
		rod(model, 20, 0.24, Vector3.new(0, y, -23.8), Color3.fromRGB(70, 205, 255), Enum.Material.Neon)
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255, 92, 170), 18, 0.7
	glow.Parent = board

	-- roller door on the left, bench and tool board on the right
	for i = 0, 11 do
		rod(model, 15, 1.12, Vector3.new(-20.5, 0.6 + i * 1.08, -24), Color3.fromRGB(178, 184, 196), Enum.Material.Metal)
	end
	block(model, Vector3.new(16.6, 1.4, 1.4), Vector3.new(-20.5, 13.7, -23.9), amber)
	block(model, Vector3.new(15, 0.5, 4.4), Vector3.new(20.5, 4.2, -21.8), Color3.fromRGB(166, 116, 70), Enum.Material.Wood)
	for _, x in { 14.2, 26.8 } do
		block(model, Vector3.new(2.2, 4, 4), Vector3.new(x, 2, -21.8), red)
		for i = 0, 3 do
			rod(model, 1.4, 0.16, Vector3.new(x, 0.8 + i * 0.9, -19.7), Color3.fromRGB(220, 224, 232), Enum.Material.Metal)
		end
	end
	block(model, Vector3.new(14, 6, 0.3), Vector3.new(20.5, 9.4, -24.2), Color3.fromRGB(48, 62, 88))
	for i = 0, 7 do -- spanners and screwdrivers
		local x, long = 14.8 + i * 1.6, 1.8 + (i * 7 % 5) * 0.35
		local shaft = rod(model, long, 0.2, Vector3.new(x, 9.8, -23.9), Color3.fromRGB(206, 210, 218), Enum.Material.Metal)
		shaft.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
		local grip = rod(model, 1, 0.42, Vector3.new(x, 9.8 - long / 2, -23.9), if i % 2 == 0 then red else amber)
		grip.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
	end
	for i, name in { "Engine1", "Nitro2", "Brakes2" } do
		catalogue(name, model, CFrame.new(15.6 + i * 2.6 - 2.6 + (if i > 1 then 1.6 else 0), 4.45, -21.8) * CFrame.Angles(0, math.rad(70 - i * 40), 0), 0.62)
	end
	for row = 0, 1 do -- tyres stacked in the corners
		for i = 0, 3 do
			local flat = CFrame.new(-33 + row * 4.4, 0.7 + i * 1.28, -20.5 + row * 1.2) * CFrame.Angles(0, i * 1.3, math.pi / 2)
			catalogue(if i % 2 == 0 then "Tyres1" else "Tyres0", model, flat * CFrame.new(0, -1.7, 0), 1)
		end
	end
	for i = 0, 2 do
		disc(model, 2.6, 3.8, Vector3.new(33, 1.9, -20 + i * 3), if i == 1 then amber else Color3.fromRGB(52, 110, 196), Enum.Material.Metal)
	end

	-- the stand a part is shown on
	local stand = Instance.new("Model")
	stand.Name = "Stand"
	disc(stand, 5.6, 0.3, STAND + Vector3.new(0, 0.15, 0), Color3.fromRGB(238, 240, 246), Enum.Material.Neon)
	disc(stand, 5.2, 1.2, STAND + Vector3.new(0, 0.6, 0), Color3.fromRGB(24, 25, 31))
	local lamp = block(stand, Vector3.one, STAND + Vector3.new(0, 11, 4), dark, nil, { Transparency = 1 })
	local light = Instance.new("SpotLight")
	light.Face, light.Angle, light.Range, light.Brightness = Enum.NormalId.Bottom, 60, 18, 1.6
	light.Parent = lamp
	lamp.CFrame = CFrame.lookAt(lamp.Position, (ORIGIN * CFrame.new(STAND)).Position) * CFrame.Angles(math.pi / 2, 0, 0)
	stand.Parent = model
	return model
end

local function standVisible(on: boolean)
	local stand = room and room:FindFirstChild("Stand")
	for _, piece in if stand then stand:GetDescendants() else {} do
		if piece:IsA("BasePart") then
			piece.Transparency = if on and piece.Size ~= Vector3.one then 0 else 1
		elseif piece:IsA("Light") then
			piece.Enabled = on
		end
	end
end

-- Where the camera wants to be for this car and view
local function goal(): (CFrame, number)
	local g = VehicleGeometry[shown or "Hatchback"]
	local big = math.max(0, g.length - 13) * 0.9 + math.max(0, g.cargo[2] - 5.5) * 1.6
	if view == "part" then
		return CFrame.lookAt(Vector3.new(-4.5, 7.2, 27 + big * 0.5), Vector3.new(-2.6, 2.4, 0)), 50
	elseif view == "wheels" then
		return CFrame.lookAt(Vector3.new(1.4, 4.6, 19.5 + big * 0.7), Vector3.new(1.2, 2.2, 0)), 46
	end
	return CFrame.lookAt(Vector3.new(1, 7.6 + big * 0.15, 25 + big), Vector3.new(0.6, 2.7 + big * 0.12, 0)), 48
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not open or not camera then
		return
	end
	dt = math.min(dt, 0.1)
	-- the same light at any time of day, so paint always looks its own colour; DayNight takes over again on closing
	Lighting.Ambient, Lighting.OutdoorAmbient = INDOORS, INDOORS
	Lighting.Brightness, Lighting.ExposureCompensation = 1, 0
	if aim then
		local gap = (aim - yaw + math.pi) % (2 * math.pi) - math.pi
		yaw += gap * (1 - math.exp(-5 * dt))
	elseif os.clock() > still then
		yaw += SPIN * dt
	end
	if aim and os.clock() > still then
		aim = nil
	end
	if car then
		car:PivotTo(ORIGIN * CFrame.new(0, TABLE_TOP, 0) * CFrame.Angles(0, yaw + math.pi, 0))
		Underglow.step(car, shown :: string, os.clock(), 0.5 - 0.5 * math.cos(os.clock() * 1.4), true, true) -- as if someone were playing with the throttle
		if demo and effect == "flame" then
			CarEffects.writhe(demo.flames, os.clock())
		end
	end
	if part then
		part:PivotTo(ORIGIN * CFrame.new(STAND + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, os.clock() * 0.7, 0))
	end
	local to, fov = goal()
	local t = 1 - math.exp(-6 * dt)
	eye, focus = eye:Lerp(to, t), focus + (fov - focus) * t
	-- keep the car in the part of the screen the menu leaves free
	local half = math.tan(math.rad(focus / 2)) * widen
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = math.deg(math.atan(half)) * 2
	camera.CFrame = ORIGIN * eye * CFrame.Angles(-math.atan(2 * (0.5 - middle) * half), 0, 0)
end

-- The player's own number plates, on the car on show too
local function plates(model: Model, id: string)
	local p = Store.get("Profile")
	NumberPlates.fit(model, id, if p and p.passes.NumberPlate then p.plate else "")
end

-- Puts a car on the turntable in the given look. Asking for the car already there only changes its look.
function Workshop.show(id: string, style: StyleConfig.Style?)
	wanted += 1
	if shown == id and car then
		StyleConfig.apply(car, id, style)
		plates(car, id)
		if demo then
			CarEffects.show(demo, effect)
		end
		return
	end
	local request = wanted
	local model = VehicleTemplates.clone(id) -- may wait just after joining
	if request ~= wanted or not open then
		model:Destroy()
		return
	end
	if car then
		car:Destroy()
	end
	model.Name = "OnShow"
	StyleConfig.apply(model, id, style)
	plates(model, id)
	model:PivotTo(ORIGIN * CFrame.new(0, TABLE_TOP, 0) * CFrame.Angles(0, yaw + math.pi, 0))
	model.Parent = room
	car, shown = model, id
	demo = CarEffects.demo(model, id)
	CarEffects.show(demo :: CarEffects.Demo, effect)
end

-- Runs the smoke, flames or skid marks of the car on show; nil stops them
function Workshop.effect(slot: string?)
	effect = slot
	if demo then
		CarEffects.show(demo, slot)
	end
end

-- Puts "Engine", 2 on the stand; nil clears it
-- What is on the turntable now
function Workshop.showing(): string?
	return shown
end
function Workshop.model(): Model?
	return car
end

function Workshop.part(name: string?)
	if part then
		part:Destroy()
		part = nil
	end
	standVisible(name ~= nil)
	if name and room then
		part = catalogue(name, room, CFrame.new(STAND + Vector3.new(0, 1.2, 0)), if name:sub(1, 6) == "Engine" then 0.95 else 1)
	end
end

-- Tells the camera which band of the screen is free, as fractions of its height from the top
function Workshop.frame(from: number, to: number)
	middle = (from + to) / 2
	widen = math.clamp(0.55 / math.max(to - from, 0.1), 0.95, 1.6)
end

function Workshop.view(name: View)
	view = name
end

-- Turns the car by hand; it starts turning by itself again after a moment
function Workshop.turn(angle: number)
	yaw += angle
	aim, still = nil, os.clock() + REST
end

-- Turns the car to show one side of it: 0 is the nose towards the camera
function Workshop.face(angle: number)
	aim, still = angle, os.clock() + REST
end

function Workshop.open()
	if not room then
		room = build()
	end
	(room :: Model).Parent = Workspace
	open, view = true, "car"
	Workshop.part(nil)
	eye, focus = goal()
	yaw, aim, still = math.rad(-32), nil, os.clock() + 1.5
end

function Workshop.isOpen(): boolean
	return open
end

function Workshop.close()
	open = false
	wanted += 1
	if car then
		car:Destroy()
		car, shown, demo, effect = nil, nil, nil, nil
	end
	Workshop.part(nil)
	if room then
		room.Parent = nil
	end
end

function Workshop.start()
	RunService:BindToRenderStep("DeliveryRushWorkshop", Enum.RenderPriority.Camera.Value + 2, step)
end

return Workshop
