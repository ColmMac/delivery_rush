--!strict
-- The night shift: the sun goes down, street lamps and headlights come on, and windows light up.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local VehicleGeometry = require(Shared.VehicleGeometry)
local Store = require(script.Parent.Parent.Store)

local Night = { amount = 0 } -- 0 day, 1 night
local LAMPS, REACH = 12, 260 -- real lights near the camera; the rest only glow
local WARM = Color3.fromRGB(255, 214, 150)
local FADE = 6 -- seconds from day to night
local LIT = 0.4 -- share of windows with someone home

local NIGHT = {
	Ambient = Color3.fromRGB(72, 80, 118),
	OutdoorAmbient = Color3.fromRGB(82, 94, 142),
	Brightness = 1.1,
	ColorShift_Top = Color3.fromRGB(10, 14, 40),
}

function Night.start()
	local city = Workspace:WaitForChild("City")
	local vehicles = Workspace:WaitForChild("Vehicles")
	local day =
		{ Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness, ColorShift_Top = Lighting.ColorShift_Top }
	local dayTime = Lighting.ClockTime
	local night = false

	-- street lamps: a few real lights that move to whichever lamps are closest
	local lamps: { [BasePart]: true } = {}
	local windows: { [BasePart]: { material: Enum.Material, color: Color3 } } = {}
	local function lightWindow(part: BasePart)
		if not windows[part] and (math.floor(part.Position.X * 7 + part.Position.Y * 13 + part.Position.Z * 11) % 100) / 100 < LIT then
			windows[part] = { material = part.Material, color = part.Color }
			part.Material, part.Color = Enum.Material.Neon, WARM
		end
	end
	local function found(item: Instance)
		if item:IsA("BasePart") then
			if item.Name == "Glow" then
				lamps[item] = true
			elseif item.Name == "Glass" and night then
				lightWindow(item)
			end
		end
	end
	city.DescendantAdded:Connect(found)
	city.DescendantRemoving:Connect(function(item)
		lamps[item :: any] = nil
		windows[item :: any] = nil
	end)
	for _, item in city:GetDescendants() do
		found(item)
	end

	local lights: { { part: Part, light: SpotLight } } = {}
	for i = 1, LAMPS do
		local part = Instance.new("Part")
		part.Name = "LampLight"
		part.Size = Vector3.one * 0.2
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 130
		light.Range = 34
		light.Color = WARM
		light.Enabled = false
		light.Parent = part
		part.Parent = Workspace
		lights[i] = { part = part, light = light }
	end

	local beams: { [Instance]: SpotLight } = {}
	local function headlights()
		for model, beam in beams do
			if not model.Parent or not beam.Parent then
				beams[model] = nil
			end
		end
		for _, model in vehicles:GetChildren() do
			local chassis = model:FindFirstChild("Chassis") :: BasePart?
			local g = (VehicleGeometry :: any)[model:GetAttribute("VehicleId") or ""]
			if chassis and g and not beams[model] then
				local at = Instance.new("Attachment")
				at.Name = "Headlights"
				at.CFrame = chassis.CFrame:ToObjectSpace(
					(model :: Model):GetPivot() * CFrame.new(0, g.clearance + 1.4, g.front - 0.2) * CFrame.Angles(math.rad(-5), 0, 0)
				)
				local beam = Instance.new("SpotLight")
				beam.Face = Enum.NormalId.Front
				beam.Angle = 75
				beam.Range = 60
				beam.Color = Color3.fromRGB(255, 244, 220)
				beam.Parent = at
				at.Parent = chassis
				beams[model] = beam
			end
		end
		for _, beam in beams do
			beam.Brightness = 5 * Night.amount
			beam.Enabled = Night.amount > 0.3
		end
	end

	local function nearest()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position + camera.CFrame.LookVector * 40
		local close = {}
		for lamp in lamps do
			local d = (lamp.Position - eye).Magnitude
			if d < REACH then
				table.insert(close, { lamp = lamp, d = d })
			end
		end
		table.sort(close, function(a, b)
			return a.d < b.d
		end)
		for i, item in lights do
			local spot = close[i]
			item.light.Enabled = spot ~= nil and Night.amount > 0.3
			item.light.Brightness = 3 * Night.amount
			if spot then
				item.part.Position = spot.lamp.Position
			end
		end
	end

	local function apply()
		local a = Night.amount
		-- through sunset on the way in, and back the same way
		Lighting.ClockTime = dayTime + (21.6 - dayTime) * a
		Lighting.Brightness = day.Brightness + (NIGHT.Brightness - day.Brightness) * a
		Lighting.Ambient = day.Ambient:Lerp(NIGHT.Ambient, a)
		Lighting.OutdoorAmbient = day.OutdoorAmbient:Lerp(NIGHT.OutdoorAmbient, a)
		Lighting.ColorShift_Top = day.ColorShift_Top:Lerp(NIGHT.ColorShift_Top, a)
	end

	local function setWindows(on: boolean)
		if on then
			local done = 0
			for _, item in city:GetDescendants() do
				if not night then
					break
				end
				if item.Name == "Glass" and item:IsA("BasePart") then
					lightWindow(item)
					done += 1
					if done % 80 == 0 then -- windows come on a few at a time
						task.wait()
					end
				end
			end
		end
		if not night then
			for part, was in windows do
				part.Material, part.Color = was.material, was.color
			end
			windows = {}
		end
	end

	Store.on("TownEvent", function(event)
		local on = event and event.kind == "NightShift" or false
		if on ~= night then
			night = on
			setWindows(on)
		end
	end)
	local sinceLights = 0
	RunService.Heartbeat:Connect(function(dt)
		local goal = if night then 1 else 0
		if Night.amount ~= goal then
			Night.amount = math.clamp(Night.amount + (if night then dt else -dt) / FADE, 0, 1)
			apply()
			sinceLights = 1
		end
		sinceLights += dt
		if sinceLights > 0.3 and (Night.amount > 0 or next(beams)) then
			sinceLights = 0
			nearest()
			headlights()
			if Night.amount == 0 then
				for _, beam in beams do
					(beam.Parent :: Instance):Destroy()
				end
				beams = {}
			end
		end
	end)
end

return Night
