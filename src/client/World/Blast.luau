--!strict
--[[
	A nitro takedown as arcade racers show it. White-hot flash, a ring of nitro racing out over the road, two balls of fire
	one after the other, long sparks, and the car itself barrel-rolling away in flames, shedding panels and wheels, until
	it comes down, bounces and blows up for good. For whoever did it all this starts in slow motion. Only the wreck is
	slow: the player's own car drives on at full speed, because a takedown must never cost them the race.

	Only looks and noise. What it does to anybody is decided elsewhere (Drive/Takedown, TakedownService).
	Everything here runs on a clock of its own, `t`, which is what is slowed down.
]]
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Audio = require(script.Parent.Parent.Audio)
local Settings = require(script.Parent.Parent.Settings)
local Quality = require(script.Parent.Quality)

local Blast = {}

-- Something a charged nitro can hit. The worlds that draw cars hand these out while somebody is charged.
export type Target = {
	kind: string, -- "Raider", "Racer" or "Traffic", as TakedownService knows them
	id: number,
	owner: number?, -- of a raider: the UserId of who it is after
	name: string, -- for the banner
	cf: CFrame, -- the middle of the car
	size: Vector3,
	velocity: Vector3,
	model: Model?,
	blow: (Vector3) -> (), -- shows it being thrown that way
}

local SLOW, SLOW_FOR, SLOW_OUT = 0.24, 0.42, 0.25 -- how slow, for how many seconds, and how long it takes to speed up again
local LIFE = 3.4 -- seconds until the last of the smoke is gone
local FLASH, SECOND = 0.16, 0.17 -- seconds the flash takes, and until the second ball of fire
local WIDE = 24 -- studs across that the flash grows to
local RING, RING_FOR = 34, 0.5 -- studs that the shockwave runs out, and in how many seconds
local FALL = 95 -- how fast things come down, studs per second squared
local UP = 50 -- studs per second a wreck is thrown up
local BOUNCE, SCRAPE = 0.34, 0.55 -- what is left of its speed after it hits the road: up, and along
local MIDDLE = 2.2 -- studs from the wheels of a car to its middle, which it rolls about
local SEEN = 900 -- studs from the camera; further away it is only noise

local FIRE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 214)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 190, 70)),
	ColorSequenceKeypoint.new(0.65, Color3.fromRGB(255, 86, 20)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 22, 14)),
})
local NITRO = { Color3.fromRGB(120, 214, 255), Color3.fromRGB(178, 96, 255) } -- the shockwave, inside out
local HOT = ColorSequence.new(Color3.fromRGB(255, 244, 200), Color3.fromRGB(255, 120, 30))

type Piece = { part: Part, cf: CFrame, velocity: Vector3, spin: Vector3 }
type Show = { -- one explosion
	at: Vector3,
	age: number, -- seconds of real time
	t: number, -- seconds on its own clock
	slow: boolean,
	parts: { Instance },
	emitters: { ParticleEmitter },
	flash: Part?,
	light: PointLight?,
	corners: { Attachment },
	arcs: { Beam },
	pieces: { Piece },
	second: (() -> ())?,
}
type Flight = { -- one car on its way to the scrapyard
	mid: CFrame,
	velocity: Vector3,
	spin: Vector3,
	floor: number,
	age: number,
	slow: boolean,
	hits: number,
	fire: { ParticleEmitter },
	move: (CFrame) -> (),
	done: () -> (),
}
local shows: { Show } = {}
local flights: { Flight } = {}

local calm = false -- the player asked their device for less motion
pcall(function()
	calm = (GuiService :: any).ReducedMotionEnabled == true
end)

local function tempo(age: number, slow: boolean): number
	if not slow or calm then
		return 1
	end
	return SLOW + (1 - SLOW) * math.clamp((age - SLOW_FOR) / SLOW_OUT, 0, 1)
end

local function far(at: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - at).Magnitude > SEEN
end

local function many(count: number): number
	return math.max(1, math.floor(count * (if Quality.level > 1 then 0.35 elseif Quality.level == 1 then 0.65 else 1)))
