--!strict
-- Rain: falling streaks around the camera, a greyer sky and a soft hiss. Grip changes in DriveController.
-- In winter a little snow falls whenever it is not raining.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Audio = require(script.Parent.Parent.Audio)
local Here = require(script.Parent.Here)
local Quality = require(script.Parent.Quality)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Parent.UI.Kit)
local Workshop = require(script.Parent.Workshop)

local Weather = {}

function Weather.start()
	local cloud = Instance.new("Part")
	cloud.Name = "RainCloud"
	cloud.Size = Vector3.new(110, 1, 110)
	cloud.Transparency = 1
	cloud.Anchored = true
	cloud.CanCollide, cloud.CanQuery, cloud.CanTouch = false, false, false
	local rain = Instance.new("ParticleEmitter")
	rain.Texture = "rbxasset://textures/particles/smoke_main.dds"
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.Speed = NumberRange.new(95, 115)
	rain.Lifetime = NumberRange.new(0.45)
	rain.Size = NumberSequence.new(0.5)
	rain.Squash = NumberSequence.new(2.4)
	rain.Transparency = NumberSequence.new(0.45)
	rain.Color = ColorSequence.new(Color3.fromRGB(200, 220, 240))
	rain.Enabled = false
	rain.Parent = cloud
	local snow = Instance.new("ParticleEmitter")
	snow.Name = "Snow"
	snow.Texture = "rbxasset://textures/particles/smoke_main.dds"
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Speed = NumberRange.new(5, 8)
	snow.SpreadAngle = Vector2.new(25, 25)
	snow.Lifetime = NumberRange.new(5, 7)
	snow.Size = NumberSequence.new(0.28, 0.2)
	snow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.15), NumberSequenceKeypoint.new(1, 0.4) })
	snow.Color = ColorSequence.new(Color3.fromRGB(240, 246, 252))
	snow.LightInfluence = 0.7
	snow.Enabled = Workspace:GetAttribute("Winter") == true
	snow.Parent = cloud
	Workspace:GetAttributeChangedSignal("Winter"):Connect(function()
		snow.Enabled = Workspace:GetAttribute("Winter") == true and not rain.Enabled
	end)
	Quality.onChanged(function(level)
		rain.Rate = 420 / 2 ^ level
		snow.Rate = (if Kit.touch then 45 else 90) / 2 ^ level
	end)
	cloud.Parent = Workspace

	local hiss = Audio.create("Rain", cloud)
	local volume = hiss.Volume
	local atmosphere = Lighting:WaitForChild("Atmosphere") :: Atmosphere
	local grade = Lighting:WaitForChild("Grade") :: ColorCorrectionEffect
	local country = { Density = atmosphere.Density, Color = atmosphere.Color, Haze = atmosphere.Haze }
	local city = { Density = 0.35, Color = Color3.fromRGB(196, 203, 208), Haze = 2 } -- the ends of the avenues fade away
	local wet = { Density = 0.4, Color = Color3.fromRGB(150, 164, 180), Haze = 2.4 }
	local clearGrade = { Saturation = grade.Saturation, Brightness = grade.Brightness }
	local info = TweenInfo.new(4)

	local raining = false
	local function air()
		TweenService:Create(atmosphere, info, if raining then wet elseif Here.map.id == "Manhaven" then city else country):Play()
	end
	Here.on(air)
	Store.on("TownEvent", function(event)
		local now = event and event.kind == "Rain" or false
		if now == raining then
			return
		end
		raining = now
		rain.Enabled = now
		snow.Enabled = Workspace:GetAttribute("Winter") == true and not now
		air()
		TweenService:Create(grade, info, if now then { Saturation = -0.12, Brightness = -0.05 } else clearGrade):Play()
		if now and hiss.SoundId ~= "" then
			hiss.Volume = volume
			hiss:Play()
		elseif not now then
			hiss:Stop()
		end
	end)
	RunService.PreRender:Connect(function()
		local camera = Workspace.CurrentCamera
		if (raining or snow.Enabled) and camera and not Workshop.isOpen() then -- none falls in the garage
			local look = camera.CFrame.LookVector
			cloud.Position = camera.CFrame.Position + Vector3.new(look.X * 40, 32, look.Z * 40)
		end
	end)
end

return Weather
