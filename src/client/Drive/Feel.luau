--!strict
--[[
	What driving feels like beyond the physics: knocks, landings, drifts, nitro, wind and gamepad rumble.
	Reads DriveController and reacts; it never changes how the car handles.
]]
local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local StyleConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").DeliveryConfig).Style
local Audio = require(script.Parent.Parent.Audio)
local Juice = require(script.Parent.Parent.UI.Juice)
local Kit = require(script.Parent.Parent.UI.Kit)
local Store = require(script.Parent.Parent.Store)
local DriveController = require(script.Parent.DriveController)
local FollowCamera = require(script.Parent.FollowCamera)
local C = Kit.Color

local Feel = {}
local calm = false -- the player asked their device for less motion
local rumble, rumbleUntil = 0, 0
local lastHit = 0

local TIERS = { { 1, "Nice drift!", C.blue }, { 2.2, "Great drift!", C.accent }, { 4, "Amazing drift!", C.amber }, { 6.5, "Legendary drift!", C.red } }

local function shake(amount: number)
	if not calm then
		FollowCamera.shake(amount)
	end
end

local function buzz(strength: number, seconds: number)
	if strength >= rumble or os.clock() > rumbleUntil then
		rumble, rumbleUntil = strength, os.clock() + seconds
	end
end

-- strength: studs per second lost in the knock. Traffic calls this too.
function Feel.impact(strength: number)
	if os.clock() - lastHit < 0.25 then
		return
	end
	lastHit = os.clock()
	local hard = math.clamp(strength / 70, 0, 1)
	Audio.play(if strength > 42 then "Crash" else "Bump", 0.45 + 0.55 * hard)
	shake(0.35 + 1.1 * hard)
	buzz(0.5 + 0.5 * hard, 0.15 + 0.2 * hard)
	local ride = DriveController.ride
	local sparks = ride and ride.chassis:FindFirstChild("Sparks") :: ParticleEmitter?
	if sparks then
		sparks:Emit(math.floor(8 + 22 * hard))
	end
end

function Feel.start()
	calm = GuiService.ReducedMotionEnabled
	local gui = Kit.screen("Feel", 9)
	local meter = Kit.new("Frame", {
		Name = "Drift",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.7),
		Size = UDim2.fromOffset(220, 46),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	}, { Kit.scale() })
	local words = Kit.new(
		"TextLabel",
		{ Name = "Words", Size = UDim2.new(1, 0, 0, 30), TextSize = 24, Font = Kit.Black, Parent = meter },
		{ Kit.new("UIStroke", { Color = C.bg, Thickness = 3 }) }
	)
	local bar, fill = Kit.bar({ Name = "Bar", Position = UDim2.new(0, 30, 0, 34), Size = UDim2.new(1, -60, 0, 6), Parent = meter }, C.blue)
	bar.BackgroundTransparency = 0.3

	local velocity: Vector3? = nil
	local falling, drift, quiet, wasBoosting = 0, 0, 0, false
	local lines = 0

	local function endDrift()
		local best = nil
		for _, tier in TIERS do
			if drift >= tier[1] :: number then
				best = tier
			end
		end
		if best then
			Juice.shout(best[2] :: string, best[3] :: Color3, 30)
			Audio.play("Streak", 0.8, 0.9 + 0.12 * (table.find(TIERS, best) :: number))
		end
		drift = 0
		meter.Visible = false
	end

	DriveController.onChanged(function(ride)
		velocity, falling, drift, wasBoosting = nil, 0, 0, false
		meter.Visible = false
		if ride then
			Audio.play("Door")
		end
	end)

	RunService.PreSimulation:Connect(function(dt)
		local ride = DriveController.ride
		if not ride or ride.chassis.Anchored then
			velocity = nil
			return
		end
		local now = ride.chassis.AssemblyLinearVelocity
		local tele = DriveController.telemetry
		if velocity then
			local change = now - velocity
			-- brakes and tyres can manage about 2 studs/s in a frame; more than this is a wall
			local flat = Vector3.new(change.X, 0, change.Z).Magnitude
			if flat > 9 + 90 * dt and flat < 400 then
				Feel.impact(flat)
			end
		end
		velocity = now

		if tele.grounded == 0 then
			falling = math.max(falling, -now.Y)
		elseif falling > 0 then
			if falling > 14 then
				local force = math.clamp(falling / 60, 0.25, 1)
				Audio.play("Landing", force)
				shake(0.6 * force)
				buzz(force, 0.15)
			end
			falling = 0
		end

		local speed = tele.forwardSpeed
		local sliding = tele.grounded > 0 and math.abs(tele.sideSpeed) > StyleConfig.MinSide and speed > StyleConfig.MinSpeed
		if sliding then
			drift += dt
			quiet = 0
		elseif drift > 0 then
			quiet += dt
			if quiet > 0.35 then -- a wobble does not end the drift
				endDrift()
			end
		end
		if drift > 0.45 then
			local goal, color = TIERS[1][1] :: number, C.text
			for i, tier in TIERS do
				if drift >= tier[1] :: number then
					color = tier[3] :: Color3
					goal = (TIERS[i + 1] or tier)[1] :: number
				end
			end
			meter.Visible = true
			words.Text = string.format("DRIFT  %.1fs", drift)
			words.TextColor3 = color
			fill.BackgroundColor3 = color
			fill.Size = UDim2.fromScale(math.clamp(drift / goal, 0, 1), 1)
		end

		if DriveController.nitroActive ~= wasBoosting then
			wasBoosting = DriveController.nitroActive
			if wasBoosting then
				Audio.play("NitroStart")
				shake(0.35)
				buzz(0.6, 0.2)
			end
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		local ride = DriveController.ride
		local speed = if ride then math.abs(DriveController.telemetry.forwardSpeed) else 0
		local top = if ride then ride.stats.topSpeed else 1
		local goal = if calm or not ride then 0 elseif DriveController.nitroActive then 1 else math.clamp((speed / top - 0.82) / 0.18, 0, 1) * 0.45
		lines += (goal - lines) * math.min(1, dt * 6)
		Juice.speedLines(lines, dt)
		if ride and wasBoosting then
			shake(0.9 * dt)
		end
		if UserInputService.GamepadEnabled then
			local strength = if os.clock() < rumbleUntil then rumble elseif drift > 0.2 then 0.18 elseif wasBoosting then 0.22 else 0
			pcall(function()
				HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, strength)
			end)
		end
	end)

	Store.on("NearMiss", function(combo)
		Audio.play("Whoosh", math.min(1.3, 0.8 + 0.1 * combo), 0.95 + 0.07 * math.min(combo, 6))
	end)
end

return Feel
