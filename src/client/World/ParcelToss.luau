--!strict
--[[
	Both ends of a delivery. At the pickup somebody at the door (World/Shopkeeper) throws the parcel onto the roof, wherever the car has got to by
	then: it dips on its springs and dust puffs up. The car is loaded from the moment the parcel leaves the door, so nobody
	has to wait for it.

	At the other end the parcel leaps off the roof, turns over twice in the air and thumps down on the doorstep, where it
	stays for a while. Only to look at: the server has already paid, the player keeps driving, and the camera does no more than
	glance over. The results wait for it to land (UI/Results).

	Every kind of job has its own parcel (Shared/Parcels) and its own way of flying (STYLES), at both ends.

	The doorstep comes from the map data (`step` in CityData). A city block without a door of its own has none, so there the
	parcel goes to the foot of the wall across the pavement. A few pickups have no building there either (a petrol station, a
	square, a park): there they stand beside the road with a pallet of boxes.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityData = require(Shared.CityData)
local Parcels = require(Shared.Parcels)
local RoadNetwork = require(Shared.RoadNetwork)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local FollowCamera = require(script.Parent.Parent.Drive.FollowCamera)
local Store = require(script.Parent.Parent.Store)
local StyleConfig = require(Shared.StyleConfig)
local Shopkeeper = require(script.Parent.Shopkeeper)

local ParcelToss = {}
local SHORTEST, LONGEST = 0.75, 1.15 -- seconds in the air, for the nearest and the furthest door
local HOP = 0.26 -- the little bounce after landing
local STAYS = 14 -- seconds on the doorstep
local CATCH_SHORT, CATCH_LONG = 0.6, 0.85 -- seconds from the door to the roof
local CATCH_FAR = 160 -- studs; further off than this the car was moved, and the parcel is simply there
local CATCH_WAIT = 1 -- longest the thrown box stands in for the real one, if that is late
local STAND_NEAR, STAND_GONE = 300, 340 -- studs from the car at which the shopkeeper comes and goes; the town is loaded that far
local STAND_MOVES = 220 -- and at which they move
local BESIDE = 5 -- studs from the middle of the pallet to the shopkeeper
local SWING = 0.12 -- seconds from the news that it is loaded to the parcel leaving their hands
local STAND_ROOM = Vector3.new(7, 5, 7)
local CLEAR = 3 -- studs of air a surface needs above it to be a doorstep, and not the ground under a porch
local SCENERY = { Plants = true, Props = true, Cars = true, Backdrop = true, Roadside = true }

type Style = {
	time: number, -- times the usual time in the air
	arc: number, -- and the usual height
	turns: number, -- whole turns, so it lands the right way up. None at all sways instead
	floats: boolean?, -- slows down towards the end
	dip: number, -- studs a second the car is pushed down at
	dust: number, -- of the usual amount
	whoosh: number, -- pitch
	thump: { number }, -- volume and pitch
	trail: Color3?,
	sparkle: boolean?,
	also: { any }?, -- another sound as it lands: name, volume, pitch
}
local USUAL: Style = { time = 1, arc = 1, turns = 2, dip = 13, dust = 1, whoosh = 1.3, thump = { 0.8, 1.35 } }
local STYLES: { [string]: Style } = {
	-- a careful lob that barely touches down
	Fragile = { time = 1.4, arc = 1.35, turns = 0, floats = true, dip = 5, dust = 0.35, whoosh = 0.95, thump = { 0.4, 1.7 } },
	-- flat, fast and spinning, with a streak behind it
	Express = { time = 0.7, arc = 0.55, turns = 3, dip = 13, dust = 1, whoosh = 1.6, thump = { 0.8, 1.5 }, trail = Color3.fromRGB(255, 150, 50) },
	-- one box after another; each adds a bit
	MultiDrop = { time = 0.9, arc = 1, turns = 2, dip = 7, dust = 0.5, whoosh = 1.35, thump = { 0.7, 1.35 } },
	-- a heavy steel case
	Secure = { time = 1.1, arc = 0.8, turns = 1, dip = 17, dust = 1.4, whoosh = 0.8, thump = { 1.1, 0.8 }, also = { "Door", 0.9, 0.75 } },
	VIP = { time = 1.15, arc = 1.1, turns = 1, dip = 10, dust = 0.4, whoosh = 1.15, thump = { 0.6, 1.5 }, sparkle = true, also = { "Coin", 0.6, 1.2 } },
}
local STAGGER = 0.17 -- seconds between the boxes of a multi-drop

local folder: Folder

local function rayFor(ground: boolean): RaycastParams?
	local city = Workspace:FindFirstChild("City")
	if not city then
		return nil
	end
	local solid: { Instance } = { Workspace.Terrain }
	for _, group in city:GetChildren() do
		if not SCENERY[group.Name] and (ground or group.Name ~= "Ground") then
			table.insert(solid, group)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = solid
	params.IgnoreWater = true
	return params
end

-- The floor at this spot: the lowest surface somebody could stand on. `level` is the height of the road
local function floor(x: number, z: number, level: number): number
	local params = rayFor(true)
	local best, above = nil :: number?, math.huge
	local from = level + 26
	while params and from > level - 12 do
		local hit = Workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, level - 12 - from, 0), params)
		if not hit then
			break
		end
		local y = hit.Position.Y
		if hit.Normal.Y > 0.6 and above - y >= CLEAR then
			best = y
		end
		above = math.min(above, y)
		from = y - 0.15
	end
	return best or level
