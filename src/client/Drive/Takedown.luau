--!strict
--[[
	Nitro takedowns, on the player's own computer (rules: TakedownConfig, consequences: TakedownService). Holding the nitro
	charges it; a charged car that gets to within a hand's breadth of another blows that one up. Cars never have to bump:
	what is looked at is how far apart they are and where they will be in a moment, because in a race they go through
	each other.

	Every kind of car is a Blast.Target here: raiders whoever they are after, the others in a race, and outside a race
	traffic and parked cars. The bang is shown at once. Everybody else sees it when the server passes it on.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.TakedownConfig)
local RaceTrack = require(Shared.RaceTrack)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.DriveController)
local FollowCamera = require(script.Parent.FollowCamera)
local Net = require(script.Parent.Parent.Net)
local RaceRun = require(script.Parent.RaceRun)
local Store = require(script.Parent.Parent.Store)
local World = script.Parent.Parent.World
local Blast = require(World.Blast)
local Bodies = require(World.Bodies)
local ParkedBodies = require(World.ParkedBodies)
local Racers = require(World.Racers)
local Raiders = require(World.Raiders)
local Traffic = require(World.Traffic)

local Takedown = {}
Takedown.charge = 0 -- 0 to 1
Takedown.ready = false
Takedown.count = 0 -- landed since joining

local player = Players.LocalPlayer
local SOON = 0.06 -- seconds ahead that is looked as well, so that nobody slips through between two frames
local SEE = 170 -- studs ahead in which the next car is marked while charged
local AMBER, RED = Color3.fromRGB(255, 200, 58), Color3.fromRGB(255, 92, 60)

local CHAIN = 12 -- seconds in which the next takedown counts as one more in a row
local KICK = 13 -- degrees that the view jumps wider

local held, readyTil = 0, 0
local chain, landedAt = 0, -math.huge
local safe: { [number]: number } = {} -- cars in this race that were just blown up, and until when
local marker: Highlight? = nil
local glow: { light: PointLight, fire: ParticleEmitter }? = nil

-- Nobody charges on the grid, in a cutscene or in the garage
local function allowed(): boolean
	local ride, me = DriveController.ride, Store.get("Race")
	if not ride or ride.chassis.Anchored or DriveController.floating or DriveController.pilot then
		return false
	elseif me and me.stage ~= "Race" then
		return false
	end
	return not (Store.get("GarageOpen") or Store.get("Repairing") or Store.get("Cutscene") or Store.get("Filming"))
end

-- The other players in our race
local function rivals(out: { Blast.Target })
	local field, me = Store.get("RaceField"), Store.get("Race")
	local vehicles = Workspace:FindFirstChild("Vehicles")
	for _, car in if field and me then field.cars else {} do
		local model = if car.userId and car.id ~= me.me and vehicles then vehicles:FindFirstChild(tostring(car.userId)) else nil
		local chassis = model and model:FindFirstChild("Chassis")
		if chassis and chassis:IsA("BasePart") and not chassis.Anchored then
			table.insert(out, {
				kind = "Racer",
				id = car.id,
				name = car.name,
				cf = chassis.CFrame,
				size = chassis.Size,
				velocity = chassis.AssemblyLinearVelocity,
				model = model :: Model,
				blow = function() end, -- their own computer throws them over, and we see that
			})
		end
	end
end

local function around(at: Vector3): { Blast.Target }
	local out: { Blast.Target } = {}
	Raiders.targets(out, at, SEE)
	if Store.get("Race") then
		Racers.targets(out, at, SEE)
		rivals(out)
	else
		Traffic.targets(out, at, SEE)
		ParkedBodies.targets(out, at, SEE)
	end
	return out
end

local function touching(ride: DriveController.Ride, target: Blast.Target): boolean
	local chassis = ride.chassis
	local cf, size = chassis.CFrame, chassis.Size
	if math.abs(target.cf.Y - cf.Y) > 8 then
		return false -- on a bridge above us
	end
	local closing = (chassis.AssemblyLinearVelocity - target.velocity) * SOON
	return chassis.AssemblyLinearVelocity.Magnitude > Config.MinSpeed
		and (Bodies.gap(cf, size, target.cf, target.size) < Config.Reach or Bodies.gap(cf + closing, size, target.cf, target.size) < Config.Reach)
