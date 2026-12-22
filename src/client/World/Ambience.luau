--!strict
-- Small moving things that make the town feel alive: traffic lights, the big wheel, the lighthouse and fountains.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TrafficSignals = require(ReplicatedStorage:WaitForChild("Shared").TrafficSignals)
local CityModels = require(script.Parent.CityModels)
local DayNight = require(script.Parent.DayNight)
local Quality = require(script.Parent.Quality)

local Ambience = {}
local LAMPS = {
	LampRed = { light = "Red", on = Color3.fromRGB(255, 60, 48), off = Color3.fromRGB(78, 30, 28) },
	LampAmber = { light = "Amber", on = Color3.fromRGB(255, 176, 40), off = Color3.fromRGB(84, 62, 26) },
	LampGreen = { light = "Green", on = Color3.fromRGB(50, 230, 120), off = Color3.fromRGB(24, 72, 46) },
}
local WHEEL_HUB, WHEEL_SPEED, WHEEL_RANGE = CFrame.new(0, 31, 0), 0.09, 650

local function setLamps(model: Instance, state: string)
	for _, part in model:GetChildren() do
		local lamp = LAMPS[part.Name]
		if lamp and part:IsA("BasePart") then
			local on = lamp.light == state
			part.Color = if on then lamp.on else lamp.off
			part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

local function runSignals(models: { Instance })
	local shown: { [string]: string } = {}
	local refresh = 0
	while true do
		local now = Workspace:GetServerTimeNow()
		refresh += 1
		for _, axis in { "NS", "EW" } do
			local state = TrafficSignals.state(axis, now)
			-- repeat now and then for lights that have only just streamed in
			if state ~= shown[axis] or refresh % 12 == 0 then
				shown[axis] = state
				for _, model in models do
					if model:GetAttribute("Axis") == axis then
						setLamps(model, state)
					end
				end
			end
		end
		task.wait(0.2)
	end
end

local function runWheel(model: Model)
	local hub = (model:GetAttribute("Base") :: CFrame) * WHEEL_HUB
	local inverse = hub:Inverse()
	local rest: { [BasePart]: CFrame } = {}
	local acc = 0
	local connection
	connection = RunService.PreRender:Connect(function(dt)
		if not model.Parent then
			connection:Disconnect() -- streamed out; a new copy gets its own
			return
		end
		acc += dt
		local camera = Workspace.CurrentCamera
		if acc < 1 / 30 or not camera or (camera.CFrame.Position - hub.Position).Magnitude > WHEEL_RANGE then
			return
		end
		acc = 0
		local spin = CFrame.Angles(0, 0, (Workspace:GetServerTimeNow() * WHEEL_SPEED) % (2 * math.pi))
		local parts, frames = {}, {}
		for _, part in model:GetChildren() do
			local spins, cabin = part.Name == "WheelSpin", part.Name == "WheelCabin"
			if (spins or cabin) and part:IsA("BasePart") then
				local home = rest[part]
				if not home then
					home = inverse * part.CFrame
					rest[part] = home
				end
				table.insert(parts, part)
				-- cabins ride round but stay level
				table.insert(
					frames,
					if spins
						then hub * spin * home
						else hub * (CFrame.new((spin * CFrame.new(home.X, home.Y + 4, 0)).Position + Vector3.new(0, -4, home.Z)) * home.Rotation)
				)
			end
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

local function lighthouse(model: Model)
	local top = (model:GetAttribute("Base") :: CFrame) * CFrame.new(0, 57, 0)
	local beam = Instance.new("Part")
	beam.Name = "LighthouseBeam"
	beam.Size = Vector3.new(5, 3, 420)
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(255, 240, 200)
	beam.Transparency = 1
	beam.Anchored = true
	beam.CanCollide, beam.CanTouch, beam.CanQuery, beam.CastShadow = false, false, false, false
	beam.Parent = Workspace
	RunService.PreRender:Connect(function()
		local dark = DayNight.darkness
		beam.Transparency = 1 - 0.16 * dark
		if dark > 0 then
			beam.CFrame = top * CFrame.Angles(0, Workspace:GetServerTimeNow() * 0.5 % (2 * math.pi), 0)
		end
	end)
end

local function fountain(model: Model)
	local jet = Instance.new("Part") -- the spray stops on slow devices
	jet.Name = "FountainJet"
	jet.Size = Vector3.one
	jet.Transparency = 1
	jet.Anchored = true
	jet.CanCollide, jet.CanTouch, jet.CanQuery, jet.CastShadow = false, false, false, false
	jet.CFrame = (model:GetAttribute("Base") :: CFrame) * CFrame.new(0, 11.5, 0)
	local spray = Instance.new("ParticleEmitter")
	spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
	spray.EmissionDirection = Enum.NormalId.Top
	spray.Color = ColorSequence.new(Color3.fromRGB(214, 238, 250))
	spray.Rate, spray.Lifetime, spray.Speed = 16, NumberRange.new(0.9, 1.2), NumberRange.new(11, 14)
	spray.SpreadAngle = Vector2.new(16, 16)
	spray.Acceleration = Vector3.new(0, -34, 0)
	spray.Size = NumberSequence.new(0.8, 1.6)
	spray.Transparency = NumberSequence.new(0.35, 1)
	spray.Parent = jet
	Quality.onChanged(function(level)
		spray.Enabled = level == 0
	end)
	jet.Parent = Workspace
end

function Ambience.start()
	local signals = {}
	CityModels.each("TrafficLight", function(model)
		table.insert(signals, model)
	end)
	CityModels.each("FerrisWheel", runWheel)
	CityModels.each("Lighthouse", lighthouse, true)
	CityModels.each("Fountain", fountain, true)
	task.spawn(runSignals, signals)
end

return Ambience
