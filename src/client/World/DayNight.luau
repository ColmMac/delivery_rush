--!strict
-- Slow day and night. Street lamps and floodlights near the camera get real lights from a small pool after dark.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DayCycle = require(ReplicatedStorage:WaitForChild("Shared").DayCycle)
local RaceTrack = require(ReplicatedStorage.Shared.RaceTrack)
local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local CityModels = require(script.Parent.CityModels)
local Quality = require(script.Parent.Quality)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Parent.UI.Kit)

local DayNight = {}
DayNight.darkness = 0

local POOL = if Kit.touch then 8 else 14
local CUTSCENE_HOUR = 16.4 -- a low sun
local LAMP_HEAD = CFrame.new(0, 15.9, -5.4)
type Lamp = { angle: number, range: number, brightness: number, color: Color3, reach: number } -- reach: from the camera, in studs
local STREET: Lamp = { angle = 120, range = 38, brightness = 3.2, color = Color3.fromRGB(255, 214, 150), reach = 230 }
-- The masts along the speedway are too tall for a light of their own to get down to the track, so it hangs over the middle
local FLOOD: Lamp = { angle = 150, range = 60, brightness = 0.9, color = Color3.fromRGB(235, 241, 255), reach = 400 }
local FLOOD_HEIGHT, FLOOD_EVERY = 30, 52
local NIGHT = { Ambient = Color3.fromRGB(122, 128, 168), OutdoorAmbient = Color3.fromRGB(118, 130, 178), Brightness = 2, Exposure = 0.45 }

-- The player's own headlights. They live on the car, so each new car gets its own.
local function headlights(chassis: BasePart, on: boolean)
	local lamp = chassis:FindFirstChild("Headlights")
	if not lamp and on then
		local new = Instance.new("Attachment")
		new.Name = "Headlights"
		new.CFrame = CFrame.new(0, 0, -chassis.Size.Z / 2) * CFrame.Angles(math.rad(-6), 0, 0)
		local beam = Instance.new("SpotLight")
		beam.Name = "Beam"
		beam.Face, beam.Angle, beam.Range = Enum.NormalId.Front, 74, 60
		beam.Color, beam.Brightness, beam.Shadows = Color3.fromRGB(255, 240, 212), 3.4, false
		beam.Parent = new
		new.Parent = chassis
	elseif lamp then
		(lamp:FindFirstChild("Beam") :: SpotLight).Enabled = on
	end
end

function DayNight.start()
	local day =
		{ Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness, Exposure = Lighting.ExposureCompensation }
	local folder = Instance.new("Folder")
	folder.Name = "LampLights"
	local pool: { BasePart } = {}
	local lights: { SpotLight } = {}
	for i = 1, POOL do
		local part = Instance.new("Part")
		part.Name = "Lamp"
		part.Size = Vector3.one
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Brightness, light.Shadows = 0, false
		light.Parent = part
		part.Parent = folder
		pool[i], lights[i] = part, light
	end
	folder.Parent = Workspace

	local heads: { { at: CFrame, lamp: Lamp } } = {}
	CityModels.each("StreetLamp", function(model)
		table.insert(heads, { at = (model:GetAttribute("Base") :: CFrame) * LAMP_HEAD, lamp = STREET })
	end, true)
	CityModels.each("TownLamp", function(model)
		table.insert(heads, { at = (model:GetAttribute("Base") :: CFrame) * CFrame.new(0, 11.4, 0), lamp = STREET })
	end, true)
	for s = 0, RaceTrack.Length - FLOOD_EVERY / 2, FLOOD_EVERY do
		local x, z = RaceTrack.at(s, 0)
		table.insert(heads, { at = CFrame.new(x, FLOOD_HEIGHT, z), lamp = FLOOD })
	end
	local shining: { Lamp } = table.create(POOL, STREET)

	task.spawn(function()
		while true do
			local hour = DayCycle.hour(Workspace:GetServerTimeNow() + (Workspace:GetAttribute("ClockOffset") or 0)) -- offset is a Studio test tool
			if Store.get("Cutscene") or Store.get("Filming") then
				hour = CUTSCENE_HOUR -- the opening and the trailer always play in the same light
			end
			local dark = DayCycle.darkness(hour)
			DayNight.darkness = dark
			Audio.setNight(dark)
			Lighting.ClockTime = hour
			Lighting.Ambient = day.Ambient:Lerp(NIGHT.Ambient, dark)
			Lighting.OutdoorAmbient = day.OutdoorAmbient:Lerp(NIGHT.OutdoorAmbient, dark)
			Lighting.Brightness = day.Brightness + (NIGHT.Brightness - day.Brightness) * dark
			Lighting.ExposureCompensation = day.Exposure + (NIGHT.Exposure - day.Exposure) * dark
			local ride = DriveController.ride
			if ride then
				headlights(ride.chassis, dark > 0.15)
			end
			local camera = Workspace.CurrentCamera
			if dark > 0.02 and camera then
				local focus = camera.CFrame.Position + camera.CFrame.LookVector * 45
				local near = {}
				for _, head in heads do
					local offset = head.at.Position - focus
					local d = offset.X * offset.X + offset.Z * offset.Z
					if d < head.lamp.reach ^ 2 then
						table.insert(near, { head, d } :: { any })
					end
				end
				table.sort(near, function(a, b)
					return a[2] < b[2]
				end)
				for i, part in pool do
					if near[i] then
						part.CFrame, shining[i] = near[i][1].at, near[i][1].lamp
					end
				end
			end
			for i, light in lights do
				local lamp = shining[i]
				light.Angle, light.Range, light.Color, light.Brightness = lamp.angle, lamp.range, lamp.color, lamp.brightness * dark
				light.Enabled = dark > 0 and i <= POOL / 2 ^ Quality.level
			end
			task.wait(0.4)
		end
	end)
end

return DayNight