end

local function mark(target: Blast.Target?)
	local model = if target then target.model else nil
	if model and not marker then
		local new = Instance.new("Highlight")
		new.Name = "TakedownMark"
		new.FillColor, new.OutlineColor = RED, AMBER
		new.FillTransparency, new.OutlineTransparency = 0.72, 0
		new.Parent = Workspace
		marker = new
	end
	if marker then
		marker.Adornee, marker.Enabled = model, model ~= nil
	end
end

-- The car itself shows that it is charged: it glows, and embers fly off it
local function shine(ride: DriveController.Ride?, share: number)
	local made = glow
	if made and (not ride or made.light.Parent ~= ride.chassis) then
		made.light:Destroy()
		made.fire:Destroy()
		glow, made = nil, nil
	end
	if not ride or (share == 0 and not made) then
		return
	end
	if not made then
		local light, fire = Instance.new("PointLight"), Instance.new("ParticleEmitter")
		light.Name, light.Color, light.Range, light.Shadows = "Charge", AMBER, 18, false
		fire.Name, fire.Texture = "Charge", "rbxasset://textures/particles/sparkles_main.dds"
		fire.Lifetime, fire.Speed, fire.SpreadAngle = NumberRange.new(0.3, 0.7), NumberRange.new(4, 12), Vector2.new(180, 180)
		fire.LightEmission, fire.LightInfluence, fire.Drag = 1, 0, 2
		fire.Size = NumberSequence.new(0.7, 0.1)
		light.Parent, fire.Parent = ride.chassis, ride.chassis
		made = { light = light, fire = fire }
		glow = made
	end
	local parts = made :: { light: PointLight, fire: ParticleEmitter }
	local ready = Takedown.ready
	parts.light.Enabled, parts.fire.Enabled = share > 0.1, share > 0.1
	parts.light.Brightness = if ready then 3.4 + math.sin(os.clock() * 22) else share * 1.6
	parts.light.Color = if ready then RED else AMBER
	parts.fire.Rate = if ready then 70 else 22 * share
	parts.fire.Color = ColorSequence.new(if ready then RED else AMBER, AMBER)
end

local function spend()
	held, Takedown.charge, Takedown.ready = 0, 0, false
	mark(nil)
end

local function land(ride: DriveController.Ride, target: Blast.Target)
	spend()
	local ours = ride.chassis.AssemblyLinearVelocity
	local away = target.cf.Position - ride.chassis.Position
	away = Vector3.new(away.X, 0, away.Z)
	local way = ours * 0.55 + (if away.Magnitude > 0.1 then away.Unit * 18 else Vector3.zero)
	way = Vector3.new(way.X, 0, way.Z)
	Blast.at(target.cf.Position, { slow = true, paint = Blast.paintOf(target.model), velocity = way })
	target.blow(way)
	Blast.punch()
	Takedown.count += 1
	chain = if os.clock() - landedAt < CHAIN then chain + 1 else 1
	landedAt = os.clock()
	DriveController.addNitro(Config.Refund)
	DriveController.impact = math.max(DriveController.impact, 0.5)
	FollowCamera.punch(KICK)
	FollowCamera.glance(target.cf.Position + way * 0.6, 0.9)
	Audio.play("Perfect")
	Audio.play("Whoosh", 1, 0.6)
	Store.set("TakedownLanded", { count = Takedown.count, chain = chain, name = target.name })
	if target.kind == "Racer" then
		safe[target.id] = os.clock() + Config.Racer.Down + Config.Racer.Shield
	end
	task.spawn(Net.call, "Takedown", target.kind, target.id, target.owner)
end

