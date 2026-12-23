--!strict
-- North-up minimap: roads, GPS route, target, crates, raiders and you. Tap it, or press M, for the full map.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Navigator = require(script.Parent.Parent.World.Navigator)
local Raiders = require(script.Parent.Parent.World.Raiders)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local MapDraw = require(script.Parent.MapDraw)
local MapScreen = require(script.Parent.MapScreen)

local Minimap = {}
local SIZE, SCALE = 176, 0.17 -- pixels, pixels per stud

function Minimap.start()
	local gui = Kit.screen("Minimap", 9)
	local frame = Kit.new("Frame", {
		Name = "Map",
		Size = UDim2.fromOffset(SIZE, SIZE),
		BackgroundTransparency = 1,
		Parent = gui,
		AnchorPoint = if Kit.touch then Vector2.zero else Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16),
	}, { Kit.corner(20), Kit.stroke(Kit.Color.ink, 4), Kit.scale() })
	if Kit.touch then
		Kit.onLayout(function(inset, scale)
			frame.Position = UDim2.fromOffset(16, inset + 22 + (if Kit.goalBeside() then 72 else 150) * scale) -- under the wallet
		end)
	end
	-- a CanvasGroup also cuts off roads that run at an angle
	local window = Kit.new(
		"CanvasGroup",
		{ Name = "Window", Parent = frame, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(58, 126, 190) },
		{ Kit.corner(20) }
	)
	local world = Kit.new("Frame", { Name = "World", Size = UDim2.fromOffset(MapDraw.Width * SCALE, MapDraw.Depth * SCALE), Parent = window })
	MapDraw.draw(world, 1.35, false)

	local function dot(size: number, color: Color3, picture: string?): Frame
		local spot = Kit.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = if picture then 1 else 0,
			BackgroundColor3 = color,
			ZIndex = 7,
			Visible = false,
			Parent = world,
		}, { Kit.corner(size) })
		if picture then
			Kit.icon(spot, picture, 0, 0, size)
		end
		return spot
	end
	local target = dot(13, Kit.Color.accent)
	Kit.stroke(Color3.new(1, 1, 1), 2).Parent = target
	local crates, raiders, lines = {}, {}, {}
	for i = 1, 5 do
		crates[i] = dot(22, Kit.Color.amber, "gift")
		raiders[i] = dot(10, Kit.Color.red)
	end
	local me = MapDraw.arrow(window, 22)
	me.Position = UDim2.fromScale(0.5, 0.5)
	local press = Kit.new("TextButton", { Name = "Open", Parent = frame, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10 })
	press.Activated:Connect(MapScreen.toggle)
	if not Kit.touch then
		Kit.new("Frame", {
			Parent = frame,
			Name = "Key",
			Position = UDim2.fromOffset(-6, -6),
			Size = UDim2.fromOffset(24, 24),
			BackgroundColor3 = Kit.Color.text,
			ZIndex = 11,
		}, {
			Kit.corner(7),
			Kit.stroke(Kit.Color.ink, 2),
			Kit.label({
				Text = "M",
				Outline = false,
				TextColor3 = Kit.Color.ink,
				TextSize = 15,
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 12,
			}),
		})
	end

	RunService.RenderStepped:Connect(function()
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		if not root or not gui.Enabled then
			return
		end
		local p, look = root.Position, root.CFrame.LookVector
		local here = MapDraw.place(p.X, p.Z)
		world.Position = UDim2.fromOffset(SIZE / 2 - here.X.Scale * MapDraw.Width * SCALE, SIZE / 2 - here.Y.Scale * MapDraw.Depth * SCALE)
		me.Rotation = math.deg(math.atan2(look.X, -look.Z))

		local t = Navigator.target
		target.Visible = t ~= nil
		if t then
			target.BackgroundColor3 = t.color
			-- pin distant targets to the edge of the map so there is always a direction to follow
			local limit = (SIZE / 2 - 12) / SCALE
			target.Position = MapDraw.place(p.X + math.clamp(t.x - p.X, -limit, limit), p.Z + math.clamp(t.z - p.Z, -limit, limit))
		end
		local route = Navigator.route
		for i = 1, math.max(#route - 1, #lines) do
			if t and i < #route then
				lines[i] = MapDraw.segment(world, route[i].x, route[i].z, route[i + 1].x, route[i + 1].z, 34, t.color, 6, lines[i])
			elseif lines[i] then
				lines[i].Visible = false
			end
		end
		local event = Store.get("TownEvent")
		for i, d in crates do
			local crate = event and event.crates and event.crates[i]
			d.Visible = crate ~= nil and crate ~= false
			if crate then
				d.Position = MapDraw.place(crate.x, crate.z)
			end
		end
		local chasing = Raiders.mine()
		for i, d in raiders do
			local r = chasing[i]
			d.Visible = r ~= nil
			if r then
				d.Position = MapDraw.place(r.X, r.Z)
			end
		end
	end)
end

return Minimap
