--!strict
--[[
	Ambient traffic, simulated only on this client. Cars follow their loops, slow for corners, keep their distance,
	stop at red lights and wait behind the player instead of driving through them. Hit one and it is a real
	collision (see Bodies); once it has come to rest it finds its way back to the road. Skim past one quickly
	without touching it and you earn nitro.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FilmConfig = require(Shared.FilmConfig)
local MapConfig = require(Shared.MapConfig)
local StreetCars = require(Shared.StreetCars)
local StyleConfig = require(Shared.StyleConfig)
local TrafficPaths = require(Shared.TrafficPaths)
local TrafficSignals = require(Shared.TrafficSignals)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleTemplates = require(Shared.VehicleTemplates)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)
local Blast = require(script.Parent.Blast)
local Bodies = require(script.Parent.Bodies)
local Here = require(script.Parent.Here)
local Quality = require(script.Parent.Quality)
local Rig = require(script.Parent.Rig)

local Traffic = {}
local WHEELS_SEEN = 130 -- wheels only turn on cars nearer than this
local DRAW, SOLID = 560, 60 -- studs: seen from the camera, and given a body near the player
local MISS_LONG, MISS_WIDE = 14, 11
local ACCEL, BRAKE = 17, 46
local GAP = 9 -- studs left behind whatever is in front
local VIEW = 12 -- and this much more behind the player, whose camera is there: a van would fill the screen
local REST, LONGEST = 1.6, 8 -- seconds a struck car lies still, and is left loose at most
local RETURN = 2.4 -- seconds it takes to pull back into its lane
local CLEARANCE = 24 -- studs of room it wants before pulling out
local PATIENCE = 5 -- seconds before a car squeezes past another that will not move. Never past the player
local QUEUE = 12 -- the longest line of cars behind the player

type Car = {
	model: Model,
	rig: Rig.Rig,
	radius: number,
	length: number,
	body: Bodies.Body,
	loop: TrafficPaths.Loop,
	s: number, -- studs along the loop
	speed: number,
	waited: number,
	queue: number, -- its place in the line behind a player (or a struck car), 1 at the front; math.huge outside one
	turned: number, -- how far the wheels have rolled, radians
	visible: boolean,
	state: string, -- "drive", "loose", "return", or "blown" while a takedown has it (Blast)
	since: number,
	still: number,
	pose: CFrame, -- of the model, as last shown
	from: CFrame,
	near: boolean,
	missAt: number,
	hitAt: number,
	extra: boolean, -- left out on low graphics
}
local cars: { Car } = {}
local combo, comboAt = 0, 0

local function lane(car: Car, s: number): CFrame
	local x, z, heading = TrafficPaths.at(car.loop, s)
	return CFrame.new(x, 0, z) * CFrame.Angles(0, heading, 0)
end

-- Half the traffic stays away while the trailer is filmed, and all of it from the narrow corner the raiders cut
local function offSet(car: Car): boolean
	local quiet = FilmConfig.Quiet
	local at = lane(car, car.s).Position
	return car.extra or (at.X - quiet.x) ^ 2 + (at.Z - quiet.z) ^ 2 < quiet.radius ^ 2
end

local function nearMiss(car: Car, cf: CFrame, chassis: BasePart)
	local offset = cf:PointToObjectSpace(chassis.Position)
	local along, wide = math.abs(offset.Z), math.abs(offset.X)
	local speed = math.abs(DriveController.telemetry.forwardSpeed)
	if along < MISS_LONG and wide < MISS_WIDE and speed > 60 then
		car.near = true
	elseif car.near and along > MISS_LONG then
		car.near = false
		local now = os.clock()
		if now - car.missAt > 3 and now - car.hitAt > 3 then
			car.missAt = now
			combo = if now - comboAt < 6 then combo + 1 else 1
			comboAt = now
			DriveController.addNitro(0.1 + 0.03 * math.min(combo, 5))
			Store.set("NearMiss", combo)
		end
	end
end

-- Studs of clear road ahead: other traffic, the player and red lights. Also its place in the line
local function clearAhead(car: Car, index: number, cf: CFrame, chassis: BasePart?, now: number): (number, number)
	local clear, queue = math.huge, math.huge
	local nose = car.length / 2
	local function block(at: Vector3, length: number, place: number)
		local offset = cf:PointToObjectSpace(at)
		if offset.Z < 0 and offset.Z > -70 and math.abs(offset.X) < 5.5 + math.min(3, -offset.Z * 0.03) then
			local room = -offset.Z - nose - length / 2 - GAP
			if room < clear then
				clear, queue = room, place
			end
		end
	end
	if car.waited < PATIENCE then
		for i, other in cars do
			if i ~= index and other.visible then
				-- at a junction the lower number goes first, so two cars never wait for each other
				local same = other.pose.LookVector:Dot(cf.LookVector) > 0.5
				if same or i < index or other.state ~= "drive" then
					block(other.pose.Position, other.length, if other.state == "drive" then other.queue + 1 else 1)
				end
			end
		end
	end
	if chassis then
		local behind = chassis.CFrame.LookVector:Dot(cf.LookVector) > 0.5
		block(chassis.Position, chassis.Size.Z + (if behind then VIEW * 2 else 0), 1)
	end
	for _, stop in car.loop.stops do
		local d = (stop.at - car.s) % car.loop.length
		if d < 70 then
			local light = TrafficSignals.state(stop.axis, now)
			if light == "Red" or (light == "Amber" and d > car.speed * 0.6) then
				clear = math.min(clear, d - 1)
			end
		end
	end
	return clear, queue
end

local function drive(car: Car, index: number, dt: number, chassis: BasePart?, now: number)
	local cf = lane(car, car.s)
	local _, _, _, radius = TrafficPaths.at(car.loop, car.s + car.speed * 0.5)
	local want = if radius > 0 then math.min(car.loop.speed, math.sqrt(26 * radius)) else car.loop.speed
	local clear, queue = clearAhead(car, index, cf, chassis, now)
	if clear < 1 then
		want = 0
	elseif clear < 200 then
		want = math.min(want, math.sqrt(2 * BRAKE * 0.7 * clear))
	end
	car.speed += math.clamp(want - car.speed, -BRAKE * dt, ACCEL * dt)
	-- two cars that wait for each other count up to the end of the line, and so run out of patience again
	car.queue = if queue <= QUEUE then queue else math.huge
	car.waited = if car.speed > 12 or queue <= QUEUE then 0 elseif car.speed < 0.5 then car.waited + dt else car.waited
	car.s = (car.s + car.speed * dt) % car.loop.length
end

-- The spot on its loop closest to where a struck car ended up
local function rejoin(car: Car): number
	local best, nearest = car.s, math.huge
	local at = car.pose.Position
	for d = -120, 160, 8 do
		local x, z = TrafficPaths.at(car.loop, car.s + d)
		local away = (x - at.X) ^ 2 + (z - at.Z) ^ 2
		if away < nearest then
			best, nearest = car.s + d, away
		end
	end
	return (best + 24) % car.loop.length
end

local function loosen(car: Car)
	car.state, car.since, car.still, car.near, car.hitAt = "loose", 0, 0, false, os.clock()
	combo = 0
end

-- Struck cars are moved by the engine; this only follows, and decides when they have had enough
local function follow(car: Car, dt: number): CFrame
	car.since += dt
	local pose = Bodies.pose(car.body, dt)
	car.still = if Bodies.resting(car.body) then car.still + dt else 0
	if car.still > REST or car.since > LONGEST or pose.Position.Y < -20 then
		Bodies.store(car.body)
		car.speed, car.waited = 0, 0
		if pose.UpVector.Y > 0.6 and pose.Position.Y > -3 then
			car.pose = pose
			car.s = rejoin(car)
			car.state, car.since, car.from = "return", 0, pose
		else -- on its roof or off the map: somebody tows it away
			car.s = (car.s + car.loop.length / 2) % car.loop.length
			car.state = "drive"
			return lane(car, car.s)
		end
	end
	return pose
end

-- Those a nitro takedown could hit, added to the list
function Traffic.targets(out: { Blast.Target }, near: Vector3, reach: number)
	for i, car in cars do
		if not car.visible or car.state == "loose" or car.state == "blown" or (car.pose.Position - near).Magnitude > reach then
			continue
		end
		table.insert(out, {
			kind = "Traffic",
			id = i,
			cf = car.pose * car.body.offset:Inverse(),
			size = car.body.hull.Size,
			name = "Traffic",
			velocity = if car.state == "drive" then car.pose.LookVector * car.speed else Vector3.zero,
			model = car.model,
			blow = function(way)
				loosen(car)
				car.state = "blown"
				Bodies.store(car.body)
				Blast.fly(car.pose, way, true, car.model:FindFirstChildWhichIsA("BasePart", true), function(cf)
					car.pose = cf
					Rig.move(car.rig, cf)
				end, function() -- nothing left of it; another turns up on the far side of its round
					car.s = (car.s + car.loop.length / 2) % car.loop.length
					car.pose = lane(car, car.s)
					car.speed, car.waited, car.state = 0, 0, "drive"
				end)
			end,
		})
	end
end

-- Waits for the player to get out of the way first
local function pullBack(car: Car, dt: number, chassis: BasePart?): CFrame
	local offset = if chassis then car.pose:PointToObjectSpace(chassis.Position) else nil
	if not offset or offset.Magnitude > CLEARANCE then
		car.since += dt
	end
	local t = math.min(1, car.since / RETURN)
	if t >= 1 then
		car.state = "drive"
	end
	return car.from:Lerp(lane(car, car.s), t * t * (3 - 2 * t))
end

-- A parked-looking car whose wheels can be turned; waits for the model if the server is still making it
local function build(seed: number, cab: boolean): (Model, Rig.Rig, string)
	local id, style = StreetCars.pick(seed, seed % 5 == 0)
	if cab then
		id, style = StreetCars.cab(seed)
	end
	local model = VehicleTemplates.clone(id)
	StyleConfig.apply(model, id, style)
	for _, name in { "Seat", "Chassis" } do
		local part = model:FindFirstChild(name)
		if part then
			part:Destroy()
		end
	end
	model.WorldPivot = CFrame.identity
	return model, Rig.join(model), id
end

local function update(car: Car, index: number, dt: number, eye: Vector3, chassis: BasePart?, now: number, folder: Folder, hidden: boolean)
	if car.state == "blown" then
		return
	end
	if car.state == "drive" then
		if car.visible then
			drive(car, index, dt, chassis, now)
		else
			car.s = (car.s + car.loop.speed * 0.8 * dt) % car.loop.length
		end
	end
	local pose = if car.state == "loose" then follow(car, dt) elseif car.state == "return" then pullBack(car, dt, chassis) else lane(car, car.s)
	local show = not hidden and (pose.Position - eye).Magnitude < DRAW
	if show ~= car.visible then
		car.visible = show
		car.model.Parent = if show then folder else nil
	end
	if not show then
		if car.body.hull.Parent then
			Bodies.store(car.body)
			car.state = "drive"
		end
		return
	end
	-- a body only while it could matter
	if car.state ~= "loose" then
		if chassis and (chassis.Position - pose.Position).Magnitude < SOLID then
			if
				Bodies.carry(
					car.body,
					pose,
					if car.state == "drive" then pose.LookVector * car.speed else (pose.Position - car.pose.Position) / math.max(dt, 1 / 240)
				)
			then
				loosen(car)
			end
			if car.state == "drive" then
				nearMiss(car, pose, chassis)
			end
		elseif car.body.hull.Parent then
			Bodies.store(car.body)
		end
	end
	local moved = pose ~= car.pose
	car.pose = pose
	if moved then
		local rolling = car.state ~= "loose" and (pose.Position - eye).Magnitude < WHEELS_SEEN
		if rolling then
			car.turned = (car.turned + car.speed * dt / car.radius) % (2 * math.pi)
		end
		Rig.move(car.rig, pose, if rolling then car.turned else nil)
	end
end

function Traffic.start()
	local folder = Instance.new("Folder")
	folder.Name = "Traffic"
	folder.Parent = Workspace
	-- each map's traffic is made the first time the player goes there
	local made: { [string]: boolean } = {}
	Here.on(function(map)
		if made[map.id] then
			return
		end
		made[map.id] = true
		local city = map ~= MapConfig.Home
		for i, loop in TrafficPaths.Loops do
			if loop.map ~= map.id then
				continue
			end
			local count = math.clamp(math.floor(loop.length / (if city then 560 else 800)), 2, 8)
			for k = 1, count do
				local model, rig, id = build(i * 100 + k, city and k % 5 < 2)
				task.wait()
				local g = VehicleGeometry[id]
				table.insert(cars, {
					model = model,
					rig = rig,
					radius = g.wheel / 2,
					length = g.length,
					body = Bodies.create(id),
					loop = loop,
					s = loop.length * k / count,
					speed = loop.speed * 0.8,
					waited = 0,
					queue = math.huge,
					turned = 0,
					visible = false,
					state = "drive",
					since = 0,
					still = 0,
					pose = CFrame.identity,
					from = CFrame.identity,
					near = false,
					missAt = 0,
					hitAt = 0,
					extra = k > count / 2,
				})
			end
		end
	end)
	RunService.PreSimulation:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		dt = math.min(dt, 0.1)
		local eye = camera.CFrame.Position
		local ride = DriveController.ride
		local chassis = if ride and not ride.chassis.Anchored then ride.chassis else nil
		local now, hidden = Workspace:GetServerTimeNow(), Store.get("Cutscene") == true or Store.get("GarageOpen") == true
		for i, car in cars do
			if car.loop.map ~= Here.map.id and not car.visible then
				continue
			end
			update(car, i, dt, eye, chassis, now, folder, hidden or (car.extra and Quality.level > 1) or (Store.get("Filming") == true and offSet(car)))
		end
	end)
end

Traffic.cars = cars -- read by the tests
return Traffic
