--!strict
-- North-up minimap drawn from the road data: roads, GPS route, target, crates, raiders and you.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CityData = require(ReplicatedStorage:WaitForChild("Shared").CityData)
local SightConfig = require(ReplicatedStorage.Shared.SightConfig)
local Audio = require(script.Parent.Parent.Audio)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Raiders = require(script.Parent.Parent.World.Raiders)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)

local Minimap = {}
local SIZE, SCALE = 176, 0.17 -- pixels, pixels per stud
local EXTENT = 860
local BIG = 560 -- the full map
local big = false

function Minimap.start()
	local gui = Kit.screen("Minimap", 9)
	local scale = Kit.scale()
	local window = Kit.new("Frame", {
		Name = "Map",
		Size = UDim2.fromOffset(SIZE, SIZE),
		BackgroundColor3 = Color3.fromRGB(86, 132, 84),
		ClipsDescendants = true,
		Parent = gui,
		AnchorPoint = if Kit.touch then Vector2.zero else Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -14),
	}, { Kit.corner(16), Kit.stroke(Kit.Color.bg, 4), scale })
	local corner = { AnchorPoint = window.AnchorPoint, Position = window.Position }
	local world =
		Kit.new("Frame", { Name = "World", BackgroundTransparency = 1, Size = UDim2.fromOffset(EXTENT * 2 * SCALE, EXTENT * 2 * SCALE), Parent = window })

	local zoom = Kit.new("UIScale", { Scale = 1, Parent = world })

	local function place(x: number, z: number): UDim2
		return UDim2.fromOffset((x + EXTENT) * SCALE, (z + EXTENT) * SCALE)
	end
	local function segment(ax: number, az: number, bx: number, bz: number, width: number, color: Color3, z: number, existing: Frame?): Frame
		local dx, dz = bx - ax, bz - az
		local line = existing or Kit.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Parent = world, ZIndex = z, BackgroundColor3 = color })
		line.Position = place((ax + bx) / 2, (az + bz) / 2)
		line.Size = UDim2.fromOffset(math.sqrt(dx * dx + dz * dz) * SCALE + width, width)
		line.Rotation = math.deg(math.atan2(dz, dx))
		line.Visible = true
		return line
	end
	for _, edge in CityData.Edges do
		local a, b = CityData.Nodes[edge[1]], CityData.Nodes[edge[2]]
		segment(a.x, a.z, b.x, b.z, 8, Color3.fromRGB(232, 234, 238), 1)
	end
	local function dot(size: number, color: Color3, text: string?): TextLabel
		return Kit.new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = if text then 1 else 0,
			BackgroundColor3 = color,
			Text = text or "",
			TextSize = size - 2,
			ZIndex = 5,
			Visible = false,
			Parent = world,
		}, { Kit.corner(size) })
	end
	local dealer = dot(17, Kit.Color.amber, "🚗")
	dealer.Position = place(CityData.Points.dealer.x, CityData.Points.dealer.z - 40)
	dealer.Visible = true
	local sights = {}
	for _, sight in SightConfig.List do
		sights[sight.id] = dot(14, Kit.Color.bg, "?")
		sights[sight.id].Position = place(sight.x, sight.z)
	end
	Store.on("Sights", function(found)
		for id, d in sights do
			d.Text = if found[id] then SightConfig.ById[id].icon else "?"
			d.TextColor3 = Color3.new(1, 1, 1)
			d.Visible = true
		end
	end)
	local target = dot(13, Kit.Color.accent)
	Kit.stroke(Color3.new(1, 1, 1), 2).Parent = target
	local others: { TextLabel } = {}
	for i = 1, 12 do
		others[i] = dot(9, Color3.fromRGB(150, 108, 230))
		Kit.stroke(Color3.new(1, 1, 1), 1).Parent = others[i]
	end
	local vehicles = Workspace:WaitForChild("Vehicles")
	local crates, raiders, lines = {}, {}, {}
	for i = 1, 5 do
		crates[i] = dot(15, Kit.Color.amber, "🎁")
		raiders[i] = dot(10, Kit.Color.red)
	end
	local me = Kit.new("TextLabel", {
		Name = "Me",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		Text = "▲",
		TextSize = 20,
		TextColor3 = Kit.Color.blue,
		ZIndex = 8,
		Parent = window,
	}, {
		Kit.new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2 }),
	})

	local hint = Kit.label({
		Text = if Kit.touch then "Tap to close" else "M to close",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(200, 20),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 9,
		Visible = false,
		Parent = window,
	})
	local side = SIZE
	local function layout()
		local camera = Workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		-- fits any screen, whatever the interface scale
		side = if big then math.min(BIG, (math.min(view.X, view.Y) - 40) / scale.Scale) else SIZE
		window.Size = UDim2.fromOffset(side, side)
		window.AnchorPoint = if big then Vector2.new(0.5, 0.5) else corner.AnchorPoint
		window.Position = if big then UDim2.fromScale(0.5, 0.5) else corner.Position
		zoom.Scale = if big then side / (EXTENT * 2 * SCALE) else 1
		hint.Visible = big
		gui.DisplayOrder = if big then 30 else 9
	end
	local function toggle()
		big = not big
		Audio.play("Click")
		layout()
	end
	Kit.new("TextButton", { Name = "Toggle", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = window }).Activated
		:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect) then
			toggle()
		end
	end)
	Kit.onResize(function(f, view)
		if Kit.touch then
			-- between the wallet and the steering buttons, smaller if a short screen needs it
			local y = view.bar + 10 + 70 * f
			corner.Position = UDim2.fromOffset(14, y)
			scale.Scale = math.min(f, (view.height - 147 * f - 8 - y) / SIZE)
		end
		layout()
	end)

	RunService.RenderStepped:Connect(function()
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		if not root then
			return
		end
		local p, look = root.Position, root.CFrame.LookVector
		if big then
			world.Position = UDim2.fromOffset(0, 0)
			me.Position = UDim2.fromScale((p.X + EXTENT) / (EXTENT * 2), (p.Z + EXTENT) / (EXTENT * 2))
		else
			world.Position = UDim2.fromOffset(SIZE / 2 - (p.X + EXTENT) * SCALE, SIZE / 2 - (p.Z + EXTENT) * SCALE)
			me.Position = UDim2.fromScale(0.5, 0.5)
		end
		me.Rotation = math.deg(math.atan2(look.X, -look.Z))

		local t = Navigator.target
		target.Visible = t ~= nil
		if t then
			target.BackgroundColor3 = t.color
			-- pin distant targets to the edge of the map so there is always a direction to follow
			local limit = if big then math.huge else (SIZE / 2 - 12) / SCALE
			target.Position = place(p.X + math.clamp(t.x - p.X, -limit, limit), p.Z + math.clamp(t.z - p.Z, -limit, limit))
		end
		local route = Navigator.route
		for i = 1, math.max(#route - 1, #lines) do
			if t and i < #route then
				lines[i] = segment(route[i].x, route[i].z, route[i + 1].x, route[i + 1].z, 5, t.color, 3, lines[i])
				lines[i].BackgroundColor3 = t.color
			elseif lines[i] then
				lines[i].Visible = false
			end
		end
		local event = Store.get("TownEvent")
		for i, d in crates do
			local crate = event and event.crates and event.crates[i]
			d.Visible = crate ~= nil and crate ~= false
			if crate then
				d.Position = place(crate.x, crate.z)
			end
		end
		local used = 0
		for _, model in vehicles:GetChildren() do
			if used < #others and model:GetAttribute("Owner") ~= Players.LocalPlayer.UserId then
				local at = (model :: Model):GetPivot().Position
				used += 1
				others[used].Position = place(at.X, at.Z)
			end
		end
		for i, d in others do
			d.Visible = i <= used
		end
		local chasing = Raiders.mine()
		for i, d in raiders do
			local r = chasing[i]
			d.Visible = r ~= nil
			if r then
				d.Position = place(r.X, r.Z)
			end
		end
	end)
end

return Minimap
