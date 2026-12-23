--!strict
-- Chase camera: eases behind the car, widens with speed, can be orbited with right-drag / touch / stick.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local VehicleGeometry = require(ReplicatedStorage:WaitForChild("Shared").VehicleGeometry)
local DriveController = require(script.Parent.DriveController)

local FollowCamera = {}

local yaw, orbit, orbitPitch, lastOrbit = 0, 0, 0, 0
local fov = 70
local touching: InputObject? = nil
local trauma = 0 -- 0-1; the shake grows with its square, so small knocks stay small

function FollowCamera.shake(amount: number)
	trauma = math.min(1, trauma + amount)
end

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
	local focus = cf.Position + Vector3.new(0, 3.4, 0)
	local rotation = CFrame.Angles(0, yaw + orbit, 0) * CFrame.Angles(-0.2 - orbitPitch, 0, 0)
	local offset = rotation * Vector3.new(0, 0, distance)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace:FindFirstChild("City") :: Instance }
	local hit = Workspace:Raycast(focus, offset * 1.05, params)
	if hit then
		offset = offset.Unit * math.max(5, hit.Distance - 0.8)
	end
	local position = focus + offset
	local view = CFrame.lookAt(position, focus + rotation * Vector3.new(0, 0, -8))
	if trauma > 0 then
		trauma = math.max(0, trauma - 1.7 * dt)
		local s, now = trauma * trauma, os.clock() * 22
		view *= CFrame.new(0.9 * s * math.noise(now, 1), 0.9 * s * math.noise(now, 2), 0)
			* CFrame.Angles(0.05 * s * math.noise(now, 3), 0.05 * s * math.noise(now, 4), 0.09 * s * math.noise(now, 5))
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
			orbit, orbitPitch = 0, 0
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