local function step(dt: number)
	local ride = DriveController.ride
	if not ride or not allowed() then
		if held > 0 or Takedown.ready then
			spend()
		end
		shine(ride, 0)
		return
	end
	local now = os.clock()
	if DriveController.nitroActive then
		held = math.min(Config.Hold, held + dt)
		if held >= Config.Hold then
			if not Takedown.ready then
				Takedown.ready = true
				Audio.play("Streak", 1.2, 0.8)
				Audio.play("NitroStart", 0.8, 1.3)
				Store.set("Callout", { text = "CHARGED! HIT A CAR!", color = AMBER })
			end
			readyTil = now + Config.Armed
		end
	elseif not Takedown.ready then
		held = math.max(0, held - dt * Config.Hold / Config.Drop)
	end
	if Takedown.ready and now > readyTil then
		spend()
	end
	Takedown.charge = held / Config.Hold
	shine(ride, Takedown.charge)
	if not Takedown.ready then
		return
	end

	local chassis = ride.chassis
	local hit: Blast.Target?, next: Blast.Target? = nil, nil
	local least = SEE
	for _, target in around(chassis.Position) do
		if target.kind == "Racer" and now < (safe[target.id] or 0) then
			continue
		elseif touching(ride, target) then
			hit = target
			break
		end
		local at = chassis.CFrame:PointToObjectSpace(target.cf.Position)
		local far = -at.Z + math.abs(at.X) * 2 -- the one we are pointed at rather than the nearest
		if at.Z < 0 and far < least then
			next, least = target, far
		end
	end
	if hit then
		land(ride, hit)
	else
		mark(next)
	end
end

-- Somebody blew us up: over we go, along the track, and on
local function thrown(name: string)
	local s, side = RaceRun.s, math.clamp(RaceRun.side, -16, 16)
	local ride = DriveController.ride
	local speed = if ride then ride.chassis.AssemblyLinearVelocity.Magnitude else 0
	local from, rules = os.clock(), Config.Racer
	DriveController.toss(rules.Height, rules.Toss, function()
		local t = math.min(os.clock() - from, rules.Toss)
		-- slowing down evenly to what is left of the speed when it lands, and a little ahead because it is pulled there
		local on = speed * (t - (1 - rules.Keep) * t * t / (2 * rules.Toss))
		local x, z = RaceTrack.at(s + on + speed * 0.3, side)
		return x, z
	end, {
		keep = rules.Keep,
		speed = math.max(speed, 20),
		heading = function()
			local _, _, heading = RaceTrack.at(RaceRun.s, side)
			return heading
		end,
	})
	Store.set("Callout", { text = `WRECKED BY {name:upper()}!`, color = RED })
end

function Takedown.start()
	-- after the cars have been moved for this step
	RunService.PreSimulation:Connect(step)
	Store.on("RaceField", function()
		table.clear(safe)
	end)
	Store.on("Takedown", function(told)
		local mine = told.by == player.UserId
		if told.kind == "Racer" then
			safe[told.id] = os.clock() + Config.Racer.Down + Config.Racer.Shield
		end
		if told.kind == "Traffic" or (mine and told.victim ~= player.UserId) then
			return -- seen already
		end
		local ride = DriveController.ride
		local at = Vector3.new(told.x, if ride then ride.chassis.Position.Y else 3, told.z)
		if told.kind == "Raider" then
			local was = Raiders.blast(told.owner, told.id, Vector3.new(math.random() * 30 - 15, 0, math.random() * 30 - 15), false)
			Blast.at(if was then was + Vector3.new(0, 2, 0) else at)
			if told.victim == player.UserId then
				Store.set("Callout", { text = `{told.name:upper()} BLEW UP A RAIDER FOR YOU!`, color = AMBER })
			end
		elseif told.victim == player.UserId then
			Blast.at(if ride then ride.chassis.Position else at, { paint = Blast.paintOf(if ride then ride.model else nil) })
			Blast.punch()
			thrown(told.name)
		else
			Blast.at(Racers.toss(told.id) or at)
		end
	end)
end

return Takedown
