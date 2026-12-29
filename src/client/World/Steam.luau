--!strict
-- Steam drifting out of the striped chimneys in Manhaven's streets.
local CityModels = require(script.Parent.CityModels)

local Steam = {}

function Steam.start()
	CityModels.each("SteamStack", function(model)
		if model:FindFirstChild("Steam") then
			return -- it streamed out and came back with its steam
		end
		local at = Instance.new("Part")
		at.Name = "Steam"
		at.Anchored, at.Transparency, at.Size = true, 1, Vector3.new(1.6, 0.2, 1.6)
		at.CanCollide, at.CanTouch, at.CanQuery, at.CastShadow = false, false, false, false
		at.CFrame = (model:GetAttribute("Base") :: CFrame) * CFrame.new(0, 11, 0)
		local steam = Instance.new("ParticleEmitter")
		steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		steam.Rate = 7
		steam.Speed = NumberRange.new(5, 8)
		steam.SpreadAngle = Vector2.new(9, 9)
		steam.Lifetime = NumberRange.new(2.5, 4)
		steam.Rotation, steam.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-20, 20)
		steam.Size = NumberSequence.new(2, 9)
		steam.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.4, 0.75), NumberSequenceKeypoint.new(1, 1) })
		steam.Color = ColorSequence.new(Color3.fromRGB(226, 230, 234))
		steam.Acceleration = Vector3.new(1.5, 0.5, 0)
		steam.Parent = at
		at.Parent = model -- goes when the chimney streams out, and comes back with it
	end)
end

return Steam