end

local function spot(name: string, at: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency = name, size, 1
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.CFrame = CFrame.new(at)
	return part
end

local function puff(parent: Instance, name: string, texture: string, props: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name, made.Texture, made.Enabled = name, `rbxasset://textures/particles/{texture}`, false
	made.Rotation, made.SpreadAngle = NumberRange.new(0, 360), Vector2.new(180, 180)
	for key, value in props do
		(made :: any)[key] = value
	end
	made.Parent = parent
	return made
end

-- A ball of fire that boils up and goes dark, `size` 1 for the big one
local function fireball(parent: Instance, size: number): ParticleEmitter
	return puff(parent, "Fire", "fire_main.dds", {
		Lifetime = NumberRange.new(0.35, 0.85),
		Speed = NumberRange.new(12 * size, 42 * size),
		Drag = 5,
		Acceleration = Vector3.new(0, 18, 0),
		LightEmission = 0.9,
		LightInfluence = 0,
		RotSpeed = NumberRange.new(-120, 120),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 3 * size),
			NumberSequenceKeypoint.new(0.2, 9 * size),
			NumberSequenceKeypoint.new(1, 4 * size),
		}),
		Color = FIRE,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.6, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		}),
		ZOffset = 1,
	})
end

-- Long bright lines that fly out and fall, rather than dots
local function sparks(parent: Instance, speed: number): ParticleEmitter
	return puff(parent, "Sparks", "sparkles_main.dds", {
		Lifetime = NumberRange.new(0.45, 1.15),
		Speed = NumberRange.new(speed * 0.4, speed),
		Drag = 1.6,
		Acceleration = Vector3.new(0, -85, 0),
		LightEmission = 1,
		LightInfluence = 0,
		Rotation = NumberRange.new(0),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(2.4),
		Size = NumberSequence.new(1.5, 0.2),
		Color = HOT,
	})
end

