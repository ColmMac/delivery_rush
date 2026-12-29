--!strict
--[[
	Draws raider cars from the server's 10 Hz positions. The ones after us are solid: each is a heavy box that is driven
	to where the server says and that our car bumps into, cannot drive through and can only shove aside slowly, unless it
	uses nitro. How hard they push is in EventConfig (Raid.Shove). Those after somebody else are only drawn.
	They leave the road when we do, so each one is stood on whatever ground it is over.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local VehicleGeometry = require(ReplicatedStorage:WaitForChild("Shared").VehicleGeometry)
local VehicleTemplates = require(ReplicatedStorage:WaitForChild("Shared").VehicleTemplates)
local Icons = require(script.Parent.Parent.UI.Icons)
local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)
local Blast = require(script.Parent.Blast)
local Gunman = require(script.Parent.Gunman)
local Config = require(ReplicatedStorage:WaitForChild("Shared").EventConfig).Raid

local FORGET = 1.5 -- seconds that news of one that was just blown up is ignored; it was sent before the server knew
local SMOKES = 0.45 -- health below which the car trails smoke

local Raiders = {}

type Car = {
	model: Model,
	from: CFrame,
	to: CFrame,
	at: number,
	userId: number,
	id: number,
	ground: number, -- height of what it is driving on
	gunman: any,
	out: number,
	aim: number,
	shots: number,
	fire: string?,
	hull: Part?,
	way: Vector3,
}
local cars: { [string]: Car } = {}
local downed: { [string]: number } = {} -- when it was blown up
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

-- Where the ones after us are drawn right now, on the road
function Raiders.shown(): { [string]: CFrame }
	local out = {}
	for id, car in cars do
		if car.userId == Players.LocalPlayer.UserId then
			out[id] = car.model:GetPivot()
		end
	end
	return out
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

local HULL = Vector3.new(VehicleGeometry.SportsSedan.width, 4.4, VehicleGeometry.SportsSedan.length)
local HULL_Y = 3.1 -- its middle above the road
local WEIGHT, PUSH, KNOCK, NUDGE, GIVE = Config.Shove.Weight, Config.Shove.Power, Config.Shove.Knock, Config.Shove.Nudge, Config.Shove.Give
local LEVEL = 25 -- studs from our car within which it stands as high as we do
local LOST = 30 -- studs from where it should be before it is simply put there

-- What it is standing on: road, kerb, grass or a hill. Looked for from just above the last known ground, so that a bridge
-- or a roof over the road is not taken for it
local below: RaycastParams? = nil
local function groundAt(x: number, z: number, last: number): number
	local params = below
	if not params then
		local city = Workspace:FindFirstChild("City")
		if not city then
			return last
		end
		local new = RaycastParams.new()
		new.FilterType = Enum.RaycastFilterType.Include
		new.FilterDescendantsInstances = { city, Workspace.Terrain }
		new.IgnoreWater, new.RespectCanCollide = true, true
		below, params = new, new
	end
	local hit = Workspace:Raycast(Vector3.new(x, last + 5, z), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position.Y else last
end

local function newHull(ride: any, at: CFrame): Part
	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = HULL
	hull.Transparency = 1
	hull.CanTouch, hull.CanQuery, hull.CastShadow = false, false, false
	hull.CollisionGroup = "Raiders"
	local density = math.clamp(ride.chassis.AssemblyMass * WEIGHT / (HULL.X * HULL.Y * HULL.Z), 0.01, 100)
	hull.CustomPhysicalProperties = PhysicalProperties.new(density, 0.05, 0.1, 100, 1) -- slides along the bodywork
	hull.CFrame = at + Vector3.new(0, HULL_Y, 0)
	hull.Parent = folder
	return hull
end

-- How deep two cars are in each other, seen from above; nothing or less when they are apart
local function depth(chassis: BasePart, hull: BasePart): number
	local at = chassis.CFrame:PointToObjectSpace(hull.Position)
	local turned = math.abs(chassis.CFrame.LookVector:Dot(hull.CFrame.LookVector))
	local reach = HULL.Z / 2 * turned + HULL.X / 2 * (1 - turned)
	local width = HULL.X / 2 * turned + HULL.Z / 2 * (1 - turned)
	return math.min(chassis.Size.Z / 2 + reach - math.abs(at.Z), chassis.Size.X / 2 + width - math.abs(at.X))
end

local lastBump = 0
local function drive(car: Car, dt: number)
	local ride = DriveController.ride
	if not ride or car.userId ~= Players.LocalPlayer.UserId then
		if car.hull then
			car.hull:Destroy()
			car.hull = nil
		end
		return
	end
	local chassis = ride.chassis
	local goal = car.to + car.way * math.min(os.clock() - car.at, 0.2)
	local hull = car.hull
	if not hull then
		hull = newHull(ride, goal)
		car.hull = hull
	end
	local away = goal.Position - hull.Position
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude > LOST then
		hull.CFrame = goal + Vector3.new(0, HULL_Y, 0)
		hull.AssemblyLinearVelocity = car.way
	end
	-- one that ends up inside us, after a reset for example, is let through until it is out again
	local deep = depth(chassis, hull)
	if chassis.Anchored or DriveController.floating or deep > 2.5 then
		hull.CanCollide = false
	elseif deep <= 0 then
		hull.CanCollide = true
	end
	local now = hull.AssemblyLinearVelocity
	local change = car.way + away * 6 - Vector3.new(now.X, 0, now.Z)
	change = Vector3.new(change.X, 0, change.Z)
	if change.Magnitude > PUSH * dt then
		change = change.Unit * PUSH * dt
	end
	local vx, vz = now.X + change.X, now.Z + change.Z
	-- it may lean on us and give a moving car a knock, but not punt us out of the box they are making
	local ours = chassis.AssemblyLinearVelocity
	local between = Vector3.new(chassis.Position.X - hull.Position.X, 0, chassis.Position.Z - hull.Position.Z)
	if hull.CanCollide and between.Magnitude > 0.1 then
		local towards = between.Unit
		local speed = math.sqrt(ours.X ^ 2 + ours.Z ^ 2)
		local most = (if speed > 25 then KNOCK else NUDGE) + math.max(0, -deep) * 5
		local over = (vx - ours.X) * towards.X + (vz - ours.Z) * towards.Z - most
		if over > 0 then
			vx, vz = vx - towards.X * over, vz - towards.Z * over
		end
		-- and it holds its ground: an engine alone only just moves it, nitro gets us out
		local back = -(vx * towards.X + vz * towards.Z) - GIVE
		if back > 0 and deep > -1.5 and speed < 30 and not DriveController.nitroActive then
			vx, vz = vx + towards.X * back, vz + towards.Z * back
		end
	end
	-- level with our own wheels when it is close, so it never climbs on top or slips underneath
	local floor = car.ground
	if between.Magnitude < LEVEL then
		floor = if DriveController.floating then ride.safeY else chassis.Position.Y - ride.height
	end
	local rise = math.clamp((floor + HULL_Y - hull.Position.Y) * 10, -30, 30)
	hull.AssemblyLinearVelocity = Vector3.new(vx, rise, vz)
	local tilt = hull.CFrame.UpVector:Cross(Vector3.yAxis) * 12
	local look, want = hull.CFrame.LookVector, goal.LookVector
	hull.AssemblyAngularVelocity = Vector3.new(tilt.X, math.clamp(look:Cross(want).Y * 9, -4, 4), tilt.Z)

	local closing = (chassis.AssemblyLinearVelocity - now).Magnitude
	if hull.CanCollide and deep > -0.4 and closing > 9 and os.clock() - lastBump > 0.8 then
		lastBump = os.clock()
		DriveController.thudAt = lastBump
		Audio.play("Bump")
		DriveController.impact = math.max(DriveController.impact, math.clamp(closing / 50, 0.25, 0.6))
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
	local near = target ~= nil and offset.Magnitude < Config.Range * 1.2 and offset.Z < 8 and not Store.get("Filming")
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

local function remove(id: string, keep: boolean?)
	local car = cars[id]
	if car then
		cars[id] = nil
		if not keep then
			car.model:Destroy()
		end
		if car.hull then
			car.hull:Destroy()
		end
		car.gunman.flash.Parent:Destroy()
	end
end

-- Blows one up on the screen at once; the server hears of it at the same time (Drive/Takedown). `way`: how it is thrown
function Raiders.blast(userId: number, id: number, way: Vector3, slow: boolean): Vector3?
	local key = `{userId}:{id}`
	local car = cars[key]
	if not car then
		return nil
	end
	downed[key] = os.clock()
	local face = car.model:FindFirstChildOfClass("BillboardGui")
	if face then
		face:Destroy()
	end
	remove(key, true)
	local model, from = car.model, car.model:GetPivot()
	Blast.fly(from, way, slow, model.PrimaryPart, function(cf)
		model:PivotTo(cf)
	end, function()
		model:Destroy()
	end)
	return from.Position
end

-- Those a nitro takedown could hit, added to the list: ours, and the ones after anybody else
function Raiders.targets(out: { Blast.Target }, near: Vector3, reach: number)
	for _, car in cars do
		local cf = car.model:GetPivot() * CFrame.new(0, HULL_Y, 0)
		if (cf.Position - near).Magnitude < reach then
			table.insert(out, {
				kind = "Raider",
				id = car.id,
				owner = car.userId,
				cf = cf,
				name = "Raider",
				size = HULL,
				velocity = car.way,
				model = car.model,
				blow = function(way)
					Raiders.blast(car.userId, car.id, way, true)
				end,
			})
		end
	end
end

function Raiders.start()
	folder = Instance.new("Folder")
	folder.Name = "Raiders"
	folder.Parent = Workspace
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Raiders") :: UnreliableRemoteEvent
	remote.OnClientEvent:Connect(function(userId: number, list: { { number } }, x: number?, z: number?)
		local here = {}
		-- The server saw our car where it was a moment ago. The closer a raider, the more it is moved along with us, so
		-- that one beside the door there is beside the door here.
		local ride = DriveController.ride
		local late = Vector3.zero
		if ride and x and z and userId == Players.LocalPlayer.UserId then
			late = Vector3.new(ride.chassis.Position.X - x, 0, ride.chassis.Position.Z - z)
			if late.Magnitude > 60 then
				late = Vector3.zero
			end
		end
		for _, data in list do
			local id = `{userId}:{data[4]}`
			here[id] = true
			if downed[id] then
				if os.clock() - downed[id] < FORGET then
					continue
				end
				downed[id] = nil
			end
			local car = cars[id]
			local ground = groundAt(data[1], data[2], if car then car.ground else 3)
			local cf = CFrame.new(data[1], ground, data[2]) * CFrame.Angles(0, data[3], 0)
			if x and z then
				local gap = math.sqrt((data[1] - x) ^ 2 + (data[2] - z) ^ 2)
				cf += late * math.clamp(1 - (gap - 30) / 70, 0, 1)
			end
			if not car then
				cars[id] = {
					model = build(),
					from = cf,
					to = cf,
					at = os.clock(),
					userId = userId,
					id = data[4],
					ground = ground,
					gunman = Gunman.new(folder),
					out = 0,
					aim = 0,
					shots = data[5],
					fire = nil,
					hull = nil,
					way = Vector3.zero,
				}
			else
				local age = math.max(os.clock() - car.at, 0.05)
				local way = (cf.Position - car.to.Position) / age
				car.way = if way.Magnitude < 250 then car.way:Lerp(way, 0.6) else Vector3.zero
				car.from = car.model:GetPivot()
				car.to, car.ground = cf, ground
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
	RunService.PreSimulation:Connect(function(dt)
		for _, car in cars do
			drive(car, dt)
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
				if car.hull then
					cf = car.hull.CFrame * CFrame.new(0, -HULL_Y, 0)
				end
				car.model:PivotTo(cf)
				lean(car, cf, dt)
			end
		end
	end)
end

return Raiders
