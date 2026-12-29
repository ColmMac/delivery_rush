--!strict
--[[
	Spawns, seats, parks and resets player vehicles. There is no getting out: a player belongs in their car, and
	`reset` puts them back in it if anything ever throws them out.

	The driver's client owns the physics while seated (responsive handling); whenever nobody is
	driving, the chassis is anchored where it stands so parked cars never drift or get pushed.
]]
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local HornConfig = require(Shared.HornConfig)
local NumberPlates = require(Shared.NumberPlates)
local Parcels = require(Shared.Parcels)
local RoadNetwork = require(Shared.RoadNetwork)
local StyleConfig = require(Shared.StyleConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleTemplates = require(Shared.VehicleTemplates)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)

export type Vehicle = {
	model: Model,
	chassis: BasePart,
	seat: Seat,
	stats: any,
	owner: Player,
	cargo: Instance?,
}

local VehicleService = {}
VehicleService.moving = {} :: { [Player]: boolean } -- between maps, see TravelService
VehicleService.spots = {} :: { [Player]: () -> CFrame } -- where their car goes instead of the nearest road (RaceService)
local CAR_GROUP = "PlayerCars"
local FAR = 150 -- studs; the ground around the car may not have reached a player further away than this
local vehicles: { [Player]: Vehicle } = {}
local lastSpawn: { [Player]: number } = {}
local spawnListeners: { (Player) -> () } = {}
local folder: Folder

function VehicleService.get(player: Player): Vehicle?
	return vehicles[player]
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
	local model = VehicleTemplates.clone(id)
	local chassis = model:FindFirstChild("Chassis") :: BasePart
	local seat = model:FindFirstChild("Seat") :: Seat
	chassis.CustomPhysicalProperties = PhysicalProperties.new(1.6, 0.05, 0.1, 100, 100) -- metal: hardly bounces, whatever it hits
	chassis.RootPriority = 127
	chassis.CollisionGroup = CAR_GROUP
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
	params.FilterDescendantsInstances = { Workspace:FindFirstChild("City") :: Instance, Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(x, 6, z), Vector3.new(0, -20, 0), params)
	return if hit then hit.Position.Y else 0
end

-- Nearest free kerbside spot on the road
function VehicleService.road(ignore: Player, x: number, z: number): CFrame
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

local function findSpot(player: Player, x: number, z: number): CFrame
	local own = VehicleService.spots[player]
	if own then
		local cf = own()
		return cf.Rotation + Vector3.new(cf.X, groundHeight(cf.X, cf.Z), cf.Z)
	end
	return VehicleService.road(player, x, z)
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
end

-- Seating and unanchoring must not reach the driver's client together: it would weld the car to where
-- the character was standing instead of moving the character into the car.
-- Slow connections need longer for the two to arrive apart.
local function seatSettle(player: Player): number
	return math.clamp(0.2 + player:GetNetworkPing() * 2, 0.25, 1)
end

local function release(vehicle: Vehicle)
	vehicle.chassis.Anchored = false
	vehicle.chassis:SetNetworkOwner(vehicle.owner)
end

local function livingHumanoid(player: Player): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function empty(vehicle: Vehicle)
	local occupant = vehicle.seat.Occupant
	if occupant then
		occupant.Sit = false
	end
	local seatWeld = vehicle.seat:FindFirstChild("SeatWeld")
	if seatWeld then
		seatWeld:Destroy()
	end
end

-- Puts the player in their car, wherever they are. True once they are sitting in it.
function VehicleService.seat(player: Player): boolean
	for _ = 1, 4 do
		local vehicle, humanoid = vehicles[player], livingHumanoid(player)
		if not vehicle or not humanoid then
			return false
		elseif vehicle.seat.Occupant == humanoid then
			return true
		end
		empty(vehicle)
		local character = humanoid.Parent :: Model
		local at = vehicle.chassis.Position
		if (character:GetPivot().Position - at).Magnitude > FAR then
			pcall(function()
				player:RequestStreamAroundAsync(at, 3)
			end)
			character:PivotTo(CFrame.new(at + Vector3.new(0, 6, 0)))
		end
		vehicle.seat:Sit(humanoid)
		if vehicle.seat.Occupant == humanoid then
			return true
		end
		task.wait(0.25)
	end
	return false
