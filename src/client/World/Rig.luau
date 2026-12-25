--!strict
--[[
	Joins a car that is only drawn here (traffic, racers) into one piece, so that moving one part moves all of it. That
	costs less than half of moving some sixteen parts one by one, for us and for the engine. Each wheel keeps a joint
	of its own to turn on, as on the cars people drive (VehicleService).
]]
export type Wheel = { joint: Weld, rest: CFrame, front: boolean } -- rest: its middle, from the model's pivot
export type Rig = { root: BasePart, offset: CFrame, wheels: { Wheel } } -- offset: of the root, from the model's pivot

local Rig = {}

local function hold(to: BasePart, part: BasePart): Weld
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = to, part
	weld.C0 = to.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
	return weld
end

-- For a model that is not in the world yet. Its parts are left in the way of nothing.
function Rig.join(model: Model): Rig
	local pivot, folder = model:GetPivot(), model:FindFirstChild("Wheels")
	local body, root = {}, model:FindFirstChild("Chassis") :: BasePart?
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch = false, false, false, false
			if not (folder and item:IsDescendantOf(folder)) then
				root = root or item
				table.insert(body, item)
			end
		end
	end
	local frame = assert(root, "a car without a body")
	frame.Anchored = true
	for _, part in body do
		if part ~= frame then
			hold(frame, part)
		end
	end
	local wheels: { Wheel }, middle = {}, 0
	for _, wheel in if folder then folder:GetChildren() else {} do
		local tyre = wheel:FindFirstChild("Tyre")
		local turns = tyre ~= nil and tyre:IsA("BasePart")
		local hub = if turns then tyre :: BasePart elseif wheel:IsA("BasePart") then wheel else wheel:FindFirstChildWhichIsA("BasePart", true)
		if not hub then
			continue
		end
		for _, part in wheel:GetDescendants() do
			if part:IsA("BasePart") and part ~= hub then
				hold(hub, part)
			end
		end
		local joint = hold(frame, hub)
		if turns then
			local rest = CFrame.new(pivot:PointToObjectSpace(hub.Position))
			joint.C0 = frame.CFrame:ToObjectSpace(pivot * rest)
			joint.C1 = hub.CFrame:ToObjectSpace(pivot * rest)
			table.insert(wheels, { joint = joint, rest = rest, front = false })
			middle += rest.Z
		end
	end
	for _, wheel in wheels do
		wheel.front = wheel.rest.Z < middle / #wheels
	end
	return { root = frame, offset = pivot:ToObjectSpace(frame.CFrame), wheels = wheels }
end

-- Puts the car's pivot at `pose`. The wheels stay as they were unless `spin` says how far they have rolled; `steer` turns the
-- front ones, and `lean` tips the body over them. All in radians.
function Rig.move(rig: Rig, pose: CFrame, spin: number?, steer: number?, lean: CFrame?)
	local at = if lean then lean * rig.offset else rig.offset
	rig.root.CFrame = pose * at
	if spin then
		local back, rolled = at:Inverse(), CFrame.Angles(-spin, 0, 0)
		for _, wheel in rig.wheels do
			local turned = if wheel.front and steer then CFrame.Angles(0, -steer, 0) * rolled else rolled
			wheel.joint.C0 = back * wheel.rest * turned
		end
	end
end

return Rig
