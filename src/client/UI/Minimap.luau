--!strict
-- North-up minimap, on a phone a round one at the top right: roads, GPS route, target, crates, saucers, breakdowns, raiders, racers and you. Tap it for the road map.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local SaucerPath = require(Shared.SaucerPath)

local Here = require(script.Parent.Parent.World.Here)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Racers = require(script.Parent.Parent.World.Racers)
local Raiders = require(script.Parent.Parent.World.Raiders)
local Stranded = require(script.Parent.Parent.World.Stranded)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local MapDraw = require(script.Parent.MapDraw)
local MapScreen = require(script.Parent.MapScreen)
local Phone = require(script.Parent.Phone)

local C = Kit.Color

local Minimap = {}
local WIDE, SIZE, SCALE = if Kit.touch then 176 else Kit.Column, 176, 0.17 -- pixels, pixels per stud
local CORNER = if Kit.touch then SIZE / 2 else 12

function Minimap.start()
	local gui = Kit.screen("Minimap", 9)
	local frame = Kit.new("Frame", {
		Name = "Map",
		Size = UDim2.fromOffset(WIDE, SIZE),
		BackgroundTransparency = 1,
		Parent = gui,
		AnchorPoint = if Kit.touch then Vector2.new(1, 0) else Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16),
	}, { Kit.corner(CORNER), Kit.stroke(C.orange, 2.5), Kit.scale() })
	if Kit.touch then
		Kit.onLayout(function(inset, scale)
			frame.Position = UDim2.new(1, -14, 0, math.max(5 + Phone.Tile * scale, (inset + Phone.Tile * scale) / 2) + 8) -- under the menu, over the speed
		end)
	else
		Kit.dock(frame, 1, 90)
	end
	-- a CanvasGroup also cuts off roads that run at an angle
	local window = Kit.new(
		"CanvasGroup",
		{ Name = "Window", Parent = frame, Size = UDim2.fromScale(1, 1), BackgroundColor3 = MapDraw.Water },
		{ Kit.corner(CORNER) }
	)
	local map, world = Here.map, nil :: Frame?
	local drawn: { [string]: Frame } = {}
	local movers: { Frame } = {} -- what moves about on the map goes along to the next one

	local function dot(size: number, color: Color3, picture: string?): Frame
		local spot = Kit.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = if picture then 1 else 0,
			BackgroundColor3 = color,
			ZIndex = 7,
			Visible = false,
		}, { Kit.corner(size) })
		table.insert(movers, spot)
		if picture then
			Kit.icon(spot, picture, 0, 0, size, { ImageColor3 = color })
		end
		return spot
	end
	local target = dot(13, Kit.Color.bright)
	Kit.stroke(Color3.new(1, 1, 1), 2).Parent = target
	local stranded = dot(22, Kit.Color.orange, "@wrench")
	local crates, raiders, lines = {}, {}, {}
	for i = 1, 5 do
		crates[i] = dot(18, Kit.Color.amber, "@gift")
		raiders[i] = dot(10, Kit.Color.red)
	end
	local rivals = {}
	for i = 1, EventConfig.Town.Race.most do
		rivals[i] = dot(11, Kit.Color.amber)
		Kit.stroke(Kit.Color.black, 1.5).Parent = rivals[i]
	end
	local saucers = {}
	for i = 1, EventConfig.Town.Invasion.saucers do
		saucers[i] = dot(22, Color3.new(1, 1, 1), "ufo") -- a coloured picture, so not tinted
	end
	Here.on(function(now)
		if world then
			world.Parent = nil
		end
		local size = MapDraw.size(now) * SCALE
		if not drawn[now.id] then
			drawn[now.id] = Kit.new("Frame", { Name = "World", Size = UDim2.fromOffset(size.X, size.Y) })
			MapDraw.draw(now, drawn[now.id], 1.35, false)
		end
		map, world = now, drawn[now.id]
		drawn[now.id].Parent = window
		for _, spot in movers do
			spot.Parent = world
		end
	end)
	local me = MapDraw.arrow(window, 22)
	me.Position = UDim2.fromScale(0.5, 0.5)
	local press = Kit.new(
		"TextButton",
		{ Name = "Open", Parent = frame, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10 },
		{ Kit.corner(CORNER) }
	)
	press.Activated:Connect(MapScreen.toggle)
	if not Kit.touch then
		Kit.new(
			"Frame",
			{ Parent = frame, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 11 },
			{ Kit.corner(12), Kit.stroke(C.orange, 2.5) }
		)
	end

	-- Roblox lays out and draws the whole map again after the smallest change to anything on it. So everything keeps to
	-- whole pixels and moves at the same moment as the map does, or ten times a second, and most frames change nothing.
	local function across(x: number): number
		return math.round((x - map.bounds.x0) * SCALE)
	end
	local function down(z: number): number
		return math.round((z - map.bounds.z0) * SCALE)
	end
	local function put(spot: Frame, x: number, z: number)
		spot.Position = UDim2.fromOffset(across(x), down(z))
	end

	local lastX, lastZ, since = 0, 0, 0
	RunService.RenderStepped:Connect(function(dt)
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		if not root or not world or not gui.Enabled then
			return
		end
		local p, look = root.Position, root.CFrame.LookVector
		local x, z, half, tall = across(p.X), down(p.Z), WIDE // 2, frame.Size.Y.Offset // 2
		me.Rotation = math.round(math.deg(math.atan2(look.X, -look.Z)))
		since += dt
		if x == lastX and z == lastZ and since < 0.1 then
			return
		end
		lastX, lastZ, since = x, z, 0
		world.Position = UDim2.fromOffset(half - x, tall - z)

		local t = Navigator.target
		target.Visible = t ~= nil
		if t then
			target.BackgroundColor3 = t.color
			-- pin distant targets to the edge of the map so there is always a direction to follow
			local dx, dz = across(t.x) - x, down(t.z) - z
			if Kit.touch then -- round
				local k = math.min(1, (half - 12) / math.max(math.sqrt(dx * dx + dz * dz), 1))
				dx, dz = math.round(dx * k), math.round(dz * k)
			else
				dx, dz = math.clamp(dx, 12 - half, half - 12), math.clamp(dz, 12 - tall, tall - 12)
			end
			target.Position = UDim2.fromOffset(x + dx, z + dz)
		end
		local route = Navigator.path
		local function corner(i: number): (number, number)
			return map.bounds.x0 + across(route[i].x) / SCALE, map.bounds.z0 + down(route[i].z) / SCALE
		end
		for i = 1, math.max(#route - 1, #lines) do
			if t and i < #route then
				local ax, az = corner(i)
				local bx, bz = corner(i + 1)
				lines[i] = MapDraw.segment(map, world, ax, az, bx, bz, 34, t.color, 6, lines[i])
			elseif lines[i] then
				lines[i].Visible = false
			end
		end
		local event = Store.get("TownEvent")
		for i, d in crates do
			local crate = event and event.crates and event.crates[i]
			d.Visible = crate ~= nil and crate ~= false
			if crate then
				put(d, crate.x, crate.z)
			end
		end
		for i, d in saucers do
			local saucer = event and event.saucers and event.saucers[i]
			d.Visible = saucer ~= nil and saucer ~= false
			if saucer then
				put(d, SaucerPath.at(saucer, Workspace:GetServerTimeNow()))
			end
		end
		local breakdown = Stranded.at
		stranded.Visible = breakdown ~= nil
		if breakdown then
			put(stranded, breakdown.X, breakdown.Z)
		end
		local spots = Racers.spots()
		for i, d in rivals do
			local at = spots[i]
			d.Visible = at ~= nil
			if at then
				put(d, at.X, at.Z)
			end
		end
		local chasing = Raiders.mine()
		for i, d in raiders do
			local r = chasing[i]
			d.Visible = r ~= nil
			if r then
				put(d, r.X, r.Z)
			end
		end
	end)
end

return Minimap
