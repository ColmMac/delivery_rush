--!strict
-- Slow day and night. Street lamps near the camera get real lights from a small pool after dark.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DayCycle = require(ReplicatedStorage:WaitForChild("Shared").DayCycle)
local Audio = require(script.Parent.Parent.Audio)
local Kit = require(script.Parent.Parent.UI.Kit)

local DayNight = {}
DayNight.darkness = 0

local POOL = if Kit.touch then 8 else 14
local LAMP_HEAD = CFrame.new(0, 15.4, -5.2)
local NIGHT = { Ambient = Color3.fromRGB(74, 80, 112), OutdoorAmbient = Color3.fromRGB(70, 80, 120), Brightness = 1.1 }

function DayNight.start()
	local day = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness }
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
		light.Angle, light.Range, light.Shadows = 120, 38, false
		light.Color = Color3.fromRGB(255, 214, 150)
		light.Brightness = 0
		light.Parent = part
		part.Parent = folder
		pool[i], lights[i] = part, light
	end
	folder.Parent = Workspace

	local heads: { CFrame } = {}
	task.spawn(function()
		local city = Workspace:WaitForChild("City")
		for _, group in city:GetChildren() do
			for _, model in group:GetChildren() do
				if model:GetAttribute("Asset") == "StreetLamp" then
					table.insert(heads, (model:GetAttribute("Base") :: CFrame) * LAMP_HEAD)
				end
			end
		end
	end)

	task.spawn(function()
		while true do
			local hour = DayCycle.hour(Workspace:GetServerTimeNow() + (Workspace:GetAttribute("ClockOffset") or 0)) -- offset is a Studio test tool
			local dark = DayCycle.darkness(hour)
			DayNight.darkness = dark
			Audio.setNight(dark)
			Lighting.ClockTime = hour
			Lighting.Ambient = day.Ambient:Lerp(NIGHT.Ambient, dark)
			Lighting.OutdoorAmbient = day.OutdoorAmbient:Lerp(NIGHT.OutdoorAmbient, dark)
			Lighting.Brightness = day.Brightness + (NIGHT.Brightness - day.Brightness) * dark
			local camera = Workspace.CurrentCamera
			for _, light in lights do
				light.Brightness = 3.2 * dark
			end
			if dark > 0.02 and camera then
				local focus = camera.CFrame.Position + camera.CFrame.LookVector * 45
				local near = {}
				for _, head in heads do
					local offset = head.Position - focus
					local d = offset.X * offset.X + offset.Z * offset.Z
					if d < 230 * 230 then
						table.insert(near, { head, d } :: { any })
					end
				end
				table.sort(near, function(a, b)
					return a[2] < b[2]
				end)
				for i, part in pool do
					if near[i] then
						part.CFrame = near[i][1]
					end
				end
			end
			task.wait(0.4)
		end
	end)
end

return DayNight
