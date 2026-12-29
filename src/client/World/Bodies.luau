--!strict
--[[
	Gives cars that nobody drives (traffic and parked ones) a real physical body while the player is close, so
	hitting one is an ordinary Roblox collision: both cars have weight, it is shoved the way it was hit, rubs to a
	halt on its tyres, bounces off walls and always stays on top of the ground.

	The body is an invisible box on four round skids that exists only on this client. Skids, because a flat box
	stops dead against a kerb as if it were a wall. Until it is hit it is carried along with the
	car; when its speed stops matching what it was told, something has run into it and it is let go.
]]
local Workspace = game:GetService("Workspace")

local VehicleGeometry = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").VehicleGeometry)

local Bodies = {}

local SKID = PhysicalProperties.new(0.7, 0.32, 0.12, 1, 1) -- about 60% of the weight of the player's car
local SKID_SIZE = 3 -- balls this big ride up a 0.6 stud kerb
local LIFT = 0.95 -- how far the box itself is off the road
local KNOCK = 5 -- studs per second it must be thrown off its course to count as a hit

export type Body = {
	hull: BasePart,
	offset: CFrame, -- from the hull to the model's pivot
	told: Vector3, -- the velocity it was last given
	free: boolean,
	freeAt: number,
}

local folder: Folder?
local function home(): Folder
	local made = folder
	if not made then
		made = Instance.new("Folder")
		made.Name = "Bodies"
		made.Parent = Workspace
		folder = made
	end
	return made :: Folder
end

function Bodies.create(id: string): Body
	local g = VehicleGeometry[id]
	local top, bottom = math.min(g.bodyTop, g.clearance + 3.4), LIFT
	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Transparency = 1
	hull.Size = Vector3.new(g.width - 0.2, top - bottom, g.length - 0.4)
	hull.CustomPhysicalProperties = SKID
	hull.CanTouch, hull.CanQuery, hull.CastShadow = false, false, false
	hull.Anchored = false
	for _, side in { -1, 1 } do
		for _, stop in { -1, 1 } do
			local skid = Instance.new("Part")
			skid.Name, skid.Shape = "Skid", Enum.PartType.Ball
			skid.Size = Vector3.one * SKID_SIZE
			skid.Transparency, skid.Massless = 1, true
			skid.CustomPhysicalProperties = SKID
			skid.CanTouch, skid.CanQuery, skid.CastShadow = false, false, false
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = hull, skid
			weld.C0 = CFrame.new(side * (hull.Size.X - SKID_SIZE) / 2, 0.02 + SKID_SIZE / 2 - (top + bottom) / 2, stop * (hull.Size.Z - SKID_SIZE) / 2)
			weld.Parent, skid.Parent = skid, hull
		end
	end
	return {
		hull = hull,
		offset = CFrame.new(0, (top + bottom) / 2, (g.front + g.back) / 2):Inverse(),
		told = Vector3.zero,
		free = false,
		freeAt = 0,
	}
end

-- How far apart two boxes are, seen from above and measured along the first one's sides. Less than 0: in each other
function Bodies.gap(a: CFrame, sizeA: Vector3, b: CFrame, sizeB: Vector3): number
	local at = a:PointToObjectSpace(b.Position)
	local turned = math.abs(a.LookVector:Dot(b.LookVector))
	local across = math.sqrt(math.max(0, 1 - turned * turned))
	local long = (sizeA.Z + sizeB.Z * turned + sizeB.X * across) / 2
	local wide = (sizeA.X + sizeB.X * turned + sizeB.Z * across) / 2
	return math.max(math.abs(at.Z) - long, math.abs(at.X) - wide)
end

-- Carries the body along with its car. Returns true when it has just been hit.
function Bodies.carry(body: Body, pivot: CFrame, velocity: Vector3): boolean
	local hull = body.hull
	if hull.Parent then
		local v = hull.AssemblyLinearVelocity
		if (Vector3.new(v.X, 0, v.Z) - body.told).Magnitude > KNOCK then
			body.free, body.freeAt = true, os.clock()
			return true
		end
	else
		hull.Parent = home()
	end
	hull.CFrame = pivot * body.offset:Inverse()
	hull.AssemblyLinearVelocity = velocity
	hull.AssemblyAngularVelocity = Vector3.zero
	body.told = Vector3.new(velocity.X, 0, velocity.Z)
	return false
end

-- Where the car stands now that the body is loose. Tyres hold the road sideways better than a box would.
function Bodies.pose(body: Body, dt: number): CFrame
	local hull = body.hull
	local spin = hull.AssemblyAngularVelocity
	hull.AssemblyAngularVelocity = spin * math.exp(-1.1 * dt)
	return hull.CFrame * body.offset
end

function Bodies.resting(body: Body): boolean
	return body.hull.AssemblyLinearVelocity.Magnitude < 1.5 and body.hull.AssemblyAngularVelocity.Magnitude < 0.4
end

-- Out of the world until it is needed again
function Bodies.store(body: Body)
	body.free = false
	body.hull.Parent = nil
end

return Bodies
