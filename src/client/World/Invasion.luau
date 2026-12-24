--!strict
--[[
	Draws a UFO invasion: a few saucers circling high over the town, and one low over every player being hunted. The
	server says where each beam comes down (UfoService); a ring fills up on the road until it does. A car caught in it
	is lifted by Drive/DriveController if it is our own.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EventConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").EventConfig)
local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)
local Saucer = require(script.Parent.Saucer)
local Config = EventConfig.Town.Invasion

local Invasion = {}

local CRUISE, SKY = 32, 420 -- studs up: hunting, and where they come from and go to
local LEAD = 58 -- studs in front of the car it is watching, where the driver can see it
local ESCORTS = 4
local DASHES = 14
local WHITE = Color3.fromRGB(220, 246, 255)

type Shot = { at: Vector3, from: number, fires: number }
type Hunter = {
	model: Model?,
	position: Vector3,
	velocity: Vector3,
	leaving: boolean,
	shot: Shot?,
	holding: number, -- until when the beam is on
	dark: number, -- until when a missed beam still shows
	missed: Vector3, -- where the last one came down
	ring: { BasePart },
	disc: BasePart,
	beam: BasePart,
	core: BasePart,
	motes: ParticleEmitter,
}
local hunters: { [number]: Hunter } = {}
local escorts: { { model: Model, angle: number, out: number, high: number } } = {}
local folder: Folder
local active = false
local began = 0

local function glow(shape: Enum.PartType, color: Color3): Part
	local p = Instance.new("Part")
	p.Shape, p.Material, p.Color, p.Transparency = shape, Enum.Material.Neon, color, 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size = Vector3.one
	p.Parent = folder
	return p
end

local function newHunter(userId: number, over: Vector3): Hunter
	local ring = {}
	for i = 1, DASHES do
		ring[i] = glow(Enum.PartType.Block, Saucer.Glow) -- never white: that is for road markings
		ring[i].Size = Vector3.new(0.9, 0.25, Config.radius * 2 * math.pi / DASHES * 0.62)
	end
	local disc = glow(Enum.PartType.Cylinder, Saucer.Glow)
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Color = ColorSequence.new(Saucer.Glow)
	motes.LightEmission, motes.Rate = 1, 60
	motes.Size = NumberSequence.new(1.1, 0.2)
	motes.Lifetime, motes.Speed = NumberRange.new(1.2, 2), NumberRange.new(14, 24)
	motes.EmissionDirection = Enum.NormalId.Right -- along the axis of the disc: up
	motes.Enabled = false
	motes.Parent = disc
	local hunter: Hunter = {
		model = nil,
		position = over + Vector3.new(60, SKY, -90),
		velocity = Vector3.zero,
		leaving = false,
		shot = nil,
		holding = 0,
		dark = 0,
		missed = over,
		ring = ring,
		disc = disc,
		beam = glow(Enum.PartType.Cylinder, Saucer.Glow),
		core = glow(Enum.PartType.Cylinder, WHITE),
		motes = motes,
	}
	hunters[userId] = hunter
	task.spawn(function()
		local model = Saucer.new()
		if hunters[userId] == hunter then
			model.Parent = folder
			hunter.model = model
		end
	end)
	return hunter
end

local function removeHunter(userId: number)
	local h = hunters[userId]
	if h then
		hunters[userId] = nil
		if h.model then
			h.model:Destroy()
		end
		for _, p in h.ring do
			p:Destroy()
		end
		h.disc:Destroy()
		h.beam:Destroy()
		h.core:Destroy()
	end
end

local function carOf(userId: number): BasePart?
	local vehicles = Workspace:FindFirstChild("Vehicles")
	local model = vehicles and vehicles:FindFirstChild(tostring(userId))
	local chassis = model and model:FindFirstChild("Chassis")
	return if chassis and chassis:IsA("BasePart") then chassis else nil
end

local function column(part: BasePart, foot: Vector3, top: Vector3, wide: number, clear: number)
	local length = (top - foot).Magnitude
	part.Size = Vector3.new(length, wide, wide)
	part.CFrame = CFrame.lookAt((foot + top) / 2, top) * CFrame.Angles(0, math.pi / 2, 0)
	part.Transparency = clear
end

local function draw(userId: number, h: Hunter, dt: number)
	local now, clock = Workspace:GetServerTimeNow(), os.clock()
	local car = carOf(userId)
	local over = if car then car.Position else Vector3.new(h.position.X, 0, h.position.Z)
	local ground = if h.holding > clock then h.missed.Y else over.Y - 1.5

	-- where it wants to hang: over the ring while it takes aim, over the car it holds, otherwise just ahead of the player
	local goal
	if h.leaving then
		goal = h.position + Vector3.new(40, 160, -30)
	elseif h.shot then
		goal = Vector3.new(h.shot.at.X, ground + CRUISE, h.shot.at.Z)
	elseif h.holding > clock then
		goal = Vector3.new(over.X, ground + CRUISE, over.Z)
	else
		local v = if car then car.AssemblyLinearVelocity else Vector3.zero
		local look = if car then car.CFrame.LookVector * LEAD else Vector3.zero
		goal = Vector3.new(over.X + v.X * 0.4 + look.X, ground + CRUISE + math.sin(clock * 1.3) * 3, over.Z + v.Z * 0.4 + look.Z)
	end
	local before = h.position
	h.position = h.position:Lerp(goal, 1 - math.exp(-(if h.leaving then 1.6 elseif h.shot then 6 else 2.4) * dt))
	h.velocity = h.velocity:Lerp((h.position - before) / math.max(dt, 1 / 240), 1 - math.exp(-5 * dt))
	if h.model then
		local tilt = Vector3.new(h.velocity.X, 0, h.velocity.Z) / 260
		local lean = math.min(tilt.Magnitude, 0.35)
		local cf = CFrame.new(h.position)
		if lean > 0.01 then
			cf *= CFrame.fromAxisAngle(Vector3.yAxis:Cross(tilt.Unit), lean)
		end
		h.model:PivotTo(cf * CFrame.Angles(0, clock * 0.9, 0))
	end

	-- the ring fills up until the beam comes down
	local shot = h.shot
	local seen = shot ~= nil
	local foot = if shot then shot.at else h.missed
	if shot then
		local share = math.clamp((now - shot.from) / (shot.fires - shot.from), 0, 1)
		h.disc.Size = Vector3.new(0.2, Config.radius * 2 * share, Config.radius * 2 * share)
		h.disc.CFrame = CFrame.new(foot + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		h.disc.Transparency = 0.62
		if now > shot.fires + 1 then
			h.shot = nil -- the answer was lost on the way
		end
	end
	for i, dash in h.ring do
		local a = i / DASHES * math.pi * 2 + clock * 1.2
		dash.Transparency = if seen then 0.1 else 1
		if seen then
			dash.CFrame = CFrame.new(foot + Vector3.new(math.cos(a) * Config.radius, 0.4, math.sin(a) * Config.radius)) * CFrame.Angles(0, -a, 0)
		end
	end
	local held = h.holding > clock
	h.motes.Enabled = held
	if held or h.dark > clock then
		local at = if held then Vector3.new(over.X, ground, over.Z) else h.missed
		local fade = if held then 0 else 1 - (h.dark - clock) / 0.55
		local under = h.position - Vector3.new(0, Saucer.Radius * 0.2, 0)
		column(h.beam, at, under, Config.radius * 1.5 * (1 + 0.04 * math.sin(clock * 22)), 0.84 + 0.16 * fade)
		column(h.core, at, under, Config.radius * 0.55, 0.88 + 0.12 * fade)
		h.disc.Size = Vector3.new(0.2, Config.radius * 2, Config.radius * 2)
		h.disc.CFrame = CFrame.new(at + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		h.disc.Transparency = 0.45 + 0.55 * fade
	else
		h.beam.Transparency, h.core.Transparency = 1, 1
		if not seen then
			h.disc.Transparency = 1
		end
	end
	if h.leaving and h.position.Y > SKY then
		removeHunter(userId)
	end
end

local function onBeam(message: any)
	local mine = message.userId == Players.LocalPlayer.UserId
	local h = hunters[message.userId]
	if not h then
		return
	end
	if message.over then
		h.shot = nil
	elseif message.at then
		local car = carOf(message.userId)
		local y = if car then car.Position.Y - 1.6 else 0
		h.shot = { at = Vector3.new(message.x, math.max(y, 0), message.z), from = Workspace:GetServerTimeNow(), fires = message.at }
		if mine then
			Audio.play("Alarm", 0.8, 1.5)
		end
	else
		h.shot = nil
		local car = carOf(message.userId)
		h.missed = Vector3.new(message.x, if car then math.max(car.Position.Y - 1.6, 0) else 0, message.z) -- still on the road
		if message.caught then
			h.holding = os.clock() + Config.lift
			if mine then
				DriveController.lift(Config.height, Config.lift)
				Audio.play("Whoosh")
				Store.set("Callout", { text = "CAUGHT!", color = Saucer.Glow })
			end
		else
			h.dark = os.clock() + 0.55
			if mine then
				Audio.play("Pickup", 0.8, 1.2)
				Store.set("Callout", { text = if message.dodged > 1 then `DODGED x{message.dodged}!` else "DODGED!", color = Saucer.Glow })
			end
		end
	end
	if mine then
		Store.set("BeamAt", if h.shot then h.shot.fires else 0)
	end
end

function Invasion.start()
	folder = Instance.new("Folder")
	folder.Name = "Invasion"
	folder.Parent = Workspace
	Store.on("TownEvent", function(event)
		local now = event ~= false and event ~= nil and event.kind == "Invasion"
		if now == active then
			return
		end
		active = now
		if not active then
			Store.set("BeamAt", 0)
			for _, h in hunters do
				h.leaving, h.shot, h.holding = true, nil, 0
			end
			for _, escort in escorts do
				escort.model:Destroy()
			end
			table.clear(escorts)
			return
		end
		began = os.clock()
		for i = 1, ESCORTS do
			local model = Saucer.new()
			if not active then
				model:Destroy()
				return
			end
			model.Parent = folder
			table.insert(escorts, { model = model, angle = i / ESCORTS * math.pi * 2, out = 230 + 60 * (i % 3), high = 150 + 28 * (i % 3) })
		end
	end)
	Store.on("Beam", onBeam)
	local looked = 0
	RunService.PreRender:Connect(function(dt)
		if active then
			looked += dt
			if looked > 0.5 then
				looked = 0
				for _, player in Players:GetPlayers() do
					local car = carOf(player.UserId)
					if car and not hunters[player.UserId] then
						newHunter(player.UserId, car.Position)
					end
				end
			end
			local camera = Workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else Vector3.zero
			local arrive = math.clamp((os.clock() - began) / 4, 0, 1)
			arrive = arrive * arrive * (3 - 2 * arrive)
			for _, escort in escorts do
				local a = escort.angle + os.clock() * 0.12
				local at =
					Vector3.new(eye.X + math.cos(a) * escort.out, escort.high + (1 - arrive) * SKY + math.sin(a * 5) * 6, eye.Z + math.sin(a) * escort.out)
				escort.model:PivotTo(CFrame.new(at) * CFrame.Angles(0.12 * math.sin(a), os.clock() * 0.7, 0.12))
			end
		end
		for userId, h in hunters do
			draw(userId, h, math.min(dt, 0.1))
			if hunters[userId] and not Players:GetPlayerByUserId(userId) then
				removeHunter(userId)
			end
		end
	end)
end

return Invasion
