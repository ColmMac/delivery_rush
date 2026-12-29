--!strict
--[[
	Chase camera: eases behind the car, widens and drops back with speed, looks into corners, shows drifts
	from the side and can be orbited with right-drag / touch / stick.

	Everything is eased with exp(-rate * dt), so it moves the same at 30 and 240 fps. It follows the car's
	position exactly along the ground (any lag there shows up as the car stuttering on screen) but only
	loosely in height, so kerbs and suspension travel do not shake the view.
]]
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local VehicleGeometry = require(ReplicatedStorage:WaitForChild("Shared").VehicleGeometry)
local Settings = require(script.Parent.Parent.Settings)
local Store = require(script.Parent.Parent.Store)
local DriveController = require(script.Parent.DriveController)

local FollowCamera = {}

local REACH = { Close = 0.82, Normal = 1, Far = 1.3 } -- the "camera" setting
local ENTER_TIME = 0.6 -- seconds to swing in behind the car after getting in

local yaw, orbit, orbitPitch, lastOrbit = 0, 0, 0, 0
local fov, height, look, pull, lastSpeed, zoom, shake = 70, 0, 0, 0, 0, 1, 0
local clock, entering = 0, 0
local enterFrom = CFrame.identity
local touching: InputObject? = nil
local params: RaycastParams? = nil
local glanceAt, glanceFor, glanced = Vector3.zero, 0, 0 -- something beside the road worth a look
local calm = false -- the player asked their device for less motion

