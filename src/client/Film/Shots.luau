--!strict
--[[
	The camera work of film mode. Each shot places the camera for one moment. Most ride along with our car or a raider;
	the roadside ones pick a spot on the pavement when they start and turn to follow the car.

	Offsets are right, up and forwards of a car, from the road under it. View 2 is the same idea from the other side.
]]
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RoadNetwork = require(Shared.RoadNetwork)
local Route = require(script.Parent.Route)

export type Scene = {
	car: CFrame, -- on the road under our car, facing the way it points, smoothed
	travel: CFrame, -- the same, facing the way it moves
	speed: number,
	raiders: { [string]: CFrame }, -- on the road under them
	path: Route.Path,
	s: number, -- how far along the path our car is
	u: number, -- how far into this shot, 0 to 1
	t: number, -- seconds into this shot
	view: number,
	memory: { [string]: any }, -- kept for the length of the shot
}

local Shots = {}
local ROOF = 8.5 -- studs over the road, clear of the tallest raider
local CLOSE = 75 -- studs: a raider further off than this is not worth filming

local function off(cf: CFrame, right: number, up: number, ahead: number): Vector3
	return cf * Vector3.new(right, up, -ahead)
end

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function mix(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local params: RaycastParams? = nil
local function rays(): RaycastParams
	local made = params
	if not made then
		local new = RaycastParams.new()
		new.FilterType = Enum.RaycastFilterType.Include
		new.FilterDescendantsInstances = { Workspace:WaitForChild("City"), Workspace.Terrain }
		new.IgnoreWater = true
		params, made = new, new
	end
	return made :: RaycastParams
end

-- Lamp posts and signs go by too fast to matter; a wall, a roof or a hill does not
local function solid(from: Vector3, to: Vector3): RaycastResult?
	local hit = Workspace:Raycast(from, to - from, rays())
	if hit and hit.Instance:IsA("BasePart") then
		local s = (hit.Instance :: BasePart).Size
		if s.X + s.Y + s.Z - math.min(s.X, s.Y, s.Z) - math.max(s.X, s.Y, s.Z) < 2.5 then
			return nil
		end
	end
	return hit
end

-- Brings the camera in front of whatever stands between it and what it films
local function clear(subject: Vector3, eye: Vector3): Vector3
	local hit = solid(subject, eye)
	if not hit then
		return eye
	end
	local way = eye - subject
	return subject + way.Unit * math.max(hit.Distance - 1.2, math.min(way.Magnitude, 5))
end

-- The raider nearest to beside us; whoever a shot starts with, it stays with
local function pick(scene: Scene): CFrame?
	local memory = scene.memory
	if memory.raider == nil then
		local best = math.huge
		memory.raider = false
		for id, cf in scene.raiders do
			local at = scene.car:PointToObjectSpace(cf.Position)
			local score = math.abs(at.Z) + at.Magnitude * 0.2
			if at.Magnitude < CLOSE and score < best then
				best, memory.raider = score, id
				memory.side = if at.X > 0 then 1 else -1
			end
		end
	end
	return scene.raiders[memory.raider]
end

type Shot = (Scene) -> (Vector3, Vector3, number) -- where from, what at, field of view
local list: { [string]: Shot } = {}

function list.HighStreet(scene)
	local u = ease(scene.u)
	return off(scene.car, mix(-15, -9, u), mix(40, 21, u), mix(-46, -30, u)), off(scene.car, 0, 1, mix(34, 22, u)), 62
end

function list.Wheel(scene)
	local u = ease(scene.u)
	return off(scene.car, mix(-6.6, -5.4, u), mix(1.5, 1.1, u), mix(-4.5, -1.5, u)), off(scene.car, -1.2, 1.7, 13), 68
end

function list.LookBack(scene)
	local u = ease(scene.u)
	return off(scene.car, mix(6.5, 4, u), mix(6.4, 5, u), mix(19, 14.5, u)), off(scene.car, -0.6, 2, -26), 52
end

function list.LowFront(scene)
	local u = scene.u
	if scene.view == 2 then
		return off(scene.car, mix(9, 5.5, u), mix(6.5, 5, u), mix(18, 15, u)), off(scene.car, 0, 1.6, -9), 58
	end
	return off(scene.car, mix(-5.5, -1.5, u), 1.4, mix(16, 13.5, u)), off(scene.car, 0.4, 2.8, -8), 62
end

function list.Alongside(scene)
	local u = scene.u
	local raider = pick(scene)
	if not raider then -- nobody to film: our own car from the side
		local side = if scene.view == 2 then 1 else -1
		return off(scene.car, side * 13, 3, mix(-6, 5, u)), off(scene.car, 0, 1.8, 1), 56
	end
	local side = scene.memory.side
	-- in line with our car and beside it, so that the two never swing about in the picture
	local base = scene.car.Rotation + raider.Position
	if scene.view == 2 then
		return off(base, side * 2.5, mix(10, 8.6, u), mix(-17, -13, u)), off(scene.car, 0, 1.2, 4), 58
	end
	return off(base, side * 9.5, 2.6, mix(6, 1, u)), off(scene.car, 0, 2, mix(-6, -1, u)):Lerp(raider.Position + Vector3.new(0, 2, 0), 0.45), 64
end

-- A spot on the pavement a little way down the road, with a free view of it. Rather on the right: a raider comes past
-- on the left, right under the camera's nose
local function roadside(scene: Scene): Vector3
	local lead = math.max(scene.speed, 40) * (if scene.view == 2 then 0.75 else 0.8)
	local up = if scene.view == 2 then 6 else 3.6
	local best, least = nil :: Vector3?, math.huge
	for _, extra in { 0, 5, -5, 10, -10, 16, -16, 24 } do
		for _, side in { 1, -1 } do
			local p, way = Route.at(scene.path, scene.s + lead + extra)
			local road = RoadNetwork.snap(p.X, p.Z)
			local out = Vector3.new(-way.Z, 0, way.X) * side
			local eye = Vector3.new(road.x, p.Y + up, road.z) + out * (road.half + (if side == 1 then 1.5 else 4))
			local cost = math.abs(extra) * 0.05 + (if side == 1 then 0 else 4)
			for _, ahead in { -45, -30, -20, -10, 0, 10, 25, 50 } do
				local q = Route.at(scene.path, scene.s + lead + extra + ahead) + Vector3.new(0, 2.5, 0)
				if solid(eye, q) or solid(q, eye) then
					cost += 20
				elseif Workspace:Raycast(eye, q - eye, rays()) then -- a lamp post
					cost += 1
				end
			end
			for _, turn in { 0, 90, 180, 270 } do -- nothing thin right beside the lens either
				if Workspace:Raycast(eye, CFrame.Angles(0, math.rad(turn), 0).LookVector * 3, rays()) then
					cost += 2
				end
			end
			if cost < least then
				best, least = eye, cost
			end
		end
	end
	return best :: Vector3
end

function list.Roadside(scene)
	local eye = scene.memory.eye
	if not eye then
		eye = roadside(scene)
		scene.memory.eye = eye
	end
	local far = (scene.car.Position - eye).Magnitude
	return eye, off(scene.car, 0, 1.8, 2), math.clamp(math.deg(2 * math.atan(17 / math.max(far, 1))), 34, 72)
end

function list.Drift(scene)
	local u = scene.u
	if scene.view == 2 then
		return off(scene.travel, mix(-13, -10, u), mix(2.2, 3.4, u), mix(9, 3, u)), off(scene.car, 0, 1.6, -1), 60
	end
	-- from the right: the raiders come through on the left
	return off(scene.travel, mix(7, 9.5, u), mix(2.4, 3.6, u), mix(-13, -9, u)), off(scene.car, 0, 1.7, 2), 62
end

-- Climbs behind the car and comes to rest, looking down the road over the town
function list.Rise(scene)
	local memory = scene.memory
	if not memory.from then
		memory.from = scene.travel
	end
	local u = 1 - (1 - math.clamp(scene.t / 2.1, 0, 1)) ^ 3
	local base = memory.from
	local eye = off(base, mix(5, 13, u), mix(4, 50, u), mix(-15, 14, u))
	-- it lets go of the car and settles on the road ahead
	local far = off(base, 4, 26, 220)
	return eye, off(scene.car, 0, 2, 6):Lerp(far, math.clamp(ease(scene.t / 2.1), 0, 1)), mix(62, 58, u)
end

-- Lifts the camera over the roof of a raider's car that would drive through it
local function over(eye: Vector3, raiders: { [string]: CFrame }): Vector3
	local lift = 0
	for _, cf in raiders do
		local at = cf:PointToObjectSpace(eye)
		-- 1 inside the car, easing to 0 a few studs clear of it
		local near = math.min(math.clamp((7 - math.abs(at.X)) / 2, 0, 1), math.clamp((16 - math.abs(at.Z)) / 6, 0, 1))
		lift = math.max(lift, (ROOF - at.Y) * ease(near))
	end
	return eye + Vector3.new(0, lift, 0)
end

function Shots.frame(name: string, scene: Scene): (CFrame, number)
	local eye, at, fov = list[name](scene)
	if name ~= "Roadside" then
		eye = clear(if name == "Rise" then scene.memory.from.Position + Vector3.new(0, 4, 0) else scene.car.Position + Vector3.new(0, 3, 0), eye)
		if name ~= "Wheel" and name ~= "Alongside" then -- those two are meant to be that close
			eye = over(eye, scene.raiders)
		end
	end
	return CFrame.lookAt(eye, at), fov
end

Shots.list = list
return Shots
