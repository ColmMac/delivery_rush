--!strict
--[[
	Studio only. Checks, inside the real engine, the things the offline tests can only assume.
	Run it from the server command bar while playing:  workspace:SetAttribute("Dev", "check")
]]
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared.SoundConfig)
local DriveController = require(script.Parent.Drive.DriveController)
local Quality = require(script.Parent.World.Quality)

local SelfTest = {}
local passed, failed = 0, 0

local function report(name: string, ok: boolean, detail: string?)
	if ok then
		passed += 1
		print(`[Check] ok    {name}{if detail then "  (" .. detail .. ")" else ""}`)
	else
		failed += 1
		warn(`[Check] FAIL  {name}{if detail then "  (" .. detail .. ")" else ""}`)
	end
end

local function lowest(model: Instance): number
	local y = math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			y = math.min(y, part.Position.Y - part.Size.Y / 2)
		end
	end
	return y
end

local function first(asset: string): Model?
	for _, group in Workspace.City:GetChildren() do
		for _, model in group:GetChildren() do
			if model:GetAttribute("Asset") == asset then
				return model :: Model
			end
		end
	end
	return nil
end

local function sounds()
	for name, def in SoundConfig do
		local id = if def.id > 0 then `rbxassetid://{def.id}` else def.fallback
		if id == "" then
			print(`[Check] --    sound {name} has no file yet`)
			continue
		end
		local sound = Instance.new("Sound")
		sound.SoundId = id
		sound.Parent = ReplicatedStorage
		local status = Enum.AssetFetchStatus.None
		ContentProvider:PreloadAsync({ sound }, function(_, result)
			status = result
		end)
		report(`sound {name} loads`, status == Enum.AssetFetchStatus.Success, `{id} {status.Name}`)
		sound:Destroy()
	end
end

local function scenery()
	for _, asset in { "StreetLamp", "FerrisWheel", "Lighthouse", "Fountain", "TrafficLight" } do
		local model = first(asset)
		local base = model and model:GetAttribute("Base")
		report(`{asset} is in the town`, model ~= nil and (asset == "TrafficLight" or typeof(base) == "CFrame"))
	end
	local traffic = Workspace:FindFirstChild("Traffic")
	local car = traffic and traffic:FindFirstChildOfClass("Model")
	if car then
		local y = lowest(car)
		report("traffic stands on the road", y > -0.6 and y < 1.2, string.format("lowest point %.2f", y))
	else
		print("[Check] --    no traffic near the camera to measure")
	end
	local walkers = Workspace:FindFirstChild("Pedestrians")
	local walker = walkers and walkers:FindFirstChildOfClass("Model")
	if walker then
		local y = lowest(walker)
		report("pedestrians stand on the pavement", y > 0 and y < 1.4, string.format("lowest point %.2f", y))
	else
		print("[Check] --    no pedestrian near the camera to measure")
	end
end

local function driving()
	local ride = DriveController.ride
	if not ride then
		print("[Check] --    sit in your car and run this again to test driving")
		return
	end
	report("car controls are connected", ride.drive.Parent ~= nil and ride.turn.Parent ~= nil)
	report("all four wheels touch the ground", DriveController.telemetry.grounded == 4, `{DriveController.telemetry.grounded} of 4`)
	report("the car sits level", ride.chassis.CFrame.UpVector.Y > 0.97, string.format("up %.3f", ride.chassis.CFrame.UpVector.Y))
end

local function speed()
	local frames, start, worst = 0, os.clock(), 0
	while os.clock() - start < 5 do
		worst = math.max(worst, RunService.Heartbeat:Wait())
		frames += 1
	end
	local fps = frames / (os.clock() - start)
	report("frame rate over 5 seconds", fps >= 30, string.format("%.0f fps, longest frame %.0f ms, quality level %d", fps, worst * 1000, Quality.level))
	print(string.format("[Check] --    memory %.0f MB", Stats:GetTotalMemoryUsageMb()))
end

function SelfTest.run()
	passed, failed = 0, 0
	print("[Check] ---- client ----")
	for _, group in { scenery, driving, sounds, speed } do
		local ok, message = pcall(group)
		if not ok then
			report("check ran without an error", false, tostring(message))
		end
	end
	print(`[Check] client finished: {passed} passed, {failed} failed`)
	return failed
end

function SelfTest.start()
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("RunCheck"):Connect(function()
			SelfTest.run()
		end)
	end
end

return SelfTest