local function smoke(parent: Instance, size: number): ParticleEmitter
	return puff(parent, "Cloud", "smoke_main.dds", {
		Lifetime = NumberRange.new(LIFE * 0.4, LIFE * 0.75),
		Speed = NumberRange.new(5, 17),
		Drag = 2.4,
		Acceleration = Vector3.new(0, 9, 0),
		RotSpeed = NumberRange.new(-35, 35),
		Size = NumberSequence.new(5 * size, 16 * size),
		Color = ColorSequence.new(Color3.fromRGB(38, 34, 34), Color3.fromRGB(104, 100, 100)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.12, 0.28),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
end

-- The shockwave: four arcs that make a circle lying on the road, and grow
local function ring(show: Show, holder: Part)
	for i = 0, 3 do
		local corner = Instance.new("Attachment")
		corner.Name = "Ring"
		corner.Parent = holder
		show.corners[i + 1] = corner
	end
	for i = 1, 4 do
		local arc = Instance.new("Beam")
		arc.Name = "Ring"
		arc.Attachment0, arc.Attachment1 = show.corners[i], show.corners[i % 4 + 1]
		arc.FaceCamera, arc.Segments = true, 12
		arc.LightEmission, arc.LightInfluence, arc.Brightness = 1, 0, 3
		arc.Color = ColorSequence.new(NITRO[1], NITRO[2])
		arc.Transparency = NumberSequence.new(0.1)
		arc.Parent = holder
		show.arcs[i] = arc
	end
end

local function widen(show: Show)
	local share = math.clamp(show.t / RING_FOR, 0, 1)
	local radius = 2 + RING * (1 - (1 - share) ^ 3)
	for i, corner in show.corners do
		-- each corner looks along the circle, so that the arcs bend round it
		local angle = (i - 1) * math.pi / 2
		corner.CFrame = CFrame.Angles(0, -angle, 0) * CFrame.new(radius, -1.4, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	end
	for _, arc in show.arcs do
		arc.CurveSize0, arc.CurveSize1 = radius * 0.5523, radius * 0.5523
		arc.Width0, arc.Width1 = 2.6 * (1 - share) + 0.1, 2.6 * (1 - share) + 0.1
		arc.Transparency = NumberSequence.new(0.1 + 0.9 * share * share)
		arc.Enabled = share < 1
	end
end

-- What comes off the car: two wheels, and bodywork in its colour. Some of it burns
local function shed(show: Show, paint: Color3, velocity: Vector3)
	for i = 1, if Quality.level > 1 then 0 elseif Quality.level == 1 then 5 else 9 do
		local wheel = i <= 2
		local part = spot("Bit", show.at, if wheel then Vector3.new(1, 2.3, 2.3) else Vector3.new(1.2 + math.random() * 2.2, 0.25, 1 + math.random() * 1.6))
		part.Transparency = 0
		part.Shape = if wheel then Enum.PartType.Cylinder else Enum.PartType.Block
		part.Material = if wheel then Enum.Material.SmoothPlastic else Enum.Material.Metal
		part.Color = if wheel or i % 4 == 0 then Color3.fromRGB(26, 26, 30) else paint
		if i % 2 == 1 then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Position, b.Position = Vector3.new(0, 0.5, 0), Vector3.new(0, -0.5, 0)
			a.Parent, b.Parent = part, part
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1, trail.Lifetime = a, b, 0.28
			trail.Color, trail.Transparency = HOT, NumberSequence.new(0.15, 1)
			trail.LightEmission, trail.LightInfluence, trail.FaceCamera = 1, 0, true
			trail.Parent = part
		end
		part.Parent = Workspace
		table.insert(show.parts, part)
		local angle = math.random() * math.pi * 2
		table.insert(show.pieces, {
			part = part,
			cf = part.CFrame,
			velocity = velocity * (0.5 + math.random() * 0.6)
				+ Vector3.new(math.cos(angle) * (12 + math.random() * 26), 26 + math.random() * 34, math.sin(angle) * (12 + math.random() * 26)),
			spin = Vector3.new(math.random() * 30 - 15, math.random() * 20 - 10, math.random() * 30 - 15),
		})
	end
end

export type Look = {
	slow: boolean?, -- starts in slow motion: for whoever did it, and whoever it is done to
	paint: Color3?, -- of the car, for the pieces
	velocity: Vector3?, -- the way they fly
	small: boolean?, -- the one at the end, when the wreck has come down
}

function Blast.at(at: Vector3, look: Look?)
	local o: Look = look or {}
	local size = if o.small then 0.62 else 1
	local holder = spot("Blast", at, Vector3.new(4, 2, 4))
	holder.Parent = Workspace
	Audio.playAt("Explosion", holder, if o.small then 0.55 else 1, if o.small then 1.25 else 1)
	if not o.small then
		Audio.playAt("Crash", holder, 0.8)
	end
	if far(at) then
		task.delay(LIFE, holder.Destroy, holder)
		return
	end
	local show: Show = {
		at = at,
		age = 0,
		t = 0,
		slow = o.slow == true,
		parts = { holder },
		emitters = {},
		flash = nil,
		light = nil,
		corners = {},
		arcs = {},
		pieces = {},
		second = nil,
	}
	local function burst(emitter: ParticleEmitter, count: number)
		emitter.TimeScale = tempo(0, show.slow)
		table.insert(show.emitters, emitter)
		emitter:Emit(many(count))
	end
	burst(fireball(holder, size), 30)
	burst(sparks(holder, 120 * size), 60 * size)
	burst(smoke(holder, size), 14)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Shadows = Color3.fromRGB(255, 168, 80), 52 * size, false
	light.Parent = holder
	show.light = light
	if not o.small then
		local flash = spot("Flash", at, Vector3.one * 6)
		flash.Shape, flash.Material, flash.Color = Enum.PartType.Ball, Enum.Material.Neon, Color3.fromRGB(255, 250, 232)
		flash.Parent = Workspace
		show.flash = flash
		table.insert(show.parts, flash)
		ring(show, holder)
		shed(show, o.paint or Color3.fromRGB(70, 72, 80), o.velocity or Vector3.zero)
		show.second = function() -- the tank goes up
			local higher = spot("Blast", at + Vector3.new(math.random() * 5 - 2.5, 4, math.random() * 5 - 2.5), Vector3.one * 3)
			higher.Parent = Workspace
			table.insert(show.parts, higher)
			burst(fireball(higher, 0.85), 22)
			burst(sparks(higher, 90), 24)
			show.t = math.max(show.t, SECOND)
			light.Brightness = 10
		end
		widen(show)
	end
	table.insert(shows, show)
end

-- Flames and black smoke that a car trails behind it
local function trail(part: BasePart): { ParticleEmitter }
	if Quality.level > 1 then
		return {}
	end
	local fire, black = fireball(part, 0.42), smoke(part, 0.4)
	fire.Rate, fire.Speed, fire.Enabled = 46, NumberRange.new(1, 6), true
	black.Rate, black.Speed, black.Lifetime, black.Enabled = 26, NumberRange.new(1, 5), NumberRange.new(0.7, 1.3), true
	return { fire, black }
end

local function douse(fire: { ParticleEmitter })
	for _, emitter in fire do
		emitter.Enabled = false
		task.delay(1.4, emitter.Destroy, emitter)
	end
end

-- A car that drives on afterwards burns for a while
function Blast.burn(part: BasePart, seconds: number)
	task.delay(seconds, douse, trail(part))
end

-- The colour a car is painted
function Blast.paintOf(model: Model?): Color3?
	for _, item in if model then model:GetDescendants() else {} do
		if item:IsA("BasePart") and item:GetAttribute("Paint") then
			return item.Color
		end
	end
	return nil
end

--[[
	Sends a car flying from where it stands. `velocity` is along the ground; up it goes by itself. `move` puts the drawn car
	somewhere, `done` is called when it has come down for the second time and there is nothing left of it.
]]
function Blast.fly(from: CFrame, velocity: Vector3, slow: boolean, body: BasePart?, move: (CFrame) -> (), done: () -> ())
	-- over the side it was pushed to, once or twice before it lands
	local across = from.RightVector:Dot(velocity)
	local roll = (if across > 0 then -1 else 1) * (7.5 + math.random() * 3)
	table.insert(flights, {
		mid = from * CFrame.new(0, MIDDLE, 0),
		velocity = velocity + Vector3.new(0, UP, 0),
		spin = Vector3.new(math.random() * 3 - 1.5, math.random() * 3 - 1.5, roll),
		floor = from.Y,
		age = 0,
		slow = slow,
		hits = 0,
		fire = if body then trail(body) else {},
		move = move,
		done = done,
	})
end

-- The picture itself takes the hit: a flash of light and hard contrast that is gone in a blink
local punch: ColorCorrectionEffect? = nil
local punched = 0
function Blast.punch()
	if calm or not Settings.get("shake") then
		return
	end
	local made = punch
	if not made then
		local new = Instance.new("ColorCorrectionEffect")
		new.Name = "TakedownPunch"
		new.Parent = Lighting
		punch, made = new, new
	end
	punched = 1
	made.Enabled = true
end

local walls: RaycastParams? = nil
local function wall(from: Vector3, way: Vector3): RaycastResult?
	local city = Workspace:FindFirstChild("City")
	if not walls and city then
		local new = RaycastParams.new()
		new.FilterType = Enum.RaycastFilterType.Include
		new.FilterDescendantsInstances = { city, Workspace.Terrain }
		new.IgnoreWater, new.RespectCanCollide = true, true
		walls = new
	end
	return if walls then Workspace:Raycast(from, way, walls) else nil
end

local function play(show: Show, dt: number): boolean
	show.age += dt
	local pace = tempo(show.age, show.slow)
	local step = dt * pace
	show.t += step
	local t = show.t
	for _, emitter in show.emitters do
		emitter.TimeScale = pace
	end
	local second = show.second
	if second and t > SECOND then
		show.second = nil
		second()
	end
	local flash = show.flash
	if flash then
		local share = t / FLASH
		if share >= 1 then
			flash:Destroy()
			show.flash = nil
		else
			flash.Size = Vector3.one * (6 + (WIDE - 6) * (1 - (1 - share) ^ 2))
			flash.Transparency = share * share
		end
	end
	if show.light then
		show.light.Brightness = math.max(0, 11 * math.exp(-4.5 * t))
	end
	if #show.arcs > 0 then
		widen(show)
	end
	for _, piece in show.pieces do
		piece.velocity -= Vector3.new(0, FALL * step, 0)
		local at = piece.cf.Position + piece.velocity * step
		if at.Y < show.at.Y - 1.6 and piece.velocity.Y < 0 then -- off the road, lower every time
			at = Vector3.new(at.X, show.at.Y - 1.6, at.Z)
			piece.velocity = Vector3.new(piece.velocity.X * 0.6, -piece.velocity.Y * 0.4, piece.velocity.Z * 0.6)
			piece.spin *= 0.55
		end
		local s = piece.spin * step
		piece.cf = CFrame.new(at) * piece.cf.Rotation * CFrame.Angles(s.X, s.Y, s.Z)
		piece.part.CFrame = piece.cf
		piece.part.Transparency = math.clamp((t - LIFE * 0.6) / 0.5, 0, 1)
	end
	if t < LIFE then
		return true
	end
	for _, part in show.parts do
		part:Destroy()
	end
	return false
end

local function soar(flight: Flight, dt: number): boolean
	flight.age += dt
	local pace = tempo(flight.age, flight.slow)
	local step = dt * pace
	for _, emitter in flight.fire do
		emitter.TimeScale = pace
	end
	flight.velocity -= Vector3.new(0, FALL * step, 0)
	local v = flight.velocity
	local from = flight.mid.Position
	local along = Vector3.new(v.X, 0, v.Z)
	local hit = if along.Magnitude > 4 then wall(from, along * step + along.Unit * 4) else nil
	if hit and math.abs(hit.Normal.Y) < 0.5 then -- off the front of a house
		v = (v - hit.Normal * v:Dot(hit.Normal) * 1.5) * 0.7
		flight.velocity = v
	end
	local at = from + v * step
	local s = flight.spin * step
	flight.mid = CFrame.new(at) * flight.mid.Rotation * CFrame.Angles(s.X, s.Y, s.Z)
	if at.Y <= flight.floor + MIDDLE * 0.6 and v.Y < 0 then
		flight.hits += 1
		local road = Vector3.new(at.X, flight.floor + 0.6, at.Z)
		if flight.hits >= 2 then
			Blast.at(road + Vector3.new(0, 1, 0), { small = true })
			douse(flight.fire)
			flight.done()
			return false
		end
		-- the first time it only scrapes along in a shower of sparks
		flight.velocity = Vector3.new(v.X * SCRAPE, -v.Y * BOUNCE, v.Z * SCRAPE)
		flight.spin *= 0.8
		flight.mid = CFrame.new(at.X, flight.floor + MIDDLE * 0.6, at.Z) * flight.mid.Rotation
		local scrape = spot("Scrape", road, Vector3.new(4, 0.4, 4))
		scrape.Parent = Workspace
		sparks(scrape, 70):Emit(many(34))
		Audio.playAt("Crash", scrape, 0.6, 1.2)
		task.delay(1.6, scrape.Destroy, scrape)
	end
	flight.move(flight.mid * CFrame.new(0, -MIDDLE, 0))
	return true
end

function Blast.start()
	RunService.PreRender:Connect(function(dt)
		dt = math.min(dt, 0.1)
		for i = #flights, 1, -1 do
			if not soar(flights[i], dt) then
				table.remove(flights, i)
			end
		end
		for i = #shows, 1, -1 do
			if not play(shows[i], dt) then
				table.remove(shows, i)
			end
		end
		local effect = punch
		if effect and effect.Enabled then
			punched = math.max(0, punched - dt / 0.4)
			local left = punched * punched
			effect.Brightness, effect.Contrast, effect.Saturation = 0.22 * left, 0.35 * left, -0.45 * left
			effect.Enabled = punched > 0
		end
	end)
end

return Blast
