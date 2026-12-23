--!strict
-- Confetti over your car for an on-time delivery, a level or a medal.
local Workspace = game:GetService("Workspace")

local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)
local Quality = require(script.Parent.Quality)

local Celebrate = {}
local COLORS = { Color3.fromRGB(25, 195, 125), Color3.fromRGB(247, 190, 72), Color3.fromRGB(74, 158, 240), Color3.fromRGB(242, 128, 170) }
local GOLD = { Color3.fromRGB(247, 201, 72), Color3.fromRGB(255, 236, 170) }

function Celebrate.burst(colors: { Color3 }, count: number)
	local ride = DriveController.ride
	if not ride or Quality.level >= 2 then
		return
	end
	local part = Instance.new("Part")
	part.Name = "Confetti"
	part.Size = Vector3.new(5, 0.5, 5)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.CFrame = CFrame.new(ride.chassis.Position + Vector3.new(0, 5, 0))
	part.Parent = Workspace
	for _, color in colors do
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(color)
		e.EmissionDirection = Enum.NormalId.Top
		e.SpreadAngle = Vector2.new(48, 48)
		e.Speed, e.Lifetime = NumberRange.new(18, 34), NumberRange.new(0.9, 1.6)
		e.Acceleration = Vector3.new(0, -38, 0)
		e.Drag = 1.2
		e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-260, 260)
		e.Size = NumberSequence.new(1.1, 0.5)
		e.LightEmission = 0.3
		e.Enabled = false
		e.Parent = part
		e:Emit(math.ceil(count / #colors))
	end
	task.delay(2, function()
		part:Destroy()
	end)
end

function Celebrate.start()
	Store.on("Completed", function(result)
		if result.payout.onTime then
			Celebrate.burst(if result.job.modifier == "Golden" then GOLD else COLORS, 48)
		end
	end)
	Store.on("LevelUp", function()
		Celebrate.burst(GOLD, 60)
	end)
	for _, topic in { "ShiftResult", "SprintResult" } do
		Store.on(topic, function(result)
			if result.medal > 0 then
				Celebrate.burst(GOLD, 60)
			end
		end)
	end
end

return Celebrate