end

-- The player's own number plates and horn, for as long as they have the passes. The horn is an attribute every client reads.
function VehicleService.dress(player: Player, model: Model?, id: string?)
	local data, vehicle = DataService.get(player), vehicles[player]
	model, id = model or (vehicle and vehicle.model), id or (vehicle and vehicle.stats.id)
	if data and model and id then
		NumberPlates.fit(model, id, if EconomyService.hasPass(player, "NumberPlate") then data.shop.plate else "")
		local horn = HornConfig.ByKey[data.shop.horn]
		model:SetAttribute("Horn", if horn.pass and not EconomyService.hasPass(player, horn.pass) then HornConfig.List[1].key else horn.key)
	end
end

function VehicleService.spawn(player: Player, id: string, sit: boolean, standIn: boolean?): (boolean, string?)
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

	local model, chassis, seat = assemble(id) -- may wait for the car's meshes just after the server starts
	VehicleService.remove(player)
	if not player.Parent then
		model:Destroy()
		return false, "Respawn first"
	end
	model.Name = `{player.UserId}`
	model:SetAttribute("Owner", player.UserId)
	model:SetAttribute("VehicleId", id)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	StyleConfig.apply(model, id, data.styles[id])
	VehicleService.dress(player, model, id)

	local vehicle: Vehicle = { model = model, chassis = chassis, seat = seat, stats = stats, owner = player, cargo = nil }
	model:PivotTo(findSpot(player, origin.X, origin.Z))
	model.Parent = folder
	vehicles[player] = vehicle

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if vehicles[player] ~= vehicle then
			return
		end
		local occupant = seat.Occupant
		if not occupant then
			park(vehicle)
		elseif occupant.Parent == player.Character then
			task.wait(seatSettle(player))
			if vehicles[player] == vehicle and seat.Occupant == occupant then
				release(vehicle)
				Analytics.drove(player)
			end
		else
			occupant.Sit = false
		end
	end)

	if data.equipped ~= id and not standIn then
		data.equipped = id
		EconomyService.pushProfile(player)
	end
	for _, listener in spawnListeners do
		listener(player)
	end
	if sit then
		VehicleService.seat(player)
	end
	return true
end

-- Puts the character somewhere else, once the ground there has been sent to them. False if there is no character.
function VehicleService.place(player: Player, x: number, z: number): boolean
	pcall(function()
		player:RequestStreamAroundAsync(Vector3.new(x, 4, z), 5)
	end)
	local character = player.Character
	if not player.Parent or not character or not character.PrimaryPart then
		return false
	end
	character:PivotTo(CFrame.new(x, 4, z))
	return true
end

-- The same for somebody in a car. The car does not come along: call one afterwards.
function VehicleService.relocate(player: Player, x: number, z: number): boolean
	VehicleService.remove(player)
	task.wait(0.15) -- the player's own computer has to let go of the seat before the character can be moved
	return VehicleService.place(player, x, z)
end

-- The car last used, or the starter car while a gamepass one is still being confirmed
function VehicleService.callEquipped(player: Player, sit: boolean)
	local data = DataService.get(player)
	if data then
		local ready = EconomyService.owns(player, data.equipped)
		VehicleService.spawn(player, if ready then data.equipped else GameConfig.StarterVehicle, sit, not ready)
	end
end

function VehicleService.remove(player: Player)
	local vehicle = vehicles[player]
	if not vehicle then
		return
	end
	vehicles[player] = nil
	empty(vehicle)
	vehicle.model:Destroy()
end

--[[
	Back on its wheels at the nearest stretch of road, with the driver in it. This is the way out of every glitch, so
	it works from any state: no car, an empty seat, or a player whose own computer says they are not in the car
	(`outside`) while the server thinks they are.
]]
function VehicleService.reset(player: Player, outside: unknown): (boolean, string?)
	if VehicleService.moving[player] or not livingHumanoid(player) then
		return false, "Just a moment"
	end
	local vehicle = vehicles[player]
	if not vehicle or not vehicle.chassis.Parent then
		VehicleService.callEquipped(player, true)
		return vehicles[player] ~= nil, "Try again in a moment"
	end
	local chassis = vehicle.chassis
	local p = chassis.Position
	chassis.Anchored = true
	chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	vehicle.model:PivotTo(findSpot(player, p.X, p.Z))
	if outside == true or vehicle.seat.Occupant ~= livingHumanoid(player) then
		empty(vehicle)
		task.wait(0.1)
		return VehicleService.seat(player), "Try again in a moment"
	end
	task.wait(0.15)
	if vehicles[player] == vehicle and vehicle.seat.Occupant then
		release(vehicle)
	end
	return true
