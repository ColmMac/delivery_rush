--!strict
-- Draws raider cars from the server's 10 Hz positions, smoothly interpolated, and shoves you when they ram.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local VehicleTemplates = require(ReplicatedStorage:WaitForChild("Shared").VehicleTemplates)
local Icons = require(script.Parent.Parent.UI.Icons)
local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)
local Gunman = require(script.Parent.Gunman)
local Config = require(ReplicatedStorage:WaitForChild("Shared").EventConfig).Raid

local SMOKES = 0.45 -- health below which the car trails smoke

local Raiders = {}

type Car = { model: Model, from: CFrame, to: CFrame, at: number, userId: number, gunman: any, out: number, aim: number, shots: number, fire: string? }
local cars: { [string]: Car } = {}
local folder: Folder

local function build(): Model
	local model = VehicleTemplates.clone("SportsSedan")
	model.Name = "Raider"
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
			if item:GetAttribute("Paint") then
				item.Color = Color3.fromRGB(34, 34, 40)
			elseif item.Name == "Headlight" then
				item.Color = Color3.fromRGB(255, 60, 48)
			end
		end
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(52, 52)
	gui.StudsOffset = Vector3.new(0, 6, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = model.PrimaryPart
	local face = Icons.new("raider")
	face.Size = UDim2.fromScale(1, 1)
	face.Parent = gui
	gui.Parent = model
	model.Parent = folder
	return model
end

function Raiders.mine(): { Vector3 }
	local out = {}
	for _, car in cars do
		if car.userId == Players.LocalPlayer.UserId then
			table.insert(out, car.to.Position)
		end
	end
	return out
end

-- Shared by all of them: taking turns to ram a moving car, instead of pinning it between them
local RAM_REST = 3
local lastRam = 0
local function ram(car: Car, position: Vector3)
	local ride = DriveController.ride
	if not ride or car.userId ~= Players.LocalPlayer.UserId or ride.chassis.Anchored then
		return
	end
	local away = ride.chassis.Position - position
	away = Vector3.new(away.X, 0, away.Z)
	-- a stopped car is shaken but not shoved clear, or the ramming would save it
	local stopped = math.abs(DriveController.telemetry.forwardSpeed) < 15
	if away.Magnitude < 9 and away.Magnitude > 0.1 and os.clock() - lastRam > (if stopped then 1.3 else RAM_REST) then
		lastRam = os.clock()
		ride.chassis:ApplyImpulse(away.Unit * ride.chassis.AssemblyMass * (if stopped then 9 else 18))
		if not stopped then -- a real shove: it takes some catching
			local swing = if ride.chassis.CFrame.RightVector:Dot(away) > 0 then -1 else 1
			ride.chassis.AssemblyAngularVelocity += Vector3.new(0, swing * 0.8, 0)
		end
		Audio.play("Bump")
		DriveController.impact = math.max(DriveController.impact, if stopped then 0.55 else 0.5)
	end
end

-- He leans out once they are close and turns towards the target. The server decides when he fires and whether it hits
-- (RaiderBrain.shoot); this only shows it.
local function lean(car: Car, cf: CFrame, dt: number)
	local gunman = car.gunman
	local vehicles = Workspace:FindFirstChild("Vehicles")
	local model = vehicles and vehicles:FindFirstChild(tostring(car.userId))
	local target = model and model:FindFirstChild("Chassis") :: BasePart?
	local offset = if target then cf:PointToObjectSpace(target.Position) else Vector3.zero
	local near = target ~= nil and offset.Magnitude < Config.Range * 1.2 and offset.Z < 8
	local was = car.out
	car.out = math.clamp(car.out + (if near then 1 else -1) * dt * 2.5, 0, 1)
	if car.out == 0 and was == 0 then
		car.fire = nil
		if gunman.out ~= 0 then
			Gunman.place(gunman, cf, 0, os.clock())
		end
		return
	end
	-- he leans out on the right, so he can turn further that way than across the roof
	local aim = math.clamp(math.atan2(-offset.X, -offset.Z), -1.7, 0.7)
	car.aim += (aim - car.aim) * (1 - math.exp(-8 * dt))
	Gunman.place(gunman, cf, car.out * car.out * (3 - 2 * car.out), os.clock(), car.aim)
	local fire = car.fire
	if fire and target and car.out > 0.4 then
		car.fire = nil
		local side = if math.random() < 0.5 then -1 else 1
		local at: Vector3
		if fire == "hit" then
			at = (target.CFrame * CFrame.new(math.random() * 5 - 2.5, 0.5 + math.random() * 1.5, target.Size.Z * (0.2 + math.random() * 0.25))).Position
		else -- the road beside it
			at = (target.CFrame * CFrame.new(side * (6 + math.random() * 5), 0, 4 + math.random() * 8)).Position
			at = Vector3.new(at.X, target.Position.Y - 1.6, at.Z)
		end
		Gunman.fire(gunman, at, os.clock())
		Audio.playAt("Gunshot", gunman.flash, 0.7)
	end
end

-- A car that is nearly done for smokes, so the state it is in can be seen without looking at the bar
local smoke: ParticleEmitter? = nil
local function showDamage(health: number)
	local ride = DriveController.ride
	if smoke and (not ride or smoke.Parent ~= ride.chassis) then
		smoke:Destroy()
		smoke = nil
	end
	if not ride or (health >= SMOKES and not smoke) then
		return
	end
	local emitter = smoke
	if not emitter then
		local new = Instance.new("ParticleEmitter")
		new.Texture = "rbxasset://textures/particles/smoke_main.dds"
		new.Lifetime, new.Speed = NumberRange.new(0.8, 1.5), NumberRange.new(5, 9)
		new.SpreadAngle = Vector2.new(18, 18)
		new.Rotation, new.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-40, 40)
		new.Size = NumberSequence.new(1, 4.5)
		new.Color = ColorSequence.new(Color3.fromRGB(70, 70, 74), Color3.fromRGB(120, 120, 124))
		new.Transparency = NumberSequence.new(0.55, 1)
		new.Parent = ride.chassis
		smoke, emitter = new, new
	end
	if emitter then
		emitter.Enabled = health < SMOKES
		emitter.Rate = 6 + 26 * math.clamp(1 - health / SMOKES, 0, 1)
	end
