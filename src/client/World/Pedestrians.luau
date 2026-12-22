--!strict
--[[
	Townsfolk strolling round each block. Like traffic they are drawn only by this client, from a pure
	function of server time, and only the ones near the camera exist. They hop clear of your car.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WalkPaths = require(Shared.WalkPaths)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)
local Quality = require(script.Parent.Quality)
local Kit = require(script.Parent.Parent.UI.Kit)

local Pedestrians = {}
local PER_BLOCK = if Kit.touch then 2 else 4
local DRAW = if Kit.touch then 130 else 190
local GROUND = 0.6
local SHIRTS = {
	Color3.fromRGB(226, 80, 74),
	Color3.fromRGB(63, 127, 209),
	Color3.fromRGB(247, 201, 72),
	Color3.fromRGB(143, 211, 182),
	Color3.fromRGB(125, 98, 196),
	Color3.fromRGB(244, 241, 234),
	Color3.fromRGB(243, 156, 61),
}
local LEGS = { Color3.fromRGB(44, 68, 112), Color3.fromRGB(43, 47, 54), Color3.fromRGB(122, 82, 51), Color3.fromRGB(126, 134, 142) }
local SKIN = { Color3.fromRGB(255, 219, 172), Color3.fromRGB(224, 172, 125), Color3.fromRGB(156, 102, 66), Color3.fromRGB(100, 66, 46) }
local HAIR =
	{ Color3.fromRGB(43, 32, 26), Color3.fromRGB(122, 82, 51), Color3.fromRGB(214, 176, 92), Color3.fromRGB(150, 150, 155), Color3.fromRGB(150, 60, 40) }
local SHOUTS = { "Oi!", "Mind out!", "Whoa!", "Slow down!", "Is that my parcel?" }

type Walker = {
	loop: WalkPaths.Loop,
	phase: number,
	speed: number,
	look: number,
	body: Model?,
	parts: { BasePart },
	tag: BillboardGui?,
	hopAt: number,
	side: number,
}
local walkers: { Walker } = {}

local function limb(model: Model, size: Vector3, color: Color3, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Size, p.Color = size, color
	p.Shape = shape or Enum.PartType.Block
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Parent = model
	return p
end

-- order matters: torso, head, hair, left leg, right leg, left arm, right arm
local function build(w: Walker): Model
	local n = w.look
	local shirt, legs, skin, hair = SHIRTS[n % #SHIRTS + 1], LEGS[n // 3 % #LEGS + 1], SKIN[n // 2 % #SKIN + 1], HAIR[n // 5 % #HAIR + 1]
	local model = Instance.new("Model")
	model.Name = "Walker"
	w.parts = {
		limb(model, Vector3.new(1.7, 2, 0.95), shirt),
		limb(model, Vector3.new(1.25, 1.25, 1.25), skin, Enum.PartType.Ball),
		limb(model, Vector3.new(1.35, 0.55, 1.35), hair),
		limb(model, Vector3.new(0.72, 2, 0.75), legs),
		limb(model, Vector3.new(0.72, 2, 0.75), legs),
		limb(model, Vector3.new(0.5, 1.8, 0.6), shirt),
		limb(model, Vector3.new(0.5, 1.8, 0.6), shirt),
	}
	w.parts[1].CastShadow = true
	return model
end

local function shout(w: Walker)
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(150, 28)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	tag.MaxDistance = 90
	tag.Adornee = w.parts[2]
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font, label.TextSize, label.TextColor3 = Enum.Font.GothamBold, 17, Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = SHOUTS[math.random(#SHOUTS)]
	label.Parent = tag
	tag.Parent = w.parts[2]
	task.delay(1.6, function()
		tag:Destroy()
	end)
end

function Pedestrians.start()
	local folder = Instance.new("Folder")
	folder.Name = "Pedestrians"
	folder.Parent = Workspace
	for i, loop in WalkPaths.Loops do
		for k = 1, PER_BLOCK do
			local seed = i * 31 + k * 17
			table.insert(walkers, {
				loop = loop,
				phase = loop.length * (k / PER_BLOCK + (seed % 7) / 30),
				speed = (4.2 + seed % 5 * 0.45) * (if k % 2 == 0 then 1 else -1),
				look = seed,
				body = nil,
				parts = {},
				tag = nil,
				hopAt = -10,
				side = 0,
			})
		end
	end
	RunService.PreRender:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye, clock = camera.CFrame.Position, Workspace:GetServerTimeNow()
		local ride = DriveController.ride
		local car = ride and not ride.chassis.Anchored and ride.chassis.Position
		local fast = math.abs(DriveController.telemetry.forwardSpeed) > 10
		local honked = os.clock() - (Store.get("Horn") or -10) < 0.2
		local parts, frames = {}, {}
		local draw = if Quality.level == 0 then DRAW elseif Quality.level == 1 then DRAW * 0.6 else 0
		for _, w in walkers do
			local s = clock % 86400 * w.speed + w.phase
			local x, z, heading, inX, inZ = WalkPaths.at(w.loop, s)
			if w.speed < 0 then
				heading += math.pi
			end
			local show = (x - eye.X) ^ 2 + (z - eye.Z) ^ 2 < draw * draw
			if show and not w.body then
				w.body = build(w);
				(w.body :: Model).Parent = folder
			elseif not show and w.body then
				(w.body :: Model):Destroy()
				w.body, w.parts, w.side = nil, {}, 0
			end
			if not show then
				continue
			end
			local since = os.clock() - w.hopAt
			local reach = if honked then 30 elseif fast then 13 else 0
			if car and since > 2 and (car.X - x) ^ 2 + (car.Z - z) ^ 2 < reach * reach then
				w.hopAt, since = os.clock(), 0
				shout(w)
			end
			w.side += ((if since < 2 then 6.5 else 0) - w.side) * math.min(1, dt * (if since < 2 then 14 else 2.5))
			local hop = if since < 0.45 then math.sin(since / 0.45 * math.pi) * 2.2 else 0
			local root = CFrame.new(x + inX * w.side, GROUND + hop, z + inZ * w.side) * CFrame.Angles(0, heading, 0)
			local swing = math.sin(s * 1.5) * 0.55
			local bob = math.abs(math.cos(s * 1.5)) * 0.12
			for _, p in w.parts do
				table.insert(parts, p)
			end
			table.insert(frames, root * CFrame.new(0, 3 + bob, 0))
			table.insert(frames, root * CFrame.new(0, 4.65 + bob, 0))
			table.insert(frames, root * CFrame.new(0, 5.1 + bob, 0.1))
			table.insert(frames, root * CFrame.new(-0.42, 2, 0) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, -1, 0))
			table.insert(frames, root * CFrame.new(0.42, 2, 0) * CFrame.Angles(-swing, 0, 0) * CFrame.new(0, -1, 0))
			table.insert(frames, root * CFrame.new(-1.1, 3.9 + bob, 0) * CFrame.Angles(if hop > 0 then 2.8 else -swing, 0, 0) * CFrame.new(0, -0.9, 0))
			table.insert(frames, root * CFrame.new(1.1, 3.9 + bob, 0) * CFrame.Angles(if hop > 0 then 2.8 else swing, 0, 0) * CFrame.new(0, -0.9, 0))
		end
		if #parts > 0 then
			Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return Pedestrians