end

-- Where a parcel for this address lands, which way is out of the door, and whether there is no building there at all
function ParcelToss.doorstep(id: string, level: number): (Vector3, Vector3, boolean)
	local location = RoadNetwork.LocationById[id] :: any
	local kerb = Vector3.new(location.x, 0, location.z)
	local x, z
	local open = false
	if location.step then
		x, z = location.step[1], location.step[2]
	else
		-- straight over the pavement, away from the road
		local a, b = CityData.Nodes[location.edge[1]], CityData.Nodes[location.edge[2]]
		local along = Vector3.new(b.x - a.x, 0, b.z - a.z).Unit
		local away = Vector3.new(-along.Z, 0, along.X)
		if (kerb - Vector3.new(a.x, 0, a.z)):Dot(away) < 0 then
			away = -away
		end
		local params = rayFor(false)
		local hit = params and Workspace:Raycast(kerb + Vector3.new(0, level + 3, 0), away * 70, params)
		open = not hit or hit.Instance:FindFirstAncestor("StorageTank") ~= nil
		local spot = kerb + away * (if hit then math.max(8, hit.Distance - 2.6) else 18)
		x, z = spot.X, spot.Z
	end
	local out = kerb - Vector3.new(x, 0, z)
	return Vector3.new(x, floor(x, z, level), z), if out.Magnitude > 0.1 then out.Unit else Vector3.zAxis, open
end

type Stand = { id: string, job: string, pallet: Model?, keeper: Shopkeeper.Shopkeeper?, at: Vector3 }
local stand: Stand? = nil