end

local function remove(id: string)
	local car = cars[id]
	if car then
		cars[id] = nil
		car.model:Destroy()
		car.gunman.flash.Parent:Destroy()
	end
end

function Raiders.start()
	folder = Instance.new("Folder")
	folder.Name = "Raiders"
	folder.Parent = Workspace
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Raiders") :: UnreliableRemoteEvent
	remote.OnClientEvent:Connect(function(userId: number, list: { { number } })
		local here = {}
		for _, data in list do
			local id = `{userId}:{data[4]}`
			here[id] = true
			local car = cars[id]
			local cf = CFrame.new(data[1], 0, data[2]) * CFrame.Angles(0, data[3], 0)
			if not car then
				cars[id] = {
					model = build(),
					from = cf,
					to = cf,
					at = os.clock(),
					userId = userId,
					gunman = Gunman.new(folder),
					out = 0,
					aim = 0,
					shots = data[5],
					fire = nil,
				}
			else
				car.from = car.model:GetPivot()
				car.to = cf
				if data[5] > car.shots then
					car.shots = data[5]
					car.fire = if data[6] == 1 then "hit" else "miss"
				end
				car.at = os.clock()
			end
		end
		for id, car in cars do
			if car.userId == userId and not here[id] then
				remove(id)
			end
		end
	end)
	local health = 1
	Store.on("Raid", function(raid)
		local now = if raid.over then 1 else raid.health
		if now < health then -- a hit
			Audio.play("Bump", 0.7, 1.7)
			DriveController.impact = math.max(DriveController.impact, 0.22)
		end
		health = now
		showDamage(now)
	end)
	RunService.PreRender:Connect(function(dt)
		for id, car in cars do
			local age = os.clock() - car.at
			if age > 3 then -- the "gone" packet was dropped
				remove(id)
			else
				local cf = car.from:Lerp(car.to, math.min(age / 0.12, 1.4))
				car.model:PivotTo(cf)
				ram(car, cf.Position)
				lean(car, cf, dt)
			end
		end
	end)
end

return Raiders
