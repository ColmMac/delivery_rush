--!strict
--[[
	Spawns, seats, parks and resets player vehicles.

	The driver's client owns the physics while seated (responsive handling); whenever nobody is
	driving, the chassis is anchored where it stands so parked cars never drift or get pushed.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local CosmeticConfig = require(Shared.CosmeticConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)

export type Vehicle = {
	model: Model,
	chassis: BasePart,
	seat: Seat,
	prompt: ProximityPrompt,
	stats: any,
	owner: Player,
	cargo: Instance?,
	seenAt: Vector3?, -- last position checked by movedFairly; nil after the server moves the car
	allowance: number, -- studs it may still cover before the move counts as a teleport
	checked: number,
	jumped: number, -- when it last moved impossibly far
}

-- Taking a seat welds the driver to the car. If the car is freed in the same instant, the driver's client can
-- join them the wrong way round and throw the car to where the driver stood, so it is held still for a moment.
local SEAT_SETTLE = 0.2
local ENTER_RANGE = 17 -- the client asks from 13; the rest covers lag

local VehicleService = {}
local vehicles: { [Player]: Vehicle } = {}
local lastSpawn: { [Player]: number } = {}
local spawnListeners: { (Player) -> () } = {}
local folder: Folder

local Assets = ReplicatedStorage:WaitForChild("Assets")

function VehicleService.get(player: Player): Vehicle?
	return vehicles[player]
end

-- Clients own their car's physics, so this looks for moves no car could make. The allowance builds up
-- over a few seconds, which forgives lag spikes. Returns false for a while after a teleport.
function VehicleService.movedFairly(player: Player): boolean
	local vehicle = vehicles[player]
	if not vehicle then
		return false
	end
	local t, p = os.clock(), vehicle.chassis.Position
	local from = vehicle.seenAt
	local speed = vehicle.stats.topSpeed * 1.6
	vehicle.allowance = math.min(vehicle.allowance + speed * (t - vehicle.checked), speed * 3)
	vehicle.seenAt, vehicle.checked = p, t
	if from then
		local moved = Vector2.new(p.X - from.X, p.Z - from.Z).Magnitude
		if moved > vehicle.allowance + 20 then
			vehicle.jumped = t
		end
		vehicle.allowance = math.max(0, vehicle.allowance - moved)
	end
	return t - vehicle.jumped > 5
end

function VehicleService.onSpawned(callback: (Player) -> ())
	table.insert(spawnListeners, callback)
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end

-- Turns the static template into a drivable assembly around the invisible chassis box
local function assemble(id: string): (Model, BasePart, Seat)
	local model = Assets.Vehicles:FindFirstChild(id):Clone() :: Model
	local chassis = model:FindFirstChild("Chassis") :: BasePart
	local seat = model:FindFirstChild("Seat") :: Seat
	chassis.CustomPhysicalProperties = PhysicalProperties.new(1.6, 0.05, 0.1, 100, 1)
	chassis.RootPriority = 127
	chassis.Anchored = true

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= chassis then
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
		end
	end
	weld(chassis, seat)
	for _, part in (model:FindFirstChild("Body") :: Instance):GetChildren() do
		weld(chassis, part :: BasePart)
	end
	for _, wheel in (model:FindFirstChild("Wheels") :: Instance):GetChildren() do
		local tyre = wheel:FindFirstChild("Tyre") :: BasePart
		-- a plain Weld whose C0 clients animate for spin, steering and suspension
		local hub = Instance.new("Weld")
		hub.Name = "Hub"
		hub.Part0, hub.Part1 = chassis, tyre
		hub.C0 = chassis.CFrame:ToObjectSpace(tyre.CFrame)
		hub:SetAttribute("Rest", hub.C0)
		hub.Parent = tyre
		for _, part in wheel:GetChildren() do
			if part ~= tyre and part:IsA("BasePart") then
				weld(tyre, part)
			end
		end
	end

	local centre = Instance.new("Attachment")
	centre.Name = "Centre"
	centre.Parent = chassis
	local drive = Instance.new("VectorForce")
	drive.Name = "Drive"
	drive.Attachment0 = centre
	drive.ApplyAtCenterOfMass = true
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.Force = Vector3.zero
	drive.Parent = chassis
	local turn = Instance.new("Torque")
	turn.Name = "Turn"
	turn.Attachment0 = centre
	turn.RelativeTo = Enum.ActuatorRelativeTo.World
	turn.Torque = Vector3.zero
	turn.Parent = chassis
	return model, chassis, seat
end

local function groundHeight(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace:FindFirstChild("City") :: Instance }
	local hit = Workspace:Raycast(Vector3.new(x, 6, z), Vector3.new(0, -20, 0), params)
	return if hit then hit.Position.Y else 0
end

-- Nearest free kerbside spot on the road
local function findSpot(x: number, z: number, ignore: Player): CFrame
	local fallback: CFrame? = nil
	for i = 0, 12 do
		local along = (if i % 2 == 0 then 1 else -1) * ((i + 1) // 2) * GameConfig.Vehicle.SpawnClearance
		local p, dir = RoadNetwork.laneSpot(x, z, along)
		local at = Vector3.new(p.x, groundHeight(p.x, p.z), p.z)
		local cf = CFrame.lookAt(at, at + Vector3.new(dir.x, 0, dir.z))
		fallback = fallback or cf
		local free = true
		for owner, other in vehicles do
			if owner ~= ignore and (other.chassis.Position - at).Magnitude < GameConfig.Vehicle.SpawnClearance then
				free = false
				break
			end
		end
		if free then
			return cf
		end
	end
	return fallback :: CFrame
end

local function park(vehicle: Vehicle)
	local chassis = vehicle.chassis
	if not chassis.Parent then
		return
	end
	local cf = vehicle.model:GetPivot()
	local look = cf.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local at = Vector3.new(cf.X, groundHeight(cf.X, cf.Z), cf.Z)
	chassis.Anchored = true
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	if flat.Magnitude > 0.1 then
		vehicle.model:PivotTo(CFrame.lookAt(at, at + flat))
	end
	vehicle.seenAt = nil
	vehicle.prompt.Enabled = true
end

local function release(vehicle: Vehicle)
	vehicle.prompt.Enabled = false
	vehicle.chassis.Anchored = false
	vehicle.chassis:SetNetworkOwner(vehicle.owner)
end

function VehicleService.seat(player: Player): boolean
	local vehicle = vehicles[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not vehicle or not humanoid or humanoid.Health <= 0 or vehicle.seat.Occupant then
		return false
	end
	vehicle.seat:Sit(humanoid)
	return true
end

-- For getting in without the prompt, which Roblox hides while the car is off screen
function VehicleService.enter(player: Player): (boolean, string?)
	local vehicle = vehicles[player]
	local root = player.Character and player.Character.PrimaryPart
	if not vehicle or not root or (vehicle.chassis.Position - root.Position).Magnitude > ENTER_RANGE then
		return false
	end
	return VehicleService.seat(player)
end

function VehicleService.spawn(player: Player, id: string, sit: boolean): (boolean, string?)
	local data = DataService.get(player)
	local stats = VehicleConfig.ById[id]
	local root = player.Character and player.Character.PrimaryPart
	if not data or not stats or not EconomyService.owns(player, id) then
		return false, "You don't own that vehicle"
	end
	if not root then
		return false, "Respawn first"
	end
	local origin = root.Position
	VehicleService.remove(player)

	local model, chassis, seat = assemble(id)
	model.Name = `{player.UserId}`
	model:SetAttribute("Owner", player.UserId)
	model:SetAttribute("VehicleId", id)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	VehicleService.applyPaint(model, data.paints[id])
	model:SetAttribute("Glow", data.glows[id] or 0) -- drawn by VehicleEffects

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Drive"
	prompt.ObjectText = stats.name
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Parent = chassis

	local vehicle: Vehicle = {
		model = model,
		chassis = chassis,
		seat = seat,
		prompt = prompt,
		stats = stats,
		owner = player,
		cargo = nil,
		seenAt = nil,
		allowance = 0,
		checked = os.clock(),
		jumped = -math.huge,
	}
	model:PivotTo(findSpot(origin.X, origin.Z, player))
	model.Parent = folder
	vehicles[player] = vehicle

	prompt.Triggered:Connect(function(who)
		if who == player then
			VehicleService.seat(player)
		else
			Network.send(who, "Notice", { title = "Not your car", body = "Open the garage to call your own.", tone = "warn" })
		end
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if vehicles[player] ~= vehicle then
			return
		end
		local occupant = seat.Occupant
		if not occupant then
			park(vehicle)
		elseif occupant.Parent == player.Character then
			vehicle.prompt.Enabled = false
			task.delay(SEAT_SETTLE, function()
				if vehicles[player] == vehicle and seat.Occupant == occupant then
					release(vehicle)
				end
			end)
		else
			occupant.Sit = false
		end
	end)

	if data.equipped ~= id then
		data.equipped = id
		EconomyService.pushProfile(player)
	end
	for _, listener in spawnListeners do
		listener(player)
	end
	if sit then
		-- the humanoid may still be leaving its old seat, so keep offering the new one for a moment
		task.spawn(function()
			for _ = 1, 10 do
				if vehicles[player] ~= vehicle or seat.Occupant then
					return
				end
				VehicleService.seat(player)
				task.wait(0.1)
			end
		end)
	end
	return true
end

function VehicleService.applyPaint(model: Model, index: number?)
	CosmeticConfig.paint(model, index)
end

function VehicleService.remove(player: Player)
	local vehicle = vehicles[player]
	if not vehicle then
		return
	end
	vehicles[player] = nil
	local occupant = vehicle.seat.Occupant
	if occupant then
		occupant.Sit = false
	end
	vehicle.model:Destroy()
end

function VehicleService.exit(player: Player): (boolean, string?)
	local vehicle = vehicles[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not vehicle or not humanoid or vehicle.seat.Occupant ~= humanoid then
		return false, "You are not driving"
	end
	if vehicle.chassis.AssemblyLinearVelocity.Magnitude > 45 then
		return false, "Slow down first"
	end
	humanoid.Sit = false
	local seatWeld = vehicle.seat:FindFirstChild("SeatWeld")
	if seatWeld then
		seatWeld:Destroy()
	end
	task.wait() -- let the seat clear so park() has run
	if vehicle.model.Parent and character and character.Parent then
		local geometry = VehicleGeometry[vehicle.stats.id]
		character:PivotTo(vehicle.model:GetPivot() * CFrame.new(geometry.width / 2 + 3, 3.5, 0))
	end
	return true
end

-- Back on its wheels at the nearest stretch of road
function VehicleService.reset(player: Player): (boolean, string?)
	local vehicle = vehicles[player]
	if not vehicle then
		return false, "Call a vehicle from the garage"
	end
	local chassis = vehicle.chassis
	local p = chassis.Position
	chassis.Anchored = true
	chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	vehicle.model:PivotTo(findSpot(p.X, p.Z, player))
	vehicle.seenAt = nil
	if vehicle.seat.Occupant then
		task.wait(0.15)
		if vehicles[player] == vehicle and vehicle.seat.Occupant then
			release(vehicle)
		end
	end
	return true
end

function VehicleService.setCargo(player: Player, loaded: boolean)
	local vehicle = vehicles[player]
	if not vehicle then
		return
	end
	if vehicle.cargo then
		vehicle.cargo:Destroy()
		vehicle.cargo = nil
	end
	if loaded then
		local box = Assets.Props.DeliveryBox:Clone() :: Model
		local offset = VehicleGeometry[vehicle.stats.id].cargo
		box:PivotTo(vehicle.model:GetPivot() * CFrame.new(offset[1], offset[2], offset[3]))
		for _, part in box:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
				weld(vehicle.chassis, part)
			end
		end
		box.Name = "Cargo"
		box.Parent = vehicle.model
		vehicle.cargo = box
	end
end

function VehicleService.removePlayer(player: Player)
	VehicleService.remove(player)
	lastSpawn[player] = nil
end

function VehicleService.start()
	folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	folder.Parent = Workspace

	Network.handle("SpawnVehicle", 0.5, function(player, id)
		if type(id) ~= "string" then
			return false, "Unknown vehicle"
		end
		local t = os.clock()
		if lastSpawn[player] and t - lastSpawn[player] < GameConfig.Vehicle.SpawnCooldown then
			return false, "Your car is still being washed"
		end
		local vehicle = vehicles[player]
		if vehicle and vehicle.seat.Occupant and vehicle.chassis.AssemblyLinearVelocity.Magnitude > 12 then
			return false, "Stop before swapping vehicles"
		end
		lastSpawn[player] = t
		return VehicleService.spawn(player, id, true)
	end)
	Network.handle("Respray", 0.2, function(player, id, index)
		local ok, message = EconomyService.paint(player, id, index)
		local vehicle = vehicles[player]
		if ok and vehicle and vehicle.stats.id == id then
			VehicleService.applyPaint(vehicle.model, index)
		end
		return ok, message
	end)
	Network.handle("SetGlow", 0.2, function(player, id, index)
		local ok, message = EconomyService.glow(player, id, index)
		local vehicle = vehicles[player]
		if ok and vehicle and vehicle.stats.id == id then
			vehicle.model:SetAttribute("Glow", index)
		end
		return ok, message
	end)
	-- other players' clients watch this counter and sound the horn from the car
	Network.handle("Honk", 0.35, function(player)
		local vehicle = vehicles[player]
		if not vehicle or vehicle.chassis.Anchored then
			return false
		end
		vehicle.model:SetAttribute("Honk", ((vehicle.model:GetAttribute("Honk") or 0) + 1) % 1000)
		return true
	end)
	Network.handle("EnterVehicle", 0.4, VehicleService.enter)
	Network.handle("ExitVehicle", 0.4, VehicleService.exit)
	Network.handle("ResetVehicle", GameConfig.Vehicle.ResetCooldown, VehicleService.reset)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		for player, vehicle in vehicles do
			VehicleService.movedFairly(player)
			if not vehicle.chassis.Parent then
				vehicles[player] = nil -- destroyed by the void or an admin tool
			elseif vehicle.chassis.Position.Y < GameConfig.Vehicle.VoidY then
				task.spawn(VehicleService.reset, player)
			end
		end
	end)
end

return VehicleService
