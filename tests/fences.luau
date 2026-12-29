--[[ lune run tests/fences : the guard rails along the edge of the maps (server/Fences)
	Builds them on the real map, checks that they keep nobody from anywhere, and draws the result in build/fences.svg. ]]
local Engine = require("./engine")
local fs = require("@lune/fs")
local passed, failed = 0, 0
local function check(name, ok, info)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print(`  {if ok then "ok  " else "FAIL"} {name}  {if ok then "" else tostring(info or "")}`)
end
Engine.loadPlace("build/DeliveryRush.rbxl", true)
local env = Engine.environment({})
local service, raw = Engine.service, Engine.raw
local Shared, Server = service("ReplicatedStorage").Shared, service("ServerScriptService").Server
local City, Net, Config = env.require(Shared.CityData), env.require(Shared.RoadNetwork), env.require(Shared.FenceConfig)
local Fences = env.require(Server.Fences)
local CFrame = Engine.roblox.CFrame
local city = service("Workspace").City

-- everything that stands about, in squares of 64 studs
local CELL = 64
local grid = {}
local function put(part)
	local p, s = part.CFrame, part.Size
	local r = p.RightVector
	local u, l = p.UpVector, p.LookVector
	local ex = (math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z) / 2
	local ey = (math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z) / 2
	local ez = (math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z) / 2
	if p.Y - ey > 12 then
		return
	end
	local box = { part = part, x = p.X, y = p.Y, z = p.Z, ex = ex, ey = ey, ez = ez }
	for gx = (p.X - ex) // CELL, (p.X + ex) // CELL do
		for gz = (p.Z - ez) // CELL, (p.Z + ez) // CELL do
			local key = gx * 4096 + gz
			grid[key] = grid[key] or {}
			table.insert(grid[key], box)
		end
	end
end
for _, group in city:GetChildren() do
	if group.Name ~= "Ground" and group.Name ~= "Backdrop" then
		for _, item in group:GetDescendants() do
			if item:IsA("BasePart") and item.CanQuery then
				put(item)
			end
		end
	end
end
-- a little too careful: boxes that are at an angle count as wider than they are
Engine.overlap = function(cf, size)
	local r, l = cf.RightVector, cf.LookVector
	local ex, ez = (math.abs(r.X) * size.X + math.abs(l.X) * size.Z) / 2, (math.abs(r.Z) * size.X + math.abs(l.Z) * size.Z) / 2
	local found = {}
	for _, box in grid[cf.X // CELL * 4096 + cf.Z // CELL] or {} do
		if math.abs(box.x - cf.X) < ex + box.ex and math.abs(box.z - cf.Z) < ez + box.ez and math.abs(box.y - cf.Y) < size.Y / 2 + box.ey then
			table.insert(found, box.part)
		end
	end
	return found
end

local planned = Fences.plan()
local from = os.clock()
Engine.task.spawn(Fences.build, city)
Engine.run(20)
print(`  {#planned} planned, {Fences.count} built in {math.floor((os.clock() - from) * 1000)} ms`)
local rails = {}
for _, rail in city.Fences:GetChildren() do
	table.insert(rails, rail:FindFirstChild("Barrier").CFrame)
end
check("the edge of the map is framed", Fences.count > 110 and Fences.count <= Config.Most, Fences.count)

local onRoad, atDoor = 0, 0
for _, cf in rails do
	for k = -1, 1 do
		local p = cf * CFrame.new(k * Config.Section / 2, 0, 0)
		local at = Net.snap(p.X, p.Z)
		onRoad += if at.off < at.half + 4 then 1 else 0
	end
	for _, place in City.Locations do
		atDoor += if (place.x - cf.X) ^ 2 + (place.z - cf.Z) ^ 2 < (Config.Address - 1) ^ 2 then 1 else 0
	end
end
check("none stands on a road", onRoad == 0, onRoad)
check("none stands in front of an address", atDoor == 0, atDoor)

-- the longest stretch without an opening
local longest = 0
local near = {}
for i, cf in rails do
	near[i] = {}
	for k, other in rails do
		if k ~= i and (cf.Position - other.Position).Magnitude < Config.Section * 1.35 then
			table.insert(near[i], k)
		end
	end
end
local seen = {}
for i in rails do
	local queue, size = { i }, 0
	while #queue > 0 do
		local at = table.remove(queue)
		if not seen[at] then
			seen[at] = true
			size += 1
			for _, k in near[at] do
				table.insert(queue, k)
			end
		end
	end
	longest = math.max(longest, size)
end
check(`there is always an opening: at most {longest} rails in a row`, longest <= Config.Run, longest)

local solid, giving = 0, 0
for _, prop in city.Props:GetChildren() do
	if prop.Name == "GuardRail" then
		if prop:GetAttribute("Break") then
			giving += 1
		else
			solid += 1
		end
	end
end
check("the old rails hold, with openings", solid > 80 and giving > 20, `{solid} {giving}`)

local out = {
	'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-2250 -2350 4400 4400" width="1400" height="1400"><rect x="-2250" y="-2350" width="4400" height="4400" fill="#26402a"/>',
}
for _, e in City.Edges do
	local a, b = City.Nodes[e[1]], City.Nodes[e[2]]
	table.insert(out, `<line x1="{a.x}" y1="{a.z}" x2="{b.x}" y2="{b.z}" stroke="#777" stroke-width="{e[3] * 2}" stroke-linecap="round"/>`)
end
for _, p in City.Locations do
	table.insert(out, `<circle cx="{p.x}" cy="{p.z}" r="10" fill="#4af"/>`)
end
local function line(cf, color)
	local a, b = cf * CFrame.new(-12, 0, 0), cf * CFrame.new(12, 0, 0)
	table.insert(out, `<line x1="{a.X}" y1="{a.Z}" x2="{b.X}" y2="{b.Z}" stroke="{color}" stroke-width="9"/>`)
end
for _, p in planned do
	line(CFrame.new(p.x, 0, p.z) * CFrame.Angles(0, math.atan2(p.out.X, p.out.Z), 0), "#c33")
end
for _, cf in rails do
	line(cf, "#fd3")
end
for _, prop in city.Props:GetChildren() do
	if prop.Name == "GuardRail" then
		line(prop:GetAttribute("Base"), if prop:GetAttribute("Break") then "#fff" else "#f80")
	end
end
table.insert(out, "</svg>")
fs.writeFile("build/fences.svg", table.concat(out, "\n"))
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	require("@lune/process").exit(1)
end