end

-- The parcel of this kind of job on the roof, with `doors` still to go. No kind takes it off
function VehicleService.setCargo(player: Player, kind: string?, doors: number?)
	local vehicle = vehicles[player]
	if not vehicle then
		return
	end
	if vehicle.cargo then
		vehicle.cargo:Destroy()
		vehicle.cargo = nil
	end
	if kind then
		local box = Parcels.load(kind, doors or 1, vehicle.model:GetPivot() * Parcels.spot(vehicle.stats.id))
		for _, part in box:GetDescendants() do
			if part:IsA("BasePart") then
				weld(vehicle.chassis, part)
				part.Anchored = false
			end
		end
		box.Name = "Cargo"
		box.Parent = vehicle.model
		vehicle.cargo = box
	end
	-- a hat rides on top of the load, and goes back to the roof after it
	local id = vehicle.stats.id
	vehicle.model:SetAttribute("HatLift", if kind then Parcels.hatLift(id, kind, doors or 1, StyleConfig.hatSpot(id)) else nil)
	StyleConfig.liftHat(vehicle.model)
end

function VehicleService.removePlayer(player: Player)
	VehicleService.remove(player)
	lastSpawn[player], VehicleService.moving[player], VehicleService.spots[player] = nil, nil, nil
end

function VehicleService.start()
	folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	folder.Parent = Workspace

	-- players' cars pass through each other, so nobody can block a road or box someone in
	PhysicsService:RegisterCollisionGroup(CAR_GROUP)
	PhysicsService:CollisionGroupSetCollidable(CAR_GROUP, CAR_GROUP, false)
	-- raiders do: they are solid to the car they are after, on its own driver's computer (World/Raiders), and to nothing else
	PhysicsService:RegisterCollisionGroup("Raiders")
	PhysicsService:CollisionGroupSetCollidable("Raiders", "Default", false)
	PhysicsService:CollisionGroupSetCollidable("Raiders", "Raiders", false)

	Network.handle("SpawnVehicle", 0.5, function(player, id)
		if type(id) ~= "string" then
			return false, "Unknown vehicle"
		elseif Moments.racing(player) then
			return false, "Finish the race first"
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
	-- a car just bought is brought round straight away, wherever the old one was
	Network.handle("BuyVehicle", 0.5, function(player, id)
		if Moments.racing(player) then
			return false, "Finish the race first"
		end
		local ok, message = EconomyService.buy(player, id)
		if ok and type(id) == "string" then
			lastSpawn[player] = os.clock()
			local out, problem = VehicleService.spawn(player, id, true)
			if not out then
				warn(`[Vehicle] {player.Name} bought {id} but it could not be brought round: {problem}`)
			end
		end
		return ok, message
	end)
	Network.handle("Restyle", 0.2, function(player, id, changes)
		local ok, message = EconomyService.restyle(player, id, changes)
		local vehicle, data = vehicles[player], DataService.get(player)
		if ok and data and vehicle and vehicle.stats.id == id then
			StyleConfig.apply(vehicle.model, id, data.styles[id])
		end
		return ok, message
	end)
	Network.handle("ResetVehicle", GameConfig.Vehicle.ResetCooldown, function(player, outside)
		Analytics.setback(player, "Reset the car") -- stuck, or upside down
		return VehicleService.reset(player, outside)
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 then
			return
		end
		acc = 0
		for player, vehicle in vehicles do
			if not vehicle.chassis.Parent then
				vehicles[player] = nil -- destroyed by the void or an admin tool
			elseif vehicle.chassis.Position.Y < GameConfig.Vehicle.VoidY then
				task.spawn(VehicleService.reset, player)
			end
		end
	end)
end

return VehicleService
