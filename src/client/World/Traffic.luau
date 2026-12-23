--!strict
--[[
	Ambient traffic, simulated only on this client. Hit a car and it is punted away while you lose
	speed (which also hurts fragile parcels); skim past one quickly and you earn nitro.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TrafficPaths = require(ReplicatedStorage:WaitForChild("Shared").TrafficPaths)
local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)

local Quality = require(script.Parent.Quality)

local Traffic = {}
local MODELS = { "ParkedCoral", "ParkedNavy", "ParkedCream", "ParkedVan" }
local DRAW, HIT_LONG, HIT_WIDE, MISS_WIDE = 520, 14, 6.6, 11
local RESPAWN = 7

type Car =
	{ model: Model, loop: TrafficPaths.Loop, index: number, visible: boolean, hitAt: number, from: CFrame, fling: Vector3, near: boolean, missAt: number }
local cars: { Car } = {}
local combo, comboAt = 0, 0

local function strike(car: Car, cf: CFrame, ride: DriveController.Ride)
	local chassis = ride.chassis
	local v = chassis.AssemblyLinearVelocity
	car.hitAt, car.from = os.clock(), cf
	car.fling = Vector3.new(v.X, 0, v.Z) * 0.9 + Vector3.new(0, 26 + v.Magnitude * 0.18, 0)
	chassis.AssemblyLinearVelocity = Vector3.new(v.X * 0.6, v.Y, v.Z * 0.6)
	combo = 0
	if v.Magnitude < 40 then
		Audio.play("Crash", 0.6, 0.95 + math.random() * 0.15) -- harder hits already sound through DriveController.onImpact
	end
end

local function interact(car: Car, cf: CFrame)
	local ride = DriveController.ride
	if not ride or ride.chassis.Anchored then
		return
	end
	local offset = cf:PointToObjectSpace(ride.chassis.Position)
	local along, wide = math.abs(offset.Z), math.abs(offset.X)
	local speed = math.abs(DriveController.telemetry.forwardSpeed)
	if along < HIT_LONG and wide < HIT_WIDE then
		if speed > 12 then
			strike(car, cf, ride)
		end
		car.near = false
	elseif along < HIT_LONG and wide < MISS_WIDE and speed > 60 then
		car.near = true
	elseif car.near and along > HIT_LONG then
		car.near = false
		if os.clock() - car.missAt > 3 then
			car.missAt = os.clock()
			combo = if os.clock() - comboAt < 6 then combo + 1 else 1
			comboAt = os.clock()
			DriveController.addNitro(0.1 + 0.03 * math.min(combo, 5))
			Store.set("NearMiss", combo)
			Audio.play("NearMiss", 1, 1 + 0.06 * math.min(combo, 6))
		end
	end
end

function Traffic.start()
	local folder = Instance.new("Folder")
	folder.Name = "Traffic"
	folder.Parent = Workspace
	local props = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Props")
	for i, loop in TrafficPaths.Loops do
		for k = 1, loop.plan.cars do
			local model = props:WaitForChild(MODELS[(i + k) % #MODELS + 1]):Clone() :: Model
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
				end
			end
			table.insert(cars, {
				model = model,
				loop = loop,
				index = k,
				visible = false,
				hitAt = -100,
				from = CFrame.identity,
				fling = Vector3.zero,
				near = false,
				missAt = 0,
			})
		end
	end
	RunService.PreSimulation:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local clock = Workspace:GetServerTimeNow()
		for _, car in cars do
			local x, z, heading = TrafficPaths.at(car.loop, (TrafficPaths.progress(car.loop, car.index, clock)))
			local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, heading, 0)
			local since = os.clock() - car.hitAt
			local show = (cf.Position - eye).Magnitude < DRAW * (1 - 0.25 * Quality.level)
			if since < RESPAWN then
				show = since < 1.6
				local t = since
				cf = car.from * CFrame.Angles(t * 4, t * 3, t * 2)
				cf = cf.Rotation + car.from.Position + car.fling * t - Vector3.new(0, 45 * t * t, 0)
			end
			if show ~= car.visible then
				car.visible = show
				car.model.Parent = if show then folder else nil
			end
			if show then
				car.model:PivotTo(cf)
				if since >= RESPAWN then
					interact(car, cf)
				end
			end
		end
	end)
end

return Traffic
