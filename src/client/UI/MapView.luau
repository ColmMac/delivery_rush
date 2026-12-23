--!strict
--[[
	Draws the town from CityData plus everything that moves: you, the GPS route, delivery stops, crates and raiders.
	The minimap and the full map are both one of these.

	Static pieces sit at fractions of the canvas, so zooming is just resizing `canvas`.
	Only the player's arrow is ever rotated, because Roblox does not clip rotated objects to their parent.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityData = require(Shared.CityData)
local RoadNetwork = require(Shared.RoadNetwork)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Raiders = require(script.Parent.Parent.World.Raiders)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local C = Kit.Color

local MapView = {}

export type View = {
	canvas: Frame,
	me: Frame,
	streets: { TextLabel },
	-- reach: how far from you the current target may be drawn, in studs. Further targets stick to that edge.
	update: (position: Vector3, look: Vector3, reach: number?) -> (),
}

MapView.Extent = 800 -- studs from the middle of town to the edge of the canvas; the coast runs a little past it
MapView.Sea = Color3.fromRGB(33, 78, 112)
MapView.Blocks = {
	Homes = Color3.fromRGB(62, 92, 74),
	Park = Color3.fromRGB(58, 122, 74),
	Pond = Color3.fromRGB(58, 128, 172),
	Shops = Color3.fromRGB(80, 74, 86),
	Offices = Color3.fromRGB(66, 78, 104),
	Industry = Color3.fromRGB(84, 78, 72),
	Dealer = Color3.fromRGB(94, 82, 52),
	Depot = Color3.fromRGB(38, 92, 74),
} :: { [string]: Color3 }
MapView.Buildings = {
	House = Color3.fromRGB(136, 170, 146),
	Restaurant = Color3.fromRGB(240, 146, 88),
	Shop = Color3.fromRGB(206, 134, 214),
	Office = Color3.fromRGB(130, 170, 232),
	Warehouse = Color3.fromRGB(196, 172, 134),
	Landmark = Color3.fromRGB(247, 201, 92),
} :: { [string]: Color3 }

local EXTENT = MapView.Extent
local ROAD = Color3.fromRGB(164, 174, 192)
local ROUTE_WIDTH, CASING_WIDTH = 17, 27 -- studs
local DASH, GAP = 22, 16

local function at(x: number, z: number): UDim2
	return UDim2.fromScale((x + EXTENT) / (2 * EXTENT), (z + EXTENT) / (2 * EXTENT))
end

-- Reuses frames between redraws: take() them in order, then finish() hides the leftovers
local function pool(make: () -> any)
	local items, used = {}, 0
	return {
		take = function(): any
			used += 1
			items[used] = items[used] or make()
			items[used].Visible = true
			return items[used]
		end,
		finish = function()
			for i = used + 1, #items do
				items[i].Visible = false
			end
			used = 0
		end,
	}
end

-- Round marker with a white rim. Used on the maps and in the full map's list of stops.
function MapView.badge(size: number, color: Color3, text: string): TextLabel
	return Kit.new("TextLabel", {
		Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 0, BackgroundColor3 = color,
		Text = text, TextSize = math.floor(size * 0.6), Font = Kit.Black,
	}, { Kit.corner(size), Kit.stroke(Color3.new(1, 1, 1), 2) })
end

function MapView.create(parent: GuiObject, detailed: boolean): View
	local canvas = Kit.new("Frame", { Name = "Canvas", BackgroundTransparency = 1 }) :: Frame

	local function rect(name: string, x: number, z: number, w: number, d: number, color: Color3, layer: number, radius: number?): Frame
		return Kit.new("Frame", {
			Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = at(x, z), Size = UDim2.fromScale(w / (2 * EXTENT), d / (2 * EXTENT)),
			BackgroundColor3 = color, ZIndex = layer, Parent = canvas,
		}, if radius then { Kit.corner(radius) } else nil)
	end
	-- a straight piece of route; roads only ever run along x or z
	local function stretch(frame: Frame, ax: number, az: number, bx: number, bz: number, width: number, ends: number)
		frame.Position = at((ax + bx) / 2, (az + bz) / 2)
		local w, d = math.abs(ax - bx), math.abs(az - bz)
		frame.Size = if w > d then UDim2.fromScale((w + ends) / (2 * EXTENT), width / (2 * EXTENT)) else UDim2.fromScale(width / (2 * EXTENT), (d + ends) / (2 * EXTENT))
	end

	-- town ---------------------------------------------------------------------------------------
	rect("Beach", 0, 0, 1770, 1770, Color3.fromRGB(196, 178, 130), 1, 8)
	rect("Land", 0, 0, 1720, 1720, Color3.fromRGB(58, 98, 70), 1, 6)
	-- one slab of tarmac: the blocks on top leave exactly the streets showing
	local lines, widths = CityData.Lines, CityData.HalfWidths
	local span = lines[#lines] - lines[1] + 2 * widths[1]
	rect("Roads", 0, 0, span, span, ROAD, 2, 4)
	for _, b in CityData.Blocks do
		rect(b.kind, b.x, b.z, b.w, b.d, MapView.Blocks[b.kind], 3, if b.kind == "Pond" then 40 else 3)
	end
	for _, b in CityData.Buildings do
		rect(b.kind, b.x, b.z, b.w, b.d, MapView.Buildings[b.kind], 4, if detailed then 2 else nil)
	end

	local streets: { TextLabel } = {}
	if detailed then
		for i, name in CityData.Streets do
			for _, x in { -360, 597 } do -- the middle of a block, clear of the junctions
				table.insert(streets, Kit.new("TextLabel", { Name = "Street", AnchorPoint = Vector2.new(0.5, 0.5), Position = at(x, lines[i]), Size = UDim2.fromOffset(120, 12), Text = name, TextSize = 10, TextColor3 = C.bg, ZIndex = 5, Parent = canvas }))
			end
		end
	end

	-- landmarks and moving things ------------------------------------------------------------------
	local function marker(size: number, color: Color3, text: string, layer: number): TextLabel
		local badge = MapView.badge(size, color, text)
		badge.ZIndex = layer
		badge.Parent = canvas
		return badge
	end
	local function caption(badge: TextLabel, above: boolean): TextLabel
		return Kit.new("TextLabel", {
			Name = "Caption", AnchorPoint = Vector2.new(0.5, if above then 1 else 0), Position = if above then UDim2.new(0.5, 0, 0, -3) else UDim2.new(0.5, 0, 1, 3), Size = UDim2.fromOffset(150, 14), TextSize = 12, Parent = badge,
		}, { Kit.new("UIStroke", { Color = C.bg, Thickness = 2 }) })
	end
	for _, place in { { CityData.Points.dealer, "🚗", "Rush Motors" }, { CityData.Points.hq, "🏢", "Delivery HQ" } } do
		local point = place[1] :: RoadNetwork.Point
		local badge = marker(if detailed then 22 else 17, C.amber, place[2] :: string, 9)
		badge.Position = at(point.x, point.z - 80) -- on the building, not the kerb
		if detailed then
			caption(badge, true).Text = place[3] :: string
		end
	end

	local casing = pool(function()
		return rect("Casing", 0, 0, 1, 1, C.bg, 6)
	end)
	local route = pool(function()
		return rect("Route", 0, 0, 1, 1, C.accent, 8)
	end)
	local later = pool(function()
		return rect("Later", 0, 0, 1, 1, C.accent, 7)
	end)
	local stops = pool(function()
		local badge = marker(if detailed then 24 else 19, C.accent, "", 11)
		if detailed then
			caption(badge, false)
		end
		return badge
	end)
	local crates = pool(function()
		return marker(17, C.amber, "🎁", 10)
	end)
	local raiders = pool(function()
		return marker(14, C.red, "", 12)
	end)
	local destination = marker(if detailed then 24 else 19, C.amber, "📍", 11)

	local me = Kit.new("Frame", { Name = "Me", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = C.bg, ZIndex = 14, Parent = canvas }, { Kit.corner(12), Kit.stroke(Color3.new(1, 1, 1), 2.5) }) :: Frame
	local arrow = Kit.new("TextLabel", { Name = "Arrow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 20), Text = "▲", TextSize = 14, Parent = me })
	canvas.Parent = parent

	-- the road still to come after the current stop, as dashes in the colour of the stop it leads to
	local drawnLegs: any = nil
	local function drawLater()
		if drawnLegs == Navigator.legs then
			return
		end
		drawnLegs = Navigator.legs
		for i, leg in Navigator.legs do
			for k = 1, #leg - 1 do
				local a, b = leg[k], leg[k + 1]
				local dx, dz = b.x - a.x, b.z - a.z
				local length = math.abs(dx) + math.abs(dz)
				local count = math.max(1, math.floor(length / (DASH + GAP) + 0.5))
				for n = 1, count do
					local t, h = (n - 0.5) / count, math.min(DASH, length) / length / 2
					local dash = later.take()
					dash.BackgroundColor3 = Navigator.stops[i + 1].color
					stretch(dash, a.x + dx * (t - h), a.z + dz * (t - h), a.x + dx * (t + h), a.z + dz * (t + h), 11, 0)
				end
			end
		end
		later.finish()
	end

	local function drawRoute(p: Vector3, color: Color3)
		local points = Navigator.route
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			if i == 1 then
				-- the route is recalculated a few times a second; in between, eat up the part already driven
				local dx, dz = b.x - a.x, b.z - a.z
				local t = math.clamp(((p.X - a.x) * dx + (p.Z - a.z) * dz) / math.max(dx * dx + dz * dz, 0.01), 0, 1)
				a = { x = a.x + dx * t, z = a.z + dz * t }
			end
			stretch(casing.take(), a.x, a.z, b.x, b.z, CASING_WIDTH, CASING_WIDTH)
			local line = route.take()
			line.BackgroundColor3 = color
			stretch(line, a.x, a.z, b.x, b.z, ROUTE_WIDTH, ROUTE_WIDTH)
		end
	end

	local function update(p: Vector3, look: Vector3, reach: number?)
		me.Position = at(p.X, p.Z)
		arrow.Rotation = math.deg(math.atan2(look.X, -look.Z))

		-- keeps the place you are heading for on the visible part of the map
		local function pinned(x: number, z: number): UDim2
			if reach then
				return at(p.X + math.clamp(x - p.X, -reach, reach), p.Z + math.clamp(z - p.Z, -reach, reach))
			end
			return at(x, z)
		end
		local target = Navigator.target
		drawLater()
		if target then
			drawRoute(p, target.color)
		end
		casing.finish()
		route.finish()
		for i, stop in Navigator.stops do
			local badge = stops.take()
			badge.BackgroundColor3, badge.Text = stop.color, stop.icon
			badge.Position = if i == 1 and not Navigator.detour then pinned(stop.x, stop.z) else at(stop.x, stop.z)
			if detailed then
				badge.Caption.Text = stop.name
			end
		end
		stops.finish()
		destination.Visible = target ~= nil and Navigator.detour
		if target and destination.Visible then
			destination.BackgroundColor3 = target.color
			destination.Position = pinned(target.x, target.z)
		end

		local event = Store.get("TownEvent")
		for _, crate in event and event.crates or {} do
			local badge = crates.take()
			badge.Position, badge.Text = at(crate.x, crate.z), "🎁"
		end
		for _, flag in event and event.points or {} do
			local badge = crates.take()
			badge.Position, badge.Text = at(flag.x, flag.z), "🚩"
		end
		crates.finish()
		for _, raider in Raiders.mine() do
			raiders.take().Position = at(raider.X, raider.Z)
		end
		raiders.finish()
	end

	return { canvas = canvas, me = me, streets = streets, update = update }
end

return MapView