-- Puts the shopkeeper of this pickup at the door. Without a building: beside the road where there is room, with a pallet
local function putStand(job: any, car: Vector3): Stand
	local id = job.pickup
	local location = RoadNetwork.LocationById[id] :: any
	local kerb = Vector3.new(location.x, 0, location.z)
	local made: Stand = { id = id, job = job.id, pallet = nil, keeper = nil, at = kerb }
	local params = rayFor(true)
	local road = params and Workspace:Raycast(kerb + Vector3.new(0, car.Y + 200, 0), Vector3.new(0, -500, 0), params)
	if not road then
		return made
	end
	local function man(at: Vector3, out: Vector3)
		made.keeper = Shopkeeper.new(folder, id, location.kind, at, out, job.type, #job.dropoffs)
	end
	local level = floor(kerb.X, kerb.Z, road.Position.Y)
	local door, out, open = ParcelToss.doorstep(id, level)
	if not open then
		man(door, out)
		return made
	end
	local along = Vector3.new(-out.Z, 0, out.X)
	local city = (Workspace :: any).City
	local ground, props = city:FindFirstChild("Ground"), city:FindFirstChild("Props")
	-- benches and other small things cannot be found by GetPartBoundsInBox
	local small: { { at: CFrame, half: Vector3 } } = {}
	for _, prop in if props then props:GetChildren() else {} do
		if prop:IsA("Model") and (prop:GetPivot().Position - kerb).Magnitude < 60 then
			local at, size = prop:GetBoundingBox()
			table.insert(small, { at = at, half = size / 2 })
		end
	end
	local function clear(base: Vector3, room: number): boolean
		for _, prop in small do
			local off = prop.at:PointToObjectSpace(Vector3.new(base.X, prop.at.Position.Y, base.Z)):Abs() - prop.half
			if math.max(off.X, off.Z) < room then
				return false
			end
		end
		return true
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { ground, Workspace.Terrain }
	for _, deep in { 15, 19, 24 } do
		for _, aside in { 0, 8, -8, 16, -16 } do
			local spot = kerb - out * deep + along * aside
			local base = Vector3.new(spot.X, floor(spot.X, spot.Z, level), spot.Z)
			local way = RoadNetwork.snap(spot.X, spot.Z)
			local free = way.off > way.half + 5 and math.abs(base.Y - level) < 5
			local box = CFrame.lookAt(base, base + out)
			local side = base + along * BESIDE
			side = Vector3.new(side.X, floor(side.X, side.Z, level), side.Z)
			free = free and math.abs(side.Y - base.Y) < 2 and clear(base, STAND_ROOM.X / 2 + 1) and clear(side, 2)
			local whole = STAND_ROOM + Vector3.new(BESIDE, 0, 0)
			if
				free
				and #Workspace:GetPartBoundsInBox(box * CFrame.new(BESIDE / 2 * box.RightVector:Dot(along), 0.6 + STAND_ROOM.Y / 2, 0), whole, overlap) == 0
			then
				local pallet = ReplicatedStorage:WaitForChild("Assets").Props.Pallet:Clone() :: Model
				pallet.Name = "PickupPallet"
				local middle, size = pallet:GetBoundingBox()
				pallet:PivotTo(box * CFrame.Angles(0, 0.25, 0) * CFrame.new(0, size.Y / 2, 0) * middle:ToObjectSpace(pallet:GetPivot()))
				pallet.Parent = folder
				made.pallet, made.at = pallet, base
				man(side, out)
				return made
			end
		end
	end
	return made
end

-- Twice a second: somebody at the pickup we are driving to, and away with them once they are out of sight
local function tendStand()
	local ride = DriveController.ride
	local d = Store.get("Delivery")
	local car = ride and ride.chassis.Position
	if stand and car then
		local far = Vector3.new(car.X - stand.at.X, 0, car.Z - stand.at.Z).Magnitude
		local needed = d and d.stage == "ToPickup" and d.job.id == stand.job and d.job.pickup == stand.id
		if far > STAND_GONE or (not needed and d and d.stage == "ToPickup") then
			if stand.pallet then
				stand.pallet:Destroy()
			end
			if stand.keeper then
				stand.keeper.model:Destroy()
			end
			stand = nil
		end
	end
	if not stand and car and d and d.stage == "ToPickup" then
		local location = RoadNetwork.LocationById[d.job.pickup]
		if location and Vector3.new(car.X - location.x, 0, car.Z - location.z).Magnitude < STAND_NEAR then
			stand = putStand(d.job, car)
		end
	end
end

local function moveKeeper(dt: number)
	local keeper, ride = stand and stand.keeper, DriveController.ride
	local car = ride and ride.chassis.Position
	if keeper and car and (car - keeper.feet.Position).Magnitude < STAND_MOVES then
		local d = Store.get("Delivery")
		Shopkeeper.ready(keeper, d and d.stage == "ToPickup" and d.loading == true)
		Shopkeeper.step(keeper, dt, car)
	end
end

-- `on` is what the dust rises from: the ground, or a moving car, which takes it along for a bit
local function dust(at: Vector3, share: number, on: BasePart?)
	local spot = Instance.new("Attachment")
	spot.Name = "ParcelDust"
	spot.Parent = on or Workspace.Terrain
	spot.WorldPosition = at
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Color = ColorSequence.new(Color3.fromRGB(226, 222, 212))
	puff.Lifetime, puff.Speed = NumberRange.new(0.4, 0.75), NumberRange.new(4, 8)
	puff.SpreadAngle, puff.Drag = Vector2.new(80, 80), 5
	puff.Size = NumberSequence.new(0.8, 3.2)
	puff.Transparency = NumberSequence.new(0.45, 1)
	if on then -- quicker and thicker, or the parcel hides all of it from the camera behind the car
		puff.VelocityInheritance, puff.ZOffset, puff.LightInfluence = 0.8, 1.5, 0.5
		puff.Lifetime, puff.Speed = NumberRange.new(0.45, 0.8), NumberRange.new(9, 15)
		puff.SpreadAngle, puff.Rotation = Vector2.new(85, 85), NumberRange.new(0, 360)
		puff.Size = NumberSequence.new(1.2, 4)
		puff.Transparency = NumberSequence.new(0.05, 1)
	end
	puff.Enabled = false
	puff.Parent = spot
	puff:Emit(math.ceil((if on then 24 else 12) * share))
	task.delay(1.5, spot.Destroy, spot)
end

-- Gold glitter: a little on the way (`rate`), and a burst where it lands
local function glitter(parent: Instance, rate: number): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	made.Color = ColorSequence.new(Color3.fromRGB(255, 214, 96))
	made.LightEmission, made.LightInfluence, made.ZOffset = 0.8, 0, 1.5
	made.Lifetime, made.Speed = NumberRange.new(0.35, 0.75), NumberRange.new(3, 9)
	made.SpreadAngle, made.Drag = Vector2.new(180, 180), 3
	made.Size = NumberSequence.new(0.6, 0)
	made.Rate, made.Enabled = rate, rate > 0
	made.Parent = parent
	return made
end

local function burst(at: Vector3, on: BasePart?)
	local spot = Instance.new("Attachment")
	spot.Name = "ParcelGlitter"
	spot.Parent = on or Workspace.Terrain
	spot.WorldPosition = at
	local made = glitter(spot, 0)
	made.Speed, made.VelocityInheritance = NumberRange.new(7, 14), if on then 0.9 else 0
	made:Emit(26)
	task.delay(1.2, spot.Destroy, spot)
end

type Piece = { model: Model, half: number, body: BasePart, extras: { any } }

local function newParcel(name: string, kind: string, index: number, at: CFrame): Piece
	local style = STYLES[kind] or USUAL
	local parcel, half = Parcels.piece(kind, index)
	parcel.Name = name
	parcel:PivotTo(at)
	parcel.Parent = folder
	local body = parcel:FindFirstChildWhichIsA("BasePart") :: BasePart
	local extras: { any } = {}
	if style.trail then
		local left, right = Instance.new("Attachment"), Instance.new("Attachment")
		left.Position, right.Position = Vector3.new(-1.1, 0, 0), Vector3.new(1.1, 0, 0)
		left.Parent, right.Parent = body, body
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = left, right
		trail.Color = ColorSequence.new(style.trail :: Color3)
		trail.Transparency = NumberSequence.new(0.25, 1)
		trail.WidthScale = NumberSequence.new(1, 0.2)
		trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.FaceCamera = 0.28, 0.5, 0, true
		trail.Parent = body
		table.insert(extras, trail)
	end
	if style.sparkle then
		table.insert(extras, glitter(body, 45))
	end
	return { model = parcel, half = half, body = body, extras = extras }
end

-- Where a parcel is at `t` (0 to 1) between two resting places
local function along(style: Style, from: CFrame, to: CFrame, t: number): CFrame
	local u = if style.floats then math.sin(t * math.pi / 2) else t
	local way = to.Position - from.Position
	local flat = Vector3.new(way.X, 0, way.Z)
	local axis = if flat.Magnitude > 0.1 then Vector3.yAxis:Cross(flat.Unit) else Vector3.xAxis -- end over end, the way it flies
	local arc = (3 + flat.Magnitude * 0.09) * style.arc
	local at = from.Position + way * u + Vector3.new(0, arc * 4 * u * (1 - u), 0)
	local spin = if style.turns > 0 then u * style.turns * 2 * math.pi else math.sin(t * math.pi * 2) * 0.16
	return CFrame.new(at) * CFrame.fromAxisAngle(axis, spin) * from.Rotation:Lerp(to.Rotation, u)
end

-- It has come down, on the ground or `on` a car. `lift` makes each box of a stack sound a little higher
local function land(piece: Piece, style: Style, bottom: Vector3, on: BasePart?, lift: number)
	for _, extra in piece.extras do
		extra.Enabled = false
	end
	local from = on or piece.body
	Audio.playAt("Landing", from, style.thump[1], style.thump[2] * lift)
	local also = style.also
	if also then
		Audio.playAt(also[1], from, also[2], also[3])
	end
	dust(bottom, style.dust, on)
	if style.sparkle then
		burst(bottom + Vector3.new(0, piece.half, 0), on)
	end
end

-- Hides or shows the parcel on the roof, for this player only. False when there is none
local function showLoaded(model: Model, shown: boolean): boolean
	local loaded = model:FindFirstChild("Cargo")
	if not loaded then
		return false
	end
	for _, part in loaded:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if shown then 0 else 1
		elseif part:IsA("SurfaceGui") then
			part.Enabled = shown
		end
	end
	StyleConfig.liftHat(model, if shown then nil else Vector3.zero) -- the hat stays on the roof until the parcel is there
	return true
end

local function roofOf(ride: DriveController.Ride): CFrame
	return ride.model:GetPivot() * Parcels.spot(ride.id)
end

local function fly(piece: Piece, style: Style, from: CFrame, floorAt: Vector3, out: Vector3, seconds: number)
	local parcel = piece.model
	local rest = CFrame.lookAt(Vector3.zero, out) * CFrame.Angles(0, 0.3, 0) + floorAt + Vector3.new(0, piece.half, 0) -- a little askew, as if thrown
	local side = rest.RightVector
	local hop = math.min(1, style.dip / 13) * (if style.turns == 1 then 0.5 else 1) -- soft and heavy things hardly bounce

	local t, landed = 0, false
	while parcel.Parent and t < seconds + HOP do
		t += RunService.PreRender:Wait()
		if t < seconds then
			parcel:PivotTo(along(style, from, rest, t / seconds))
		else
			if not landed then
				landed = true
				land(piece, style, floorAt, nil, 1.1)
			end
			local u = math.min(1, (t - seconds) / HOP)
			local up = 4 * u * (1 - u) * hop
			parcel:PivotTo(CFrame.new(rest.Position + Vector3.new(0, up * 0.7, 0)) * CFrame.fromAxisAngle(side, up * 0.16) * rest.Rotation)
		end
	end
	if not parcel.Parent then
		return
	end
	parcel:PivotTo(rest)
	task.wait(STAYS)
	for _, part in parcel:GetDescendants() do
		if part:IsA("BasePart") or part:IsA("Decal") then
			TweenService:Create(part, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		elseif part:IsA("SurfaceGui") then
			part.Enabled = false
		end
	end
	task.delay(0.7, parcel.Destroy, parcel)
end

-- Throws the parcel for this door of a job from the car. Returns how long it is in the air, or 0 when there is nothing to see
function ParcelToss.throw(job: any, stop: number): number
	local ride = DriveController.ride
	local id, last = job.dropoffs[stop], stop >= #job.dropoffs
	if not ride or not RoadNetwork.LocationById[id] then
		return 0
	end
	local from = roofOf(ride)
	local at, out = ParcelToss.doorstep(id, ride.chassis.Position.Y - 2)
	local far = (at - from.Position).Magnitude
	if far > 160 then
		return 0
	end
	if last then -- the server takes it off as well, but word of that can come a moment later
		showLoaded(ride.model, false)
	end

	local style = STYLES[job.type] or USUAL
	local index = Parcels.count(job.type, #job.dropoffs - stop + 1) -- the top one of a stack
	local piece = newParcel("ThrownParcel", job.type, index, from)
	from *= Parcels.place(job.type, index, piece.half)
	piece.model:PivotTo(from)
	local seconds = (SHORTEST + (LONGEST - SHORTEST) * math.clamp((far - 15) / 45, 0, 1)) * style.time
	Audio.play("Whoosh", 0.7, style.whoosh * 0.9)
	FollowCamera.glance(at, seconds + HOP + 0.3)
	task.spawn(fly, piece, style, from, at, out, seconds)
	return seconds + HOP
end

-- From the door to the roof. The far end of the arc moves with the car, so it lands however fast that is going
-- Without a `keeper` it comes out of the door by itself
local function catch(ride: DriveController.Ride, job: any, start: Vector3, out: Vector3, seconds: number, keeper: Shopkeeper.Shopkeeper?)
	local kind = job.type
	local style = STYLES[kind] or USUAL
	local from = CFrame.lookAt(Vector3.zero, out) + start
	local pieces: { Piece }, places: { CFrame }, origins: { CFrame } = {}, {}, {}
	local count, down = Parcels.count(kind, #job.dropoffs), 0
	local function wanted(): boolean
		local d = Store.get("Delivery")
		if not d then -- false once the job is over
			return false
		end
		return DriveController.ride == ride and d.job.id == job.id and d.stage == "ToDropoff"
	end
	local function clear()
		for _, piece in pieces do
			piece.model:Destroy()
		end
	end

	local t, waited = 0, 0
	if keeper then
		t = -SWING
		Shopkeeper.swing(keeper)
	end
	while true do
		showLoaded(ride.model, false) -- every frame, as it can arrive after the news of it
		local dt = RunService.PreRender:Wait()
		t += dt
		local roof = roofOf(ride)
		if not wanted() or (roof.Position - start).Magnitude > CATCH_FAR then
			break
		end
		for i = 1, count do
			local since = t - (i - 1) * STAGGER
			if since < 0 then
				break -- still inside
			end
			local piece = pieces[i]
			if not piece then
				origins[i] = if keeper then Shopkeeper.release(keeper) else from
				if keeper and i == count then
					task.delay(0.15, Shopkeeper.wave, keeper)
				end
				piece = newParcel("CaughtParcel", kind, i, origins[i])
				pieces[i], places[i] = piece, Parcels.place(kind, i, piece.half)
				Audio.play("Whoosh", 0.7, style.whoosh)
			end
			local spot = roof * places[i]
			piece.model:PivotTo(along(style, origins[i], spot, math.min(1, since / seconds)))
			if since >= seconds and down < i then
				down = i
				land(piece, style, spot.Position - Vector3.new(0, piece.half, 0), ride.chassis, 1 + (i - 1) * 0.12)
				DriveController.dip(style.dip)
			end
		end
		if down == count then
			waited += dt
			if ride.model:FindFirstChild("Cargo") or waited > CATCH_WAIT then
				break
			end
		end
	end
	clear()
	showLoaded(ride.model, true)
end

-- Throws the parcel of this job out of the door of `pickup` and onto the car. Returns how long it is in the air, or 0
function ParcelToss.collect(job: any): number
	local ride = DriveController.ride
	local pickup = job.pickup
	if not ride or not RoadNetwork.LocationById[pickup] then
		return 0
	end
	local at, out = ParcelToss.doorstep(pickup, ride.chassis.Position.Y - 2)
	local start = at - out * 1.5 + Vector3.new(0, 3, 0) -- chest height, in the doorway
	local keeper = if stand and stand.id == pickup then stand.keeper else nil
	if keeper then
		start = keeper.hands.Position
	end
	local far = (start - ride.chassis.Position).Magnitude
	if far > CATCH_FAR then
		return 0
	end
	local seconds = CATCH_SHORT + (CATCH_LONG - CATCH_SHORT) * math.clamp((far - 15) / 45, 0, 1)
	seconds *= (STYLES[job.type] or USUAL).time
	FollowCamera.glance(start, seconds * 0.5)
	task.spawn(catch, ride, job, start, out, seconds, keeper)
	return (if keeper then SWING else 0) + seconds + (Parcels.count(job.type, #job.dropoffs) - 1) * STAGGER
end

function ParcelToss.start()
	folder = Instance.new("Folder")
	folder.Name = "ThrownParcels"
	folder.Parent = Workspace

	task.spawn(function()
		while true do
			tendStand()
			task.wait(0.5)
		end
	end)

	RunService.PreRender:Connect(moveKeeper)

	-- one for every door of a round; the last one is thrown when the pay arrives
	local job, stop = "", 0
	local collecting = "" -- the job that is on its way to the pickup
	Store.on("Delivery", function(d)
		if d and d.stage == "ToDropoff" and d.job.id == collecting then
			ParcelToss.collect(d.job)
		end
		collecting = if d and d.stage == "ToPickup" then d.job.id else ""
		if not d or d.stage ~= "ToDropoff" then
			job = ""
			return
		end
		if d.job.id == job and d.stop > stop then
			ParcelToss.throw(d.job, stop)
		end
		job, stop = d.job.id, d.stop
	end)
end

return ParcelToss