local function headingOf(cf: CFrame): number
	return math.atan2(-cf.LookVector.X, -cf.LookVector.Z)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function ease(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

local function turn(dx: number, dy: number)
	orbit = wrap(orbit - dx * 0.006)
	orbitPitch = math.clamp(orbitPitch + dy * 0.004, -0.25, 0.7)
	lastOrbit = os.clock()
end

-- Turns the view a little towards something for a moment, only as far as it takes to see it. The player keeps driving
function FollowCamera.glance(at: Vector3, seconds: number)
	if not calm then
		glanceAt, glanceFor = at, seconds
	end
end

-- The view jumps wider by so many degrees and settles again
function FollowCamera.punch(degrees: number)
	if not calm and Settings.get("shake") then
		fov += degrees
	end
end

-- 1 when nothing is between the car and the camera, less when a wall is. Poles, signs and guard rails do not count.
local function clearance(focus: Vector3, offset: Vector3): number
	local city = Workspace:FindFirstChild("City")
	if not params and city then
		local new = RaycastParams.new()
		new.FilterType = Enum.RaycastFilterType.Include
		new.FilterDescendantsInstances = { city, Workspace.Terrain }
		new.IgnoreWater = true
		params = new
	end
	local hit = params and Workspace:Raycast(focus, offset * 1.06, params)
	if not hit then
		return 1
	end
	local part = hit.Instance
	if part and part:IsA("BasePart") then
		local s = part.Size
		local thinnest, widest = math.min(s.X, s.Y, s.Z), math.max(s.X, s.Y, s.Z)
		if s.X + s.Y + s.Z - thinnest - widest < 2.5 or part.Name == "Barrier" then
			return 1
		end
	end
	return math.clamp((hit.Distance - 0.8) / offset.Magnitude, 0.3, 1)
end

local function update(dt: number)
	local ride = DriveController.ride
	local camera = Workspace.CurrentCamera
	if not ride or not camera or Store.get("GarageOpen") or Store.get("Finish") or Store.get("Filming") then
		return
	end
	dt = math.min(dt, 0.1)
	camera.CameraType = Enum.CameraType.Scriptable
	local cf = ride.chassis.CFrame
	local telemetry = DriveController.telemetry
	local speed = telemetry.forwardSpeed
	-- half of the effect is absolute speed, half is how hard this particular car is being pushed
	local fraction = math.clamp(math.abs(speed) / 190, 0, 1.15) * 0.5 + math.clamp(math.abs(speed) / ride.stats.topSpeed, 0, 1.15) * 0.5

	if UserInputService.GamepadEnabled then
		for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if state.KeyCode == Enum.KeyCode.Thumbstick2 and state.Position.Magnitude > 0.2 then
				turn(state.Position.X * 500 * dt, -state.Position.Y * 300 * dt)
			end
		end
	end
	if os.clock() - lastOrbit > 1.2 and math.abs(speed) > 8 then
		local back = ease(3, dt)
		orbit -= orbit * back
		orbitPitch -= orbitPitch * back
	end

	-- in a drift, follow the direction of travel, so the car hangs sideways in view with the exit of the corner ahead
	local slide = if telemetry.drift > 0 then math.clamp(telemetry.slideAngle, -0.9, 0.9) * telemetry.drift * 0.8 else 0
	yaw = wrap(yaw + wrap(headingOf(cf) + slide - yaw) * ease(7 - 1.8 * telemetry.drift, dt))
	-- and turn a little into ordinary corners
	look += (-DriveController.steer * 0.11 * math.min(1, math.abs(speed) / 60) * (1 - telemetry.drift) - look) * ease(3.5, dt)

	-- fall back under power, close in under braking
	local accel = math.clamp((speed - lastSpeed) / dt, -120, 120)
	lastSpeed = speed
	pull += (accel - pull) * ease(4, dt)

	local position = cf.Position
	height += (position.Y - height) * ease(9, dt)
	height = math.clamp(height, position.Y - 2, position.Y + 1.2)

	local g = VehicleGeometry[ride.id]
	local distance = g.length * 1.25 + 3 + g.clearance * 0.6 + fraction * 3.8 + math.clamp(pull * 0.014, -0.9, 1.2)
	distance *= REACH[Settings.get("camera")]
	local focus = Vector3.new(position.X, height + 3.4, position.Z)
	local aside = 0
	if glanceFor > 0 then
		glanceFor -= dt
		local way = glanceAt - position
		local off = wrap(math.atan2(-way.X, -way.Z) - yaw)
		aside = math.sign(off) * math.clamp(math.abs(off) - 0.35, 0, 0.7) * math.clamp(1.15 - math.abs(speed) / 90, 0.3, 1) -- less at speed
	end
	glanced += (aside - glanced) * ease(4, dt)
	local rotation = CFrame.Angles(0, yaw + look + orbit + glanced, 0) * CFrame.Angles(-0.2 - orbitPitch, 0, 0)
	local offset = rotation * Vector3.new(0, 0, distance)
	local free = clearance(focus, offset)
	zoom += (free - zoom) * ease(if free < zoom then 24 else 4, dt)

	-- knocks shake hard and briefly; top speed and nitro give a faint tremble
	shake = math.max(shake * math.exp(-5.5 * dt), DriveController.impact)
	DriveController.impact = 0
	local tremble = math.max(0, fraction - 0.8) * 0.006 + (if DriveController.nitroActive then 0.0035 elseif DriveController.miniBoost then 0.002 else 0)
	local amount = if calm or not Settings.get("shake") then 0 else tremble + shake * shake * 0.05
	clock = (clock + dt * 14) % 4096
	local wobble = CFrame.Angles(math.noise(clock, 0.5) * amount * 2, math.noise(clock, 7.5) * amount * 2, math.noise(clock, 13.5) * amount * 1.5)

	local goal = CFrame.lookAt(focus + offset * zoom, focus + rotation * Vector3.new(0, 0, -8)) * wobble
	if entering > 0 then
		entering = math.max(0, entering - dt / ENTER_TIME)
		local t = 1 - entering
		goal = enterFrom:Lerp(goal, t * t * (3 - 2 * t))
	end
	camera.CFrame = goal
	local wide = 68 + math.min(fraction, 1) * 15 + (if DriveController.nitroActive then 9 elseif DriveController.miniBoost then 6 else 0)
	fov += (wide - fov) * ease(if wide > fov then 6 else 3.5, dt)
	camera.FieldOfView = fov
end

function FollowCamera.start()
	pcall(function()
		calm = (GuiService :: any).ReducedMotionEnabled == true
	end)
	DriveController.onChanged(function(ride)
		local camera = Workspace.CurrentCamera
		if ride then
			yaw = headingOf(ride.chassis.CFrame)
			height = ride.chassis.Position.Y
			orbit, orbitPitch, look, pull, lastSpeed, zoom, shake = 0, 0, 0, 0, 0, 1, 0
			if camera then
				fov = camera.FieldOfView
				enterFrom = camera.CFrame
				-- a cut is better than flying across town
				entering = if (enterFrom.Position - ride.chassis.Position).Magnitude < 80 then 1 else 0
			end
		elseif camera then
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.Touch and not processed and DriveController.ride then
			touching = input
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == touching then
			touching = nil
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not DriveController.ride or Store.get("GarageOpen") then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
				turn(input.Delta.X, input.Delta.Y)
			else
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			end
		elseif input == touching then
			turn(input.Delta.X, input.Delta.Y)
		end
	end)
	RunService:BindToRenderStep("DeliveryRushCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return FollowCamera
