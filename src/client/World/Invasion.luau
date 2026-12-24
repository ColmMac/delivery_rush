--!strict
--[[
	Draws a UFO invasion: saucers patrolling the roads (SaucerPath), each with a beam standing on the road under it. A car
	that drives into one is lifted by Drive/DriveController if it is our own; the server says who was caught (UfoService).
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local SaucerPath = require(Shared.SaucerPath)
local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)
local Saucer = require(script.Parent.Saucer)
local Config = EventConfig.Town.Invasion

local Invasion = {}

local CRUISE, SKY = 32, 420 -- studs over the road: at work, and where they come from and go to
local LEAVE = 3 -- seconds to be gone
local DASHES = 14
local WHITE = Color3.fromRGB(220, 246, 255)

type Craft = {
	path: SaucerPath.Saucer,
	model: Model?,
	holding: number, -- until when it has somebody in its beam
	ring: { BasePart },
	disc: BasePart,
	beam: BasePart,
	core: BasePart,
	motes: ParticleEmitter,
}
local crafts: { [number]: Craft } = {}
local folder: Folder
local beamsAt = 0
local leavingAt: number? = nil

local function glow(shape: Enum.PartType, color: Color3): Part
	local p = Instance.new("Part")
	p.Shape, p.Material, p.Color, p.Transparency = shape, Enum.Material.Neon, color, 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size = Vector3.one
	p.Parent = folder
	return p
end

local function newCraft(path: SaucerPath.Saucer)
	local ring = {}
	for i = 1, DASHES do
		ring[i] = glow(Enum.PartType.Block, Saucer.Glow) -- never white: that is for road markings
		ring[i].Size = Vector3.new(0.8, 0.25, Config.radius * 2 * math.pi / DASHES * 0.62)
	end
	local disc = glow(Enum.PartType.Cylinder, Saucer.Glow)
	disc.Size = Vector3.new(0.2, Config.radius * 2, Config.radius * 2)
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Color = ColorSequence.new(Saucer.Glow)
	motes.LightEmission, motes.Rate = 1, 14
	motes.Size = NumberSequence.new(1.1, 0.2)
	motes.Lifetime, motes.Speed = NumberRange.new(1.2, 2), NumberRange.new(12, 18)
	motes.EmissionDirection = Enum.NormalId.Right -- along the axis of the disc: up
	motes.Enabled = false
	motes.Parent = disc
	local craft: Craft = {
		path = path,
		model = nil,
		holding = 0,
		ring = ring,
		disc = disc,
		beam = glow(Enum.PartType.Cylinder, Saucer.Glow),
		core = glow(Enum.PartType.Cylinder, WHITE),
		motes = motes,
	}
	crafts[path.id] = craft
	task.spawn(function()
		local model = Saucer.new()
		if crafts[path.id] == craft then
			model.Parent = folder
			craft.model = model
		else
			model:Destroy()
		end
	end)
end

local function clear()
	for _, craft in crafts do
		if craft.model then
			craft.model:Destroy()
		end
		for _, p in craft.ring do
			p:Destroy()
		end
		craft.disc:Destroy()
		craft.beam:Destroy()
		craft.core:Destroy()
	end
	table.clear(crafts)
	leavingAt = nil
end

local function column(part: BasePart, foot: Vector3, tall: number, wide: number, see: number)
	part.Size = Vector3.new(tall, wide, wide)
	part.CFrame = CFrame.new(foot + Vector3.new(0, tall / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	part.Transparency = see
end

local function draw(craft: Craft, up: number, lit: boolean)
	local clock = os.clock()
	local x, z = SaucerPath.at(craft.path, Workspace:GetServerTimeNow())
	local road = Vector3.new(x, craft.path.y, z)
	local own = craft.path.phase
	if craft.model then
		local high = CRUISE + SKY * up + math.sin(clock * 1.3 + own) * 1.5
		craft.model:PivotTo(CFrame.new(road + Vector3.new(0, high, 0)) * CFrame.Angles(0.05 * math.sin(clock + own), clock * 0.9, 0))
	end
	craft.motes.Enabled = lit
	craft.disc.CFrame = CFrame.new(road + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	if lit then
		local held = craft.holding > clock
		local pulse = 1 + 0.03 * math.sin(clock * (if held then 22 else 4) + own)
		column(craft.beam, road, CRUISE - 3, Config.radius * 2 * pulse, if held then 0.74 else 0.8)
		column(craft.core, road, CRUISE - 3, Config.radius * 0.8, if held then 0.84 else 0.88)
		craft.disc.Transparency = if held then 0.4 else 0.6
	else
		craft.beam.Transparency, craft.core.Transparency, craft.disc.Transparency = 1, 1, 1
	end
	for i, dash in craft.ring do
		local a = i / DASHES * math.pi * 2 + clock * 0.8
		dash.Transparency = if lit then 0.1 else 1
		if lit then
			dash.CFrame = CFrame.new(road + Vector3.new(math.cos(a) * Config.radius, 0.4, math.sin(a) * Config.radius)) * CFrame.Angles(0, -a, 0)
		end
	end
end

local function onBeam(message: any)
	local craft = crafts[message.id]
	local mine = message.userId == Players.LocalPlayer.UserId
	if message.caught then
		if craft then
			craft.holding = os.clock() + Config.lift
		end
		if mine and craft then
			DriveController.lift(Config.height, Config.lift, function()
				return SaucerPath.at(craft.path, Workspace:GetServerTimeNow())
			end)
			Audio.play("Whoosh")
			Store.set("Callout", { text = "CAUGHT!", color = Saucer.Glow })
		end
	elseif mine then
		Audio.play("Pickup", 0.8, 1.2)
		Store.set("Callout", { text = if message.dodged > 1 then `DODGED x{message.dodged}!` else "DODGED!", color = Saucer.Glow })
	end
end

function Invasion.start()
	folder = Instance.new("Folder")
	folder.Name = "Invasion"
	folder.Parent = Workspace
	Store.on("TownEvent", function(event)
		local saucers = event and event.saucers
		if not saucers then
			if next(crafts) and not leavingAt then
				leavingAt = os.clock()
			end
			return
		end
		clear() -- a new invasion, or another map
		beamsAt = event.beamsAt
		for _, path in saucers do
			newCraft(path)
		end
	end)
	Store.on("Beam", onBeam)
	RunService.PreRender:Connect(function()
		if not next(crafts) then
			return
		end
		local left = math.clamp((beamsAt - Workspace:GetServerTimeNow()) / Config.settle, 0, 1)
		local up, lit = left * left, left == 0
		if leavingAt then
			local gone = (os.clock() - leavingAt) / LEAVE
			if gone >= 1 then
				clear()
				return
			end
			up, lit = gone * gone, false
		end
		for _, craft in crafts do
			draw(craft, up, lit)
		end
	end)
end

return Invasion
