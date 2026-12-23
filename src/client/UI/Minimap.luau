--!strict
-- North-up minimap drawn from the road data: roads, GPS route, target, crates, raiders and you.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local CityData = require(ReplicatedStorage:WaitForChild("Shared").CityData)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Raiders = require(script.Parent.Parent.World.Raiders)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)

local Minimap = {}
local SIZE, SCALE = 176, 0.17 -- pixels, pixels per stud
local EXTENT = 860

function Minimap.start()
	local gui = Kit.screen("Minimap", 9)
	local window = Kit.new("Frame", {
		Name = "Map",
		Size = UDim2.fromOffset(SIZE, SIZE),
		BackgroundColor3 = Color3.fromRGB(86, 132, 84),
		ClipsDescendants = true,
		Parent = gui,
		AnchorPoint = if Kit.touch then Vector2.zero else Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16),
	}, { Kit.corner(20), Kit.stroke(Kit.Color.ink, 4), Kit.scale() })
	if Kit.touch then
		Kit.onLayout(function(inset, scale)
			window.Position = UDim2.fromOffset(16, inset + 22 + (if Kit.goalBeside() then 72 else 150) * scale) -- under the wallet
		end)
	end
	local world =
		Kit.new("Frame", { Name = "World", BackgroundTransparency = 1, Size = UDim2.fromOffset(EXTENT * 2 * SCALE, EXTENT * 2 * SCALE), Parent = window })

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
	local function dot(size: number, color: Color3, picture: string?): Frame
		local spot = Kit.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = if picture then 1 else 0,
			BackgroundColor3 = color,
			ZIndex = 5,
			Visible = false,
			Parent = world,
		}, { Kit.corner(size) })
		if picture then
			Kit.icon(spot, picture, 0, 0, size)
		end
		return spot
	end
	local dealer = dot(26, Kit.Color.amber, "car")
	dealer.Position = place(CityData.Points.dealer.x, CityData.Points.dealer.z - 40)
	dealer.Visible = true
	local target = dot(13, Kit.Color.accent)
	Kit.stroke(Color3.new(1, 1, 1), 2).Parent = target
	local crates, raiders, lines = {}, {}, {}
	for i = 1, 5 do
		crates[i] = dot(22, Kit.Color.amber, "gift")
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

	RunService.RenderStepped:Connect(function()
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		if not root then
			return
		end
		local p, look = root.Position, root.CFrame.LookVector
		world.Position = UDim2.fromOffset(SIZE / 2 - (p.X + EXTENT) * SCALE, SIZE / 2 - (p.Z + EXTENT) * SCALE)
		me.Rotation = math.deg(math.atan2(look.X, -look.Z))

		local t = Navigator.target
		target.Visible = t ~= nil
		if t then
			target.BackgroundColor3 = t.color
			-- pin distant targets to the edge of the map so there is always a direction to follow
			local limit = (SIZE / 2 - 12) / SCALE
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
