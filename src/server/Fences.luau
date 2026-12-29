--!strict
--[[
	Puts guard rails along the outer edge of both maps when the server starts (settings: FenceConfig). Which side of which
	road is the edge follows from the road network, so a road that is added to the town gets its rails by itself. A rail is
	left out wherever something already stands, a drive or a car park joins the road, or the ground is not level.

	The rails that the town file has on the bends of the ring road become solid as well. Those were scenery that flew off
	when a car touched it.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityData = require(Shared.CityData)
local Config = require(Shared.FenceConfig)
local RoadNetwork = require(Shared.RoadNetwork)

local Fences = {}
local FRAME_BUDGET = 0.004
local STEP = 60 -- studs between the places that are looked at on the way out
local LEVEL = 1.2 -- studs that the ground under a rail may be off the level of the road
local CELL = 32

type Post = { x: number, z: number, out: Vector3 } -- the middle of a rail, and the way out of town
Fences.count = 0

-- Whether there is anything further out for this side of the road to lead to
local function edgeOfMap(x: number, z: number, out: Vector3, half: number): boolean
	for d = half + STEP, half + Config.Beyond, STEP do
		if RoadNetwork.snap(x + out.X * d, z + out.Z * d).off < d * 0.8 then
			return false
		end
	end
	return true
end

-- Where rails belong going by the roads alone. The same list every time
function Fences.plan(): { Post }
	local Nodes = CityData.Nodes
	local joins: { [number]: { { to: number, half: number } } } = {}
	for _, e in CityData.Edges do
		for i = 1, 2 do
			joins[e[i]] = joins[e[i]] or {}
			table.insert(joins[e[i]], { to = e[3 - i], half = e[3] })
		end
	end
	-- addresses, seen from the road they are on, and where players appear
	local keep: { [number]: { RoadNetwork.Point } } = {}
	local function clear(x: number, z: number)
		local key = x // 128 * 4096 + z // 128
		keep[key] = keep[key] or {}
		table.insert(keep[key], { x = x, z = z })
	end
	for _, place in CityData.Locations do
		local at = RoadNetwork.snap(place.x, place.z)
		clear(place.x, place.z)
		clear(at.x, at.z)
	end
	for _, point in CityData.Points :: { [string]: RoadNetwork.Point } do
		clear(point.x, point.z)
	end
	local function visited(x: number, z: number): boolean
		for cx = -1, 1 do
			for cz = -1, 1 do
				for _, p in keep[(x // 128 + cx) * 4096 + z // 128 + cz] or {} do
					if (p.x - x) ^ 2 + (p.z - z) ^ 2 < Config.Address ^ 2 then
						return true
					end
				end
			end
		end
		return false
	end

	local posts: { Post } = {}
	local runs, last = { [1] = 0, [-1] = 0 }, 0
	for _, e in CityData.Edges do
		local a, b, half = Nodes[e[1]], Nodes[e[2]], e[3]
		local dx, dz = b.x - a.x, b.z - a.z
		local len = math.sqrt(dx * dx + dz * dz)
		if e[1] ~= last then -- another road: rails are counted along each
			runs[1], runs[-1] = 0, 0
		end
		last = e[2]
		-- how far from either end a road that joins there needs
		local room = { 0, 0 }
		for i = 1, 2 do
			if #joins[e[i]] ~= 2 then
				for _, other in joins[e[i]] do
					if other.to ~= e[3 - i] then
						room[i] = math.max(room[i], other.half + Config.Junction)
					end
				end
			end
		end
		local n = math.max(1, math.floor(len / Config.Section + 0.5))
		for k = 1, n do
			local along = (k - 0.5) * len / n
			local x, z = a.x + dx * along / len, a.z + dz * along / len
			for side = -1, 1, 2 do
				local out = Vector3.new(dz / len * side, 0, -dx / len * side)
				local off = half + Config.Beside
				local px, pz = x + out.X * off, z + out.Z * off
				runs[side] += 1
				if
					runs[side] % (Config.Run + Config.Gap) < Config.Run
					and along - Config.Section / 2 >= room[1]
					and len - along - Config.Section / 2 >= room[2]
					and RoadNetwork.snap(px, pz).off > off - 1.5 -- on the inside of a sharp bend
					and not visited(px, pz)
					and edgeOfMap(x, z, out, half)
				then
					table.insert(posts, { x = px, z = pz, out = out })
				end
			end
		end
	end
	return posts
end

local function barrier(at: CFrame, parent: Instance)
	local wall = Instance.new("Part")
	wall.Name, wall.Transparency = "Barrier", 1
	wall.Anchored, wall.CanTouch, wall.CastShadow = true, false, false
	wall.Size = Vector3.new(Config.Section + 1, Config.Barrier.Height, Config.Barrier.Thick)
	wall.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1) -- cars slide along it
	wall.CFrame = at * CFrame.new(0, Config.Barrier.Height / 2, 0)
	wall.Parent = parent
end

function Fences.build(city: Instance)
	local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Props"):FindFirstChild("GuardRail") :: Model?
	if not template then
		warn("[Fences] Assets.Props has no GuardRail")
		return
	end
	local slice = os.clock()
	local function breathe()
		if os.clock() - slice > FRAME_BUDGET then
			task.wait()
			slice = os.clock()
		end
	end

	local old = {}
	local props = city:FindFirstChild("Props")
	for _, prop in if props then props:GetChildren() else {} do
		if prop.Name == "GuardRail" and prop:GetAttribute("Break") then
			table.insert(old, prop)
		end
	end
	for i, prop in old do
		local base = prop:GetAttribute("Base") :: CFrame?
		if base and i % (Config.Run + Config.Gap) < Config.Run then -- the others still give way, which is an opening too
			prop:SetAttribute("Break", nil)
			barrier(base, prop)
			breathe()
		end
	end

	-- trees are planted while this is going on, so their markers count
	local plants: { [number]: { Vector3 } } = {}
	local garden = city:FindFirstChild("Plants")
	for _, plant in if garden then garden:GetChildren() else {} do
		if plant:IsA("BasePart") then
			local p = plant.Position
			local key = p.X // CELL * 4096 + p.Z // CELL
			plants[key] = plants[key] or {}
			table.insert(plants[key], p)
		end
	end
	local function planted(at: CFrame): boolean
		for cx = -1, 1 do
			for cz = -1, 1 do
				for _, p in plants[(at.X // CELL + cx) * 4096 + at.Z // CELL + cz] or {} do
					local to = at:PointToObjectSpace(p)
					if math.abs(to.X) < Config.Section / 2 + 2 and math.abs(to.Z) < 3 then
						return true
					end
				end
			end
		end
		return false
	end

	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Include
	down.FilterDescendantsInstances = { city, Workspace.Terrain }
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = { city }
	-- bare ground or the verge, as high as it is beside the road; paving there means that cars come through
	local function bare(p: Vector3): number?
		local hit = Workspace:Raycast(p + Vector3.new(0, 12, 0), Vector3.new(0, -24, 0), down)
		if not hit or hit.Material == Enum.Material.Water or math.abs(hit.Position.Y) > LEVEL then
			return nil
		elseif hit.Instance ~= Workspace.Terrain and hit.Instance.Name ~= "Shoulder" then
			return nil
		end
		return hit.Position.Y
	end

	local folder = Instance.new("Folder")
	folder.Name = "Fences"
	folder.Parent = city
	local source = template:Clone()
	source.WorldPivot = CFrame.identity
	for _, part in source:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		end
	end
	for _, post in Fences.plan() do
		breathe()
		if Fences.count >= Config.Most then
			break
		end
		local at = CFrame.new(post.x, 0, post.z) * CFrame.Angles(0, math.atan2(post.out.X, post.out.Z), 0) -- facing the road
		local y, free = bare(at.Position), true
		for _, spot in { Vector3.new(-11, 0, 0), Vector3.new(11, 0, 0), Vector3.new(0, 0, 9), Vector3.new(-11, 0, 9), Vector3.new(11, 0, 9) } do
			free = free and y ~= nil and bare(at * spot) ~= nil
		end
		if y and free and not planted(at) then
			for _, part in Workspace:GetPartBoundsInBox(at + Vector3.new(0, 4, 0), Vector3.new(Config.Section, 6, 3), overlap) do
				free = free and part.Size.Y <= 0.6
			end
			if free then
				local rail = source:Clone()
				rail:PivotTo(at + Vector3.new(0, y, 0))
				barrier(at + Vector3.new(0, y, 0), rail)
				rail.Parent = folder
				Fences.count += 1
			end
		end
	end
	source:Destroy()
end

function Fences.start()
	local city = Workspace:WaitForChild("City")
	task.spawn(Fences.build, city)
end

return Fences
