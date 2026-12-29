--!strict
--[[
	Draws the racers of our own that fill the grid (RaceService, RaceDriver). The server says ten times a second how far
	round the lap each of them is; in between they are moved along RaceTrack here, so they glide instead of jumping.
	Everybody near the speedway sees them. Cars in a race go through each other. With EventConfig.Town.Race.solid ours do
	have a body for a player who is racing: a heavy box that is driven to where the server says, that our car bumps into and
	can only shove aside a little.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local RaceTrack = require(Shared.RaceTrack)
local SoundConfig = require(Shared.SoundConfig)
local StyleConfig = require(Shared.StyleConfig)
local TakedownConfig = require(Shared.TakedownConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleGeometry = require(Shared.VehicleGeometry)
local VehicleTemplates = require(Shared.VehicleTemplates)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Parent.UI.Plate)
local Blast = require(script.Parent.Blast)

local Racers = {}
Racers.s = nil :: number? -- how far round our own car is while we are racing (RaceRun)
Racers.show = nil :: number? -- while our finish is shown in slow motion: the speed our car comes past with

type Wheel = { model: Model, rest: CFrame, front: boolean }
type Racer = {
	id: number,
	name: string,
	car: string,
	style: any,
	-- what the server last said
	told: { s: number, side: number, speed: number, slide: number, at: number }?,
	-- where it is drawn
	s: number,
	side: number,
	speed: number,
	slide: number,
	heading: number, -- extra, from moving across the track
	roll: number,
	pitch: number,
	spin: number,
	steer: number,
	pace: number, -- times our own speed, while the finish is filmed
	model: Model?,
	wheels: { Wheel },
	low: Sound?,
	high: Sound?,
	note: number,
	hull: Part?,
	tag: BillboardGui?,
	thrownAt: number?, -- blown up by a nitro takedown
}
local racers: { Racer } = {}
local race = 0 -- the one they are in
local folder: Folder

local DRAW = 1100 -- studs from the camera that they are drawn
local SOLID = 130 -- studs from our car that they have a body
local LATE = 0.5 -- the longest they carry on without news, seconds
local SNAP = 40 -- studs behind the news before they are simply put there
local HULL_Y = 3 -- the middle of the body above the road
local WEIGHT, PUSH = 1.1, 130 -- of a racer against our own car, and the most it speeds up or brakes with
local KNOCK, NUDGE = 14, 4 -- the fastest it runs into a moving car, and into one that has all but stopped
local APART, ROOM = 13, 4 -- when the finish is filmed: studs of clear road round our car, and between two others
local THROW, FLIPS = 12, 2 -- studs up and times over that a car is thrown by a takedown
local AIR = 0.62 -- share of the time it is down that it spends in the air
local SPREAD = 0.04 -- how much quicker each car ahead of us is then than the one behind it

local function ease(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

local function build(racer: Racer)
	local model = VehicleTemplates.clone(racer.car)
	model.Name = racer.name
	StyleConfig.apply(model, racer.car, racer.style)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch = true, false, false, false
		end
	end
	local g = VehicleGeometry[racer.car]
	local pivot = model:GetPivot()
	local wheels = model:FindFirstChild("Wheels")
	for _, wheel in if wheels then wheels:GetChildren() else {} do
		local tyre = wheel:FindFirstChild("Tyre")
		if wheel:IsA("Model") and tyre and tyre:IsA("BasePart") then
			wheel.PrimaryPart = nil
			wheel.WorldPivot = pivot.Rotation + tyre.Position
			local rest = pivot:ToObjectSpace(wheel.WorldPivot)
			table.insert(racer.wheels, { model = wheel, rest = rest, front = rest.Z < (g.front + g.back) / 2 })
		end
	end
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	if chassis then -- the engine and the name go with it
		local low, high = "SmallLow", "SmallHigh"
		if VehicleConfig.ById[racer.car].enginePitch[1] < 0.66 then
			low, high = "BigLow", "BigHigh"
		end
		racer.low, racer.high = Audio.create(low, chassis), Audio.create(high, chassis)
		for _, sound in { racer.low, racer.high } :: { Sound } do
			sound.RollOffMinDistance, sound.RollOffMaxDistance, sound.Volume = 14, 220, 0
			if sound.SoundId ~= "" then
				sound:Play()
			end
		end
		local tag = Instance.new("BillboardGui")
		tag.Name = "Name"
		tag.Size = UDim2.fromOffset(140, 24)
		tag.StudsOffsetWorldSpace = Vector3.new(0, g.bodyTop + 2.6, 0)
		tag.MaxDistance = 170
		tag.Adornee = chassis
		Kit.label({
			Parent = tag,
			Text = racer.name:upper(),
			Size = UDim2.fromScale(1, 1),
			TextSize = 17,
			Outline = 1.5,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		tag.Enabled = false
		tag.Parent = model
		racer.tag = tag
	end
	model.WorldPivot = pivot
	model.Parent = folder
	racer.model = model
end

local function clear()
	for _, racer in racers do
		if racer.model then
			racer.model:Destroy()
		end
		if racer.hull then
			racer.hull:Destroy()
		end
	end
	racers = {}
end

local function road(racer: Racer): CFrame
	local x, z, heading = RaceTrack.at(racer.s, racer.side)
	return CFrame.new(x, 0, z) * CFrame.Angles(0, heading + racer.heading, 0)
end

-- Where the server has it now, worked out from what it last said
local function glide(racer: Racer, dt: number)
	local told = racer.told
	if not told then
		return
	end
	local was = racer.speed
	local show = Racers.show
	if show then
		racer.s += show * racer.pace * dt
	else
		local late = math.clamp(Workspace:GetServerTimeNow() - told.at, 0, LATE)
		local s, side = told.s + told.speed * late, told.side + told.slide * math.min(late, 0.2)
		if math.abs(s - racer.s) > SNAP then
			racer.s, racer.side = s, side
		else
			racer.s += told.speed * dt
			racer.s += (s - racer.s) * ease(7, dt)
			racer.side += (side - racer.side) * ease(7, dt)
		end
		racer.speed += (told.speed - racer.speed) * ease(10, dt)
		racer.slide += (told.slide - racer.slide) * ease(6, dt)
	end
	-- nose into the turn, and a body that leans out of it and dips under braking
	local bend = RaceTrack.bend(racer.s)
	local e = ease(5, dt)
	racer.heading += (-math.atan2(racer.slide, math.max(racer.speed, 14)) - racer.heading) * e
	racer.roll += (math.clamp(racer.speed * racer.speed * bend * 0.0004, -0.05, 0.05) - racer.roll) * e
	racer.pitch += (math.clamp((racer.speed - was) / math.max(dt, 1 / 240) * 0.0004, -0.03, 0.02) - racer.pitch) * e
	racer.steer += (math.clamp(bend * 13 * 1.6 + racer.slide * 0.02, -0.5, 0.5) - racer.steer) * e
end

-- How deep two cars are in each other, seen from above; nothing or less when they are apart
local function depth(chassis: BasePart, hull: BasePart): number
	local at = chassis.CFrame:PointToObjectSpace(hull.Position)
	local turned = math.abs(chassis.CFrame.LookVector:Dot(hull.CFrame.LookVector))
	local reach = hull.Size.Z / 2 * turned + hull.Size.X / 2 * (1 - turned)
	local width = hull.Size.X / 2 * turned + hull.Size.Z / 2 * (1 - turned)
	return math.min(chassis.Size.Z / 2 + reach - math.abs(at.Z), chassis.Size.X / 2 + width - math.abs(at.X))
end

local lastBump = 0
-- Before each physics step: the bodies of those close to us
local function push(racer: Racer, dt: number)
	local ride, me = DriveController.ride, Store.get("Race")
	local pose = road(racer)
	local near = EventConfig.Town.Race.solid and ride and me and not Racers.show and (ride.chassis.Position - pose.Position).Magnitude < SOLID
	if not ride or not near then
		if racer.hull then
			racer.hull:Destroy()
			racer.hull = nil
		end
		return
	end
	local chassis = ride.chassis
	local g = VehicleGeometry[racer.car]
	local goal = pose * CFrame.new(0, HULL_Y, (g.front + g.back) / 2)
	local hull = racer.hull
	if not hull then
		local new = Instance.new("Part")
		new.Name = "Hull"
		new.Size = Vector3.new(g.width, 4.2, g.length)
		new.Transparency = 1
		new.CanTouch, new.CanQuery, new.CastShadow, new.CanCollide = false, false, false, false
		new.CollisionGroup = "Raiders" -- only bumps into players' cars
		new.CustomPhysicalProperties =
			PhysicalProperties.new(math.clamp(chassis.AssemblyMass * WEIGHT / (new.Size.X * new.Size.Y * new.Size.Z), 0.01, 100), 0.05, 0.1, 100, 1)
		new.CFrame = goal
		new.Parent = folder
		racer.hull, hull = new, new
	end
	local body = hull :: Part
	local way = pose.LookVector * racer.speed
	local away = goal.Position - body.Position
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude > 25 then
		body.CFrame, body.AssemblyLinearVelocity, away = goal, way, Vector3.zero
	end
	-- one that ends up inside us, after a reset for example, is let through until it is out again
	local deep = depth(chassis, body)
	if chassis.Anchored or deep > 2.5 then
		body.CanCollide = false
	elseif deep <= 0 then
		body.CanCollide = true
	end
	local now = body.AssemblyLinearVelocity
	local change = way + away * 7 - Vector3.new(now.X, 0, now.Z)
	if change.Magnitude > PUSH * dt then
		change = change.Unit * PUSH * dt
	end
	local vx, vz = now.X + change.X, now.Z + change.Z
	local ours = chassis.AssemblyLinearVelocity
	local towards = Vector3.new(chassis.Position.X - body.Position.X, 0, chassis.Position.Z - body.Position.Z)
	if body.CanCollide and towards.Magnitude > 0.1 then
		towards = towards.Unit
		local most = (if math.sqrt(ours.X ^ 2 + ours.Z ^ 2) > 25 then KNOCK else NUDGE) + math.max(0, -deep) * 6
		local over = (vx - ours.X) * towards.X + (vz - ours.Z) * towards.Z - most
		if over > 0 then
			vx, vz = vx - towards.X * over, vz - towards.Z * over
		end
	end
	-- level with our own wheels, so it never climbs on top or slips underneath
	local floor = chassis.Position.Y - ride.height
	body.AssemblyLinearVelocity = Vector3.new(vx, math.clamp((floor + HULL_Y - body.Position.Y) * 10, -30, 30), vz)
	local tilt = body.CFrame.UpVector:Cross(Vector3.yAxis) * 12
	body.AssemblyAngularVelocity = Vector3.new(tilt.X, math.clamp(body.CFrame.LookVector:Cross(goal.LookVector).Y * 9, -4, 4), tilt.Z)

	local closing = (ours - now).Magnitude
	if body.CanCollide and deep > -0.4 and closing > 9 and os.clock() - lastBump > 0.8 then
		lastBump = os.clock()
		DriveController.thudAt = lastBump
		Audio.play("Bump")
		DriveController.impact = math.max(DriveController.impact, math.clamp(closing / 60, 0.2, 0.5))
	end
end

-- Engine note through fake gears, like VehicleEffects
local function sing(racer: Racer, dt: number)
	local low, high = racer.low, racer.high
	if not low or not high then
		return
	end
	local stats = VehicleConfig.ById[racer.car]
	local gear = math.clamp(racer.speed / stats.topSpeed, 0, 1) * stats.gears
	local revs = if gear >= stats.gears - 0.01 then 1 else 0.35 + 0.65 * (gear % 1)
	revs = math.max(revs * math.min(1, 0.3 + gear), 0.12)
	local pitch = stats.enginePitch
	local goal = (pitch[1] + (pitch[2] - pitch[1]) * revs) * (if Racers.show then 0.7 else 1)
	racer.note += (goal - racer.note) * (1 - math.exp(-9 * dt))
	low.PlaybackSpeed, high.PlaybackSpeed = racer.note, racer.note * 0.62
	low.Volume = SoundConfig[low.Name].volume * 0.7 * (1 - 0.6 * revs)
	high.Volume = SoundConfig[high.Name].volume * 0.7 * math.clamp(revs * 1.3 - 0.3, 0, 1)
end

local function draw(racer: Racer, dt: number)
	local model = racer.model
	if not model then
		return
	end
	local pose = road(racer)
	local hull = racer.hull
	if hull then -- it has been bumped into, perhaps
		local g = VehicleGeometry[racer.car]
		local at = hull.CFrame * CFrame.new(0, -HULL_Y, -(g.front + g.back) / 2)
		pose = CFrame.new(at.X, 0, at.Z) * at.Rotation
	end
	local thrown = racer.thrownAt
	if thrown then
		local t = (os.clock() - thrown) / (TakedownConfig.Racer.Down * AIR)
		if t >= 1 then
			racer.thrownAt = nil
		else -- up, over and back on its wheels
			pose *= CFrame.new(0, 4 * THROW * t * (1 - t) + 1.5, 0) * CFrame.Angles(0, 0, FLIPS * 2 * math.pi * t * t * (3 - 2 * t)) * CFrame.new(0, -1.5, 0)
		end
	end
	model:PivotTo(pose * CFrame.new(0, 1, 0) * CFrame.Angles(racer.pitch, 0, racer.roll) * CFrame.new(0, -1, 0))
	racer.spin += (if Racers.show then Racers.show * racer.pace else racer.speed) * dt / (VehicleGeometry[racer.car].wheel / 2)
	for _, wheel in racer.wheels do
		wheel.model:PivotTo(pose * wheel.rest * CFrame.Angles(0, if wheel.front then -racer.steer else 0, 0) * CFrame.Angles(-racer.spin, 0, 0))
	end
	sing(racer, dt)
end

-- Our finish is about to be shown from the grandstand on the right. The picture has just changed, so nobody sees the others
-- move over: nobody is next to us any more, and whoever is ahead is on the far side, where they do not hide our car.
-- The further from us, the more they draw away or drop back, so nobody drives through anybody.
function Racers.film(speed: number, side: number)
	Racers.show = speed
	local ours = Racers.s
	if not ours then
		return
	end
	local order = table.clone(racers)
	table.sort(order, function(a, b)
		return math.abs(RaceTrack.gap(ours, a.s)) < math.abs(RaceTrack.gap(ours, b.s))
	end)
	local ride = DriveController.ride
	local free = APART + (if ride then VehicleGeometry[ride.id].length / 2 else 0)
	local ahead, behind, first, last = free, free, 1, 1
	for _, racer in order do
		local gap, half = RaceTrack.gap(ours, racer.s), VehicleGeometry[racer.car].length / 2
		if gap >= 0 then
			ahead = math.max(ahead + half, gap)
			racer.s, racer.side = ours + ahead, math.clamp(racer.side, -19, math.max(side - 3, -19))
			ahead += half + ROOM
			first += SPREAD
			racer.pace = first
		else
			behind = math.max(behind + half, -gap)
			racer.s = ours - behind
			behind += half + ROOM
			last -= SPREAD
			racer.pace = last
		end
	end
end

-- Names would lie on top of each other in a pack. A racer sees those of the car ahead and the car behind, and only while
-- racing; somebody who only watches sees them all.
local function names()
	local ours, me = Racers.s, Store.get("Race")
	local ahead: Racer?, behind: Racer? = nil, nil
	local least, most = math.huge, -math.huge
	if me and ours and me.stage == "Race" and not Racers.show then
		for _, racer in racers do
			local gap = RaceTrack.gap(ours, racer.s)
			if gap >= 0 and gap < least then
				ahead, least = racer, gap
			elseif gap < 0 and gap > most then
				behind, most = racer, gap
			end
		end
	end
	for _, racer in racers do
		if racer.tag then
			racer.tag.Enabled = not me or racer == ahead or racer == behind
		end
	end
end

-- Shows one of ours being blown up. Returns where, if it is near enough to be drawn
function Racers.toss(id: number): Vector3?
	for _, racer in racers do
		local model = racer.model
		if racer.id == id and model and racer.told then
			if not racer.thrownAt then
				racer.thrownAt = os.clock()
				local chassis = model:FindFirstChild("Chassis")
				if chassis and chassis:IsA("BasePart") then
					Blast.burn(chassis, TakedownConfig.Racer.Down)
				end
			end
			return road(racer).Position
		end
	end
	return nil
end

-- Those a nitro takedown could hit, added to the list
function Racers.targets(out: { Blast.Target }, near: Vector3, reach: number)
	for _, racer in racers do
		if not racer.told or racer.thrownAt then
			continue
		end
		local pose, g = road(racer), VehicleGeometry[racer.car]
		if (pose.Position - near).Magnitude < reach then
			table.insert(out, {
				kind = "Racer",
				id = racer.id,
				name = racer.name,
				cf = pose * CFrame.new(0, HULL_Y, (g.front + g.back) / 2),
				size = Vector3.new(g.width, 4.2, g.length),
				velocity = pose.LookVector * racer.speed,
				model = racer.model,
				blow = function()
					Racers.toss(racer.id)
				end,
			})
		end
	end
end

-- Where everybody in the race is but us, for the small map
function Racers.spots(): { Vector3 }
	local out = {}
	for _, racer in racers do
		if racer.told then
			table.insert(out, road(racer).Position)
		end
	end
	local field, me = Store.get("RaceField"), Store.get("Race")
	local vehicles = Workspace:FindFirstChild("Vehicles")
	for _, car in if field then field.cars else {} do
		local model = if car.userId and vehicles then vehicles:FindFirstChild(tostring(car.userId)) else nil
		local chassis = model and model:FindFirstChild("Chassis")
		if chassis and chassis:IsA("BasePart") and me and car.id ~= me.me then
			table.insert(out, chassis.Position)
		end
	end
	return out
end

function Racers.start()
	folder = Instance.new("Folder")
	folder.Name = "Racers"
	folder.Parent = Workspace
	Store.on("RaceField", function(field)
		if field and field.id == race and #racers > 0 then
			return -- only the time of the start is new
		end
		clear()
		race = if field then field.id else 0
		for _, car in if field then field.cars else {} do
			if car.car then
				table.insert(racers, {
					id = car.id,
					name = car.name,
					car = car.car,
					style = car.style,
					told = nil,
					s = 0,
					side = 0,
					speed = 0,
					slide = 0,
					heading = 0,
					roll = 0,
					pitch = 0,
					spin = 0,
					steer = 0,
					pace = 1,
					model = nil,
					wheels = {},
					low = nil,
					high = nil,
					note = 1,
					hull = nil,
					tag = nil,
				})
			end
		end
	end)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Racers") :: UnreliableRemoteEvent
	remote.OnClientEvent:Connect(function(id: number, at: number, list: { number })
		if id ~= race then
			return
		end
		for i = 1, #list, 5 do
			for _, racer in racers do
				if racer.id == list[i] and (not racer.told or racer.told.at < at) then -- packets can overtake each other
					if not racer.told then
						racer.s, racer.side = list[i + 1], list[i + 2]
					end
					racer.told = { s = list[i + 1], side = list[i + 2], speed = list[i + 3], slide = list[i + 4], at = at }
				end
			end
		end
	end)
	RunService.PreSimulation:Connect(function(dt)
		for _, racer in racers do
			if racer.told then
				push(racer, dt)
			end
		end
	end)
	RunService.PreRender:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if #racers == 0 or not camera then
			return
		end
		local built = false
		for _, racer in racers do
			if not racer.told then
				continue
			end
			glide(racer, dt)
			local near = (road(racer).Position - camera.CFrame.Position).Magnitude < DRAW
			local model = racer.model
			if near and not model and not built then
				built = true -- one a frame
				build(racer)
				model = racer.model
			end
			if model then
				if near ~= (model.Parent ~= nil) then
					model.Parent = if near then folder else nil
				end
				if near then
					draw(racer, dt)
				end
			end
		end
		names()
	end)
end

return Racers
