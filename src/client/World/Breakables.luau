--!strict
--[[
	Lamp posts, signs, traffic lights, bins and other street furniture that a car knocks flying instead of being
	stopped by. The town file marks them with a "Break" attribute and makes them pass-through, so on its own each
	is only scenery; this script notices the car reaching one, sends it tumbling on this client and puts it back
	once the player has gone.
]]
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)

local Breakables = {}
local CELL = 32
local REACH = 1.1 -- studs around the car's body
local MIN_SPEED = 12
local GRAVITY = 130
local FLIGHT, AWAY = 3.4, 150 -- seconds it stays in sight, studs the player must be gone before it stands again
local KEEP = 0.985 -- share of the car's speed left after each one

type Thing = { model: Model, base: CFrame, stand: CFrame?, cell: string, down: boolean } -- base: its foot; stand: the pivot it had before being hit
type Flight = { thing: Thing, at: Vector3, turn: CFrame, velocity: Vector3, axis: Vector3, spin: number, age: number, floor: number }
local cells: { [string]: { Thing } } = {}
local known: { [Instance]: Thing } = {}
local flying: { Flight } = {}
local fallen: { Thing } = {}
Breakables.count = 0

local function keyOf(x: number, z: number): string
	return `{x // CELL},{z // CELL}`
end

local function add(model: Instance)
	if not model:IsA("Model") or not model:GetAttribute("Break") or known[model] then
		return
	end
	local base = model:GetAttribute("Base") :: CFrame
	local key = keyOf(base.X, base.Z)
	local thing: Thing = { model = model, base = base, stand = nil, cell = key, down = false }
	known[model] = thing
	cells[key] = cells[key] or {}
	table.insert(cells[key], thing)
	Breakables.count += 1
end

local function remove(model: Instance)
	local thing = known[model]
	if thing then
		known[model] = nil
		local list = cells[thing.cell]
		local i = table.find(list, thing)
		if i then
			table.remove(list, i)
		end
		Breakables.count -= 1
	end
end

local function knock(thing: Thing, ride: DriveController.Ride)
	local chassis = ride.chassis
	local v = chassis.AssemblyLinearVelocity
	local speed = v.Magnitude
	local stand = thing.model:GetPivot()
	thing.down, thing.stand = true, stand
	local away = thing.base.Position - chassis.Position
	away = Vector3.new(away.X, 0, away.Z)
	local out = if away.Magnitude > 0.1 then away.Unit else chassis.CFrame.LookVector
	table.insert(flying, {
		thing = thing,
		at = stand.Position,
		turn = stand.Rotation,
		velocity = Vector3.new(v.X, 0, v.Z) * 0.85 + out * speed * 0.22 + Vector3.new(0, 16 + speed * 0.16, 0),
		-- topples the way it was pushed
		axis = Vector3.yAxis:Cross(Vector3.new(v.X, 0, v.Z).Unit) + Vector3.new(0, (math.random() - 0.5) * 0.8, 0),
		spin = 3 + speed * 0.05,
		age = 0,
		floor = thing.base.Y + 1.2, -- lying down
	})
	chassis.AssemblyLinearVelocity = Vector3.new(v.X * KEEP, v.Y, v.Z * KEEP)
	if ride.expected then
		ride.expected = chassis.AssemblyLinearVelocity
	end
	Audio.play("Bump", 0.4 + math.min(0.4, speed / 300), 1.15)
end

local function check(ride: DriveController.Ride)
	local chassis = ride.chassis
	local v = chassis.AssemblyLinearVelocity
	if v.Magnitude < MIN_SPEED then
		return
	end
	local cf, size = chassis.CFrame, chassis.Size
	local at = cf.Position
	for dx = -1, 1 do
		for dz = -1, 1 do
			for _, thing in cells[keyOf(at.X + dx * CELL, at.Z + dz * CELL)] or {} do
				if not thing.down and #thing.model:GetChildren() > 0 then
					local offset = cf:PointToObjectSpace(Vector3.new(thing.base.X, at.Y, thing.base.Z))
					if math.abs(offset.X) < size.X / 2 + REACH and math.abs(offset.Z) < size.Z / 2 + REACH + v.Magnitude / 60 then
						knock(thing, ride)
					end
				end
			end
		end
	end
end

local function fly(dt: number)
	for i = #flying, 1, -1 do
		local f = flying[i]
		f.age += dt
		f.velocity -= Vector3.new(0, GRAVITY * dt, 0)
		f.at += f.velocity * dt
		if f.at.Y < f.floor and f.velocity.Y < 0 then
			f.at = Vector3.new(f.at.X, f.floor, f.at.Z)
			f.velocity = Vector3.new(f.velocity.X * 0.55, -f.velocity.Y * 0.32, f.velocity.Z * 0.55)
			f.spin *= 0.45
		end
		f.turn = CFrame.fromAxisAngle(f.axis.Unit, f.spin * dt) * f.turn
		local model = f.thing.model
		if f.age > FLIGHT or not model.Parent then
			table.remove(flying, i)
			table.insert(fallen, f.thing)
			model:PivotTo((f.thing.stand :: CFrame) - Vector3.new(0, 400, 0)) -- out of sight until it is put back
		else
			model:PivotTo(f.turn + f.at)
		end
	end
end

local function tidy()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for i = #fallen, 1, -1 do
		local thing = fallen[i]
		if (thing.base.Position - eye).Magnitude > AWAY then
			table.remove(fallen, i)
			thing.model:PivotTo(thing.stand :: CFrame)
			thing.down = false
		end
	end
end

function Breakables.start()
	task.spawn(function()
		local city = Workspace:WaitForChild("City")
		local watched: { [Instance]: boolean } = {}
		local function group(item: Instance)
			if item:IsA("Model") and item.Name == "Props" and not watched[item] then
				watched[item] = true
				item.ChildAdded:Connect(add)
				item.ChildRemoved:Connect(remove)
				for _, model in item:GetChildren() do
					add(model)
				end
			end
		end
		city.ChildAdded:Connect(group)
		for _, item in city:GetChildren() do
			group(item)
		end
	end)
	local sinceTidy = 0
	RunService.PreSimulation:Connect(function(dt)
		local ride = DriveController.ride
		if ride and not ride.chassis.Anchored then
			check(ride)
		end
		if #flying > 0 then
			fly(math.min(dt, 0.05))
		end
		sinceTidy += dt
		if sinceTidy > 1 then
			sinceTidy = 0
			tidy()
		end
	end)
end

return Breakables
