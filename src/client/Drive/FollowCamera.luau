--!strict
-- Chase camera: eases behind the car, widens with speed, can be orbited with right-drag / touch / stick.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local VehicleGeometry = require(ReplicatedStorage:WaitForChild("Shared").VehicleGeometry)
local DriveController = require(script.Parent.DriveController)
local Input = require(script.Parent.Input)

local FollowCamera = {}

local yaw, orbit, orbitPitch, lastOrbit = 0, 0, 0, 0
local fov = 70
local reach = 0 -- current distance behind the car; pulled in by walls, eased back out
local shake = 0
local cityParams: RaycastParams? = nil
local touching: InputObject? = nil

local function headingOf(cf: CFrame): number
	return math.atan2(-cf.LookVector.X, -cf.LookVector.Z)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function turn(dx: number, dy: number)
	orbit = wrap(orbit - dx * 0.006)
	orbitPitch = math.clamp(orbitPitch + dy * 0.004, -0.25, 0.7)
	lastOrbit = os.clock()
end

local function obstacles(): RaycastParams
	local params = cityParams
	if not params then
		params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { Workspace:FindFirstChild("City") :: Instance }
		cityParams = params
	end
	return params :: RaycastParams
end

local function update(dt: number)
	local ride = DriveController.ride
	local camera = Workspace.CurrentCamera
	if not ride or not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local cf = ride.chassis.CFrame
	local speed = DriveController.telemetry.forwardSpeed
	local fraction = math.clamp(math.abs(speed) / 170, 0, 1)

	if UserInputService.GamepadEnabled then
		for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if state.KeyCode == Enum.KeyCode.Thumbstick2 and state.Position.Magnitude > 0.2 then
				turn(state.Position.X * 500 * dt, -state.Position.Y * 300 * dt)
			end
		end
	end
	if os.clock() - lastOrbit > 1.2 and math.abs(speed) > 8 then
		local ease = 1 - math.exp(-3 * dt)
		orbit -= orbit * ease
		orbitPitch -= orbitPitch * ease
	end

	-- trailing the heading slightly makes corners and drifts readable
	yaw = wrap(yaw + wrap(headingOf(cf) - yaw) * (1 - math.exp(-6.5 * dt)))
	local g = VehicleGeometry[ride.id]
	local distance = g.length * 1.25 + 3 + fraction * 3.5
	local behind = if Input.lookBack() then math.pi else 0
	-- tall bodies need a higher viewpoint or they hide the road
	local focus = cf.Position + Vector3.new(0, math.max(3.4, (g.cargo[2] - 3) * 0.85), 0)
	local rotation = CFrame.Angles(0, yaw + orbit + behind, 0) * CFrame.Angles(-0.2 - orbitPitch, 0, 0)
	local direction = rotation * Vector3.zAxis

	local hit = Workspace:Raycast(focus, direction * distance * 1.05, obstacles())
	local clear = if hit then math.max(5, hit.Distance - 0.8) else distance
	-- in at once so walls never fill the screen, out gently so passing a lamp post does not jolt
	reach = if clear < reach then clear else reach + (clear - reach) * (1 - math.exp(-5 * dt))
	local position = focus + direction * reach
	local view = CFrame.lookAt(position, focus + rotation * Vector3.new(0, 0, -8))
	if shake > 0.01 then
		local t = os.clock() * 26
		view *= CFrame.Angles(math.noise(t, 1) * shake * 0.05, math.noise(t, 2) * shake * 0.04, math.noise(t, 3) * shake * 0.05)
		shake *= math.exp(-6 * dt)
	end
	camera.CFrame = view
	local goal = 68 + fraction * 16 + (if DriveController.nitroActive then 9 else 0)
	fov += (goal - fov) * (1 - math.exp(-5 * dt))
	camera.FieldOfView = fov
end

function FollowCamera.start()
	DriveController.onChanged(function(ride)
		local camera = Workspace.CurrentCamera
		if ride then
			yaw = headingOf(ride.chassis.CFrame)
			orbit, orbitPitch, reach, shake = 0, 0, 0, 0
		elseif camera then
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
		end
	end)
	DriveController.onImpact(function(lost)
		if not GuiService.ReducedMotionEnabled then
			shake = math.clamp(lost / 40, 0.2, 1.2)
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
		if not DriveController.ride then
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
