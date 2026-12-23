--!strict
--[[
	Ambient traffic, simulated only on this client. Hit a car and it is punted away while you lose
	speed (which also hurts fragile parcels); skim past one quickly and you earn nitro.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StreetCars = require(Shared.StreetCars)
local StyleConfig = require(Shared.StyleConfig)
local TrafficPaths = require(Shared.TrafficPaths)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleTemplates = require(Shared.VehicleTemplates)
local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)

local Traffic = {}
local SPEED = 34
local WHEELS_SEEN = 130 -- wheels only turn on cars nearer than this
local DRAW, HIT_LONG, HIT_WIDE, MISS_WIDE = 520, 14, 6.6, 11
local RESPAWN, KNOCKED = 7, 2.6 -- seconds until it rejoins traffic, and until the wreck is cleared
local GRAVITY = 60

type Car = {
	model: Model,
	wheels: { { model: Model, rest: CFrame } },
	radius: number,
	loop: TrafficPaths.Loop,
	phase: number,
	visible: boolean,
	hitAt: number,
	from: CFrame,
	fling: Vector3,
	hop: number,
	spin: number,
	near: boolean,
	missAt: number,
}
local cars: { Car } = {}
local combo, comboAt = 0, 0

local function strike(car: Car, cf: CFrame, ride: DriveController.Ride)
	local chassis = ride.chassis
	local v = chassis.AssemblyLinearVelocity
	car.hitAt, car.from = os.clock(), cf
	-- off along the road, spinning flat, with a small hop
	car.fling = Vector3.new(v.X, 0, v.Z) * 0.75
	car.hop = 14 + v.Magnitude * 0.08
	car.spin = (if cf.RightVector:Dot(v) > 0 then 1 else -1) * (2.5 + v.Magnitude * 0.03)
	chassis.AssemblyLinearVelocity = Vector3.new(v.X * 0.6, v.Y, v.Z * 0.6)
	combo = 0
	Audio.play("Late")
end

-- Where a struck car is after `t` seconds: two hops, a slide to a stop, never below the road
local function knocked(car: Car, t: number): CFrame
	local slide = (1 - math.exp(-2.4 * t)) / 2.4
	local first = 2 * car.hop / GRAVITY
	local height = if t < first then car.hop * t - GRAVITY / 2 * t * t else 0
	if t >= first and t < first * 1.4 then
		local u = t - first
		height = math.max(0, car.hop * 0.4 * u - GRAVITY / 2 * u * u)
	end
	local lean = height * 0.05 -- tips over in the air but lands on its wheels
	local flat = car.from.Position + car.fling * slide + Vector3.new(0, height, 0)
	return CFrame.new(flat) * CFrame.Angles(0, car.spin * slide, 0) * car.from.Rotation * CFrame.Angles(lean, 0, -lean)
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
		end
	end
end

-- A parked-looking car whose wheels can be turned; waits for the model if the server is still making it
local function build(seed: number): (Model, { { model: Model, rest: CFrame } }, number)
	local id, style = StreetCars.pick(seed, seed % 5 == 0)
	local model = VehicleTemplates.clone(id)
	StyleConfig.apply(model, id, style)
	local wheels = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch = true, false, false, false
		end
	end
	local folder = model:FindFirstChild("Wheels")
	for _, wheel in if folder then folder:GetChildren() else {} do
		local tyre = wheel:FindFirstChild("Tyre")
		if wheel:IsA("Model") and tyre and tyre:IsA("BasePart") then
			wheel.PrimaryPart = nil
			wheel.WorldPivot = CFrame.new(tyre.Position)
			table.insert(wheels, { model = wheel, rest = wheel.WorldPivot })
		end
	end
	for _, name in { "Seat", "Chassis" } do
		local part = model:FindFirstChild(name)
		if part then
			part:Destroy()
		end
	end
	model.WorldPivot = CFrame.identity
	return model, wheels, VehicleGeometry[id].wheel / 2
end

function Traffic.start()
	local folder = Instance.new("Folder")
	folder.Name = "Traffic"
	folder.Parent = Workspace
	task.spawn(function()
		for i, loop in TrafficPaths.Loops do
			local count = math.clamp(math.floor(loop.length / 900), 2, 5)
			for k = 1, count do
				local model, wheels, radius = build(i * 100 + k)
				task.wait()
				table.insert(cars, {
					model = model,
					wheels = wheels,
					radius = radius,
					loop = loop,
					phase = loop.length * k / count,
					visible = false,
					hitAt = -100,
					from = CFrame.identity,
					fling = Vector3.zero,
					hop = 0,
					spin = 0,
					near = false,
					missAt = 0,
				})
			end
		end
	end)
	RunService.PreSimulation:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local travelled = (Workspace:GetServerTimeNow() % 86400) * SPEED
		local cutscene = Store.get("Cutscene") == true
		for _, car in cars do
			local x, z, heading = TrafficPaths.at(car.loop, travelled + car.phase)
			local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, heading, 0)
			local since = os.clock() - car.hitAt
			local show = (cf.Position - eye).Magnitude < DRAW and not cutscene
			if since < RESPAWN then
				show = since < KNOCKED and not cutscene
				cf = knocked(car, since)
			end
			if show ~= car.visible then
				car.visible = show
				car.model.Parent = if show then folder else nil
			end
			if show then
				car.model:PivotTo(cf)
				if since >= RESPAWN and (cf.Position - eye).Magnitude < WHEELS_SEEN then
					local spin = CFrame.Angles(-(travelled % (2 * math.pi * car.radius)) / car.radius, 0, 0)
					for _, wheel in car.wheels do
						wheel.model:PivotTo(cf * wheel.rest * spin)
					end
				end
				if since >= RESPAWN then
					interact(car, cf)
				end
			end
		end
	end)
end

return Traffic
