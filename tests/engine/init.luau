--[[
	A small stand-in for the Roblox engine so the real scripts can run under Lune.

	* Instances are Lua tables, but every property name and type is checked against the Roblox API
	  database bundled with Lune, so typos and wrong types fail the test like they would in Studio.
	* Time is virtual: task.wait, os.clock and RunService run on a deterministic scheduler.
	* Physics covers exactly what the game uses: unanchored vehicle chassis driven by a VectorForce and
	  a Torque under gravity, and downward raycasts against the ground.
	It is NOT Roblox: rendering, networking, streaming, collisions and replication are not simulated.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local db = roblox.getReflectionDatabase()

local Engine = {}
Engine.warnings = {}
Engine.errors = {}

-- scheduler ---------------------------------------------------------------------------------------
local clock, queue, seq = 0, {}, 0
Engine.now = function()
	return clock
end
local function report(co, err)
	local text = tostring(err) .. "\n" .. debug.traceback(co)
	table.insert(Engine.errors, text)
	if #Engine.errors <= 6 then
		print("  SCRIPT ERROR: " .. text)
	end
end
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		report(co, err)
	end
end
local function schedule(at, co, ...)
	seq += 1
	table.insert(queue, { at = at, seq = seq, co = co, args = table.pack(...) })
end
local task = {}
function task.spawn(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	resume(co, ...)
	return co
end
function task.defer(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	schedule(clock, co, ...)
	return co
end
function task.delay(t, f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	schedule(clock + (t or 0), co, ...)
	return co
end
function task.wait(t)
	local start = clock
	schedule(clock + math.max(t or 0, 1 / 60), coroutine.running())
	coroutine.yield()
	return clock - start
end
function task.cancel(co)
	for i = #queue, 1, -1 do
		if queue[i].co == co then
			table.remove(queue, i)
		end
	end
end
Engine.task = task
local function runDue()
	while true do
		local best
		for i, e in queue do
			if e.at <= clock + 1e-9 and (not best or e.at < queue[best].at or (e.at == queue[best].at and e.seq < queue[best].seq)) then
				best = i
			end
		end
		if not best then
			return
		end
		local e = table.remove(queue, best)
		resume(e.co, table.unpack(e.args, 1, e.args.n))
	end
end

-- signals -----------------------------------------------------------------------------------------
local Signal = {}
Signal.__index = Signal
local function newSignal()
	return setmetatable({ handlers = {} }, Signal)
end
function Signal:Connect(f)
	assert(type(f) == "function", "Connect needs a function")
	local h = { f = f, Connected = true }
	table.insert(self.handlers, h)
	function h.Disconnect()
		h.Connected = false
		local i = table.find(self.handlers, h)
		if i then
			table.remove(self.handlers, i)
		end
	end
	return h
end
function Signal:Once(f)
	local h
	h = self:Connect(function(...)
		h:Disconnect()
		f(...)
	end)
	return h
end
function Signal:Wait()
	local co = coroutine.running()
	self:Once(function(...)
		task.spawn(co, ...)
	end)
	return coroutine.yield()
end
function Signal:Fire(...)
	for _, h in table.clone(self.handlers) do
		task.spawn(h.f, ...)
	end
end
Engine.newSignal = newSignal

-- class metadata ----------------------------------------------------------------------------------
local chains, propCache = {}, {}
local function chain(class)
	if not chains[class] then
		local list, c = {}, class
		while c do
			local info = db:GetClass(c)
			assert(info, `unknown class {c}`)
			table.insert(list, c)
			c = info.Superclass
		end
		chains[class] = list
	end
	return chains[class]
end
local function propInfo(class, name)
	local cache = propCache[class]
	if not cache then
		cache = {}
		for _, c in chain(class) do
			for prop, info in db:GetClass(c).Properties do
				cache[prop] = cache[prop] or info
			end
		end
		propCache[class] = cache
	end
	return cache[name]
end
local function isA(class, base)
	return table.find(chain(class), base) ~= nil
end

local EVENTS = {
	Instance = { "ChildAdded", "ChildRemoved", "DescendantAdded", "DescendantRemoving", "AncestryChanged", "Changed", "Destroying", "AttributeChanged" },
	BasePart = { "Touched", "TouchEnded" },
	Players = { "PlayerAdded", "PlayerRemoving", "UserSubscriptionStatusChanged" },
	Player = { "CharacterAdded", "CharacterRemoving" },
	RunService = { "Heartbeat", "Stepped", "RenderStepped", "PreRender", "PreSimulation", "PostSimulation", "PreAnimation" },
	RemoteEvent = { "OnServerEvent", "OnClientEvent" },
	UnreliableRemoteEvent = { "OnServerEvent", "OnClientEvent" },
	ProximityPrompt = { "Triggered", "TriggerEnded", "PromptShown", "PromptHidden" },
	GuiButton = { "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up" },
	GuiObject = { "InputBegan", "InputEnded", "InputChanged", "MouseEnter", "MouseLeave", "TouchPinch" },
	UserInputService = { "InputBegan", "InputEnded", "InputChanged", "JumpRequest", "LastInputTypeChanged" },
	Humanoid = { "Died", "Seated", "StateChanged" },
	MarketplaceService = { "PromptGamePassPurchaseFinished", "PromptProductPurchaseFinished", "PromptPurchaseFinished" },
	Tween = { "Completed" },
	Sound = { "Ended" },
}
-- properties that exist at runtime but are absent from, or not readable in, the serialisation database
local RUNTIME = {
	Players = { "LocalPlayer" },
	Player = { "Character", "UserId", "DisplayName" },
	Humanoid = { "SeatPart", "Sit", "Health", "MoveDirection" },
	Seat = { "Occupant" },
	Workspace = { "CurrentCamera" },
	DataModel = { "JobId", "PlaceId", "GameId" },
	Camera = { "ViewportSize" },
	BasePart = { "AssemblyMass", "AssemblyCenterOfMass", "AssemblyLinearVelocity", "AssemblyAngularVelocity", "Position", "Orientation", "Mass" },
	UserInputService = { "TouchEnabled", "MouseEnabled", "GamepadEnabled", "KeyboardEnabled", "MouseBehavior", "PreferredInput" },
	TextLabel = { "Font" },
	TextButton = { "Font" },
	RemoteFunction = { "OnServerInvoke", "OnClientInvoke" },
	MarketplaceService = { "ProcessReceipt" },
	GuiObject = { "AbsoluteSize", "AbsolutePosition" },
	LayerCollector = { "AbsoluteSize" },
	ScrollingFrame = { "AbsoluteCanvasSize", "AbsoluteWindowSize" },
	ViewportFrame = { "CurrentCamera" },
	Part = { "Shape" },
	GuiService = { "TopbarInset" },
	PVInstance = { "WorldPivot" },
	Attachment = { "WorldPosition" },
}
local function lookup(tbl, class, name)
	for _, c in chain(class) do
		local list = tbl[c]
		if list and table.find(list, name) then
			return true
		end
	end
	return false
end

-- instances ---------------------------------------------------------------------------------------
local Methods = {}
local meta = {}
local raw = setmetatable({}, { __mode = "k" }) -- proxy -> state
Engine.raw = raw

local function typeName(v)
	return if raw[v] then "Instance" else typeof(v)
end

local scratch = {}
local function check(class, name, value)
	local info = propInfo(class, name)
	if name == "Font" then
		assert(tostring(value.EnumType) == "Enum.Font" or tostring(value.EnumType) == "Font", "Font must be an Enum.Font")
		return
	end
	if not info then
		error(`{name} is not a valid member of {class}`, 4)
	end
	local datatype = info.Datatype
	if datatype == "Ref" then
		assert(value == nil or raw[value], `{class}.{name} expects an Instance`)
		return
	end
	if info.Scriptability == "Read" or info.Scriptability == "None" then
		if not lookup(RUNTIME, class, name) then
			error(`{class}.{name} is not scriptable ({info.Scriptability})`, 4)
		end
		return
	end
	if value == nil then
		error(`{class}.{name} cannot be nil`, 4)
	end
	local s = scratch[class]
	if s == nil then
		local ok, made = pcall(roblox.Instance.new, class)
		s = ok and made or false
		scratch[class] = s
	end
	if s then
		local ok, err = pcall(function()
			s[name] = value
		end)
		if not ok then
			error(`{class}.{name} = {tostring(value)} ({typeof(value)}): {tostring(err):match("[^\n]*\n([^\n]*)") or err}`, 4)
		end
	end
end

local function make(class, name)
	local self = newproxy and nil
	self = setmetatable({}, meta)
	raw[self] = { class = class, props = { Name = name or class }, children = {}, attributes = {}, signals = {}, changed = {}, parent = nil, attrChanged = {} }
	return self
end
Engine.make = make

local CREATABLE_DENY = { Player = true, Workspace = true, DataModel = true, Humanoid = false }
local function instanceNew(class, parent)
	assert(db:GetClass(class) and not CREATABLE_DENY[class], `Unable to create an Instance of type "{class}"`)
	local i = make(class)
	if parent then
		i.Parent = parent
	end
	return i
end

local function fire(self, name, ...)
	local s = raw[self].signals[name]
	if s then
		s:Fire(...)
	end
end
Engine.fire = fire

local function setParent(self, parent)
	local st = raw[self]
	if st.destroyed and parent then
		error("The Parent property of a destroyed instance is locked", 3)
	end
	local old = st.parent
	if old == parent then
		return
	end
	if old then
		local list = raw[old].children
		table.remove(list, table.find(list, self))
		st.parent = nil
		fire(old, "ChildRemoved", self)
	end
	st.parent = parent
	if parent then
		assert(raw[parent], "Parent must be an Instance")
		table.insert(raw[parent].children, self)
		fire(parent, "ChildAdded", self)
	end
end

local function getDefault(class, name)
	for _, c in chain(class) do
		local d = db:GetClass(c).DefaultProperties
		if d[name] ~= nil then
			return d[name]
		end
	end
	return nil
end

local FALLBACK = { AssemblyLinearVelocity = Vector3.zero, AssemblyAngularVelocity = Vector3.zero, ViewportSize = nil, Health = 100, Sit = false }

meta.__index = function(self, key)
	local st = raw[self]
	if key == "Parent" then
		return st.parent
	elseif key == "ClassName" then
		return st.class
	end
	local v = st.props[key]
	if v ~= nil then
		return v
	end
	local class = st.class
	if key == "Position" and isA(class, "BasePart") then
		return self.CFrame.Position
	elseif key == "AbsolutePosition" and (isA(class, "GuiObject") or isA(class, "ScreenGui")) then
		return roblox.Vector2.new(0, 0)
	elseif key == "AbsoluteSize" and isA(class, "LayerCollector") then
		return roblox.Vector2.new(1280, 720)
	elseif (key == "AbsoluteCanvasSize" or key == "AbsoluteWindowSize") and class == "ScrollingFrame" then
		return self.AbsoluteSize
	elseif key == "AbsoluteSize" and isA(class, "GuiObject") then -- no layout here: the offsets are near enough
		return roblox.Vector2.new(self.Size.X.Offset, self.Size.Y.Offset)
	elseif key == "TextBounds" then
		return roblox.Vector2.new(#self.Text * self.TextSize * 0.55, self.TextSize)
	elseif key == "AssemblyCenterOfMass" then
		return Engine.assemblyRoot(self).CFrame.Position
	elseif key == "AssemblyMass" then
		local s = self.Size
		local cp = st.props.CustomPhysicalProperties
		return s.X * s.Y * s.Z * (if cp then cp.Density else 0.7) + (if st.extraMass then st.extraMass else 0)
	end
	for _, c in chain(class) do
		if Methods[c] and Methods[c][key] then
			return Methods[c][key]
		end
	end
	if lookup(EVENTS, class, key) then
		st.signals[key] = st.signals[key] or newSignal()
		return st.signals[key]
	end
	if propInfo(class, key) or lookup(RUNTIME, class, key) then
		local d = getDefault(class, key)
		if d ~= nil then
			return d
		end
		return FALLBACK[key]
	end
	for _, child in st.children do
		if raw[child].props.Name == key then
			return child
		end
	end
	error(`{key} is not a valid member of {class} "{self:GetFullName()}"`, 2)
end

meta.__newindex = function(self, key, value)
	local st = raw[self]
	if key == "Parent" then
		return setParent(self, value)
	end
	local class = st.class
	if key == "Position" and isA(class, "BasePart") then
		self.CFrame = CFrame.new(value) * self.CFrame.Rotation
		return
	end
	if not lookup(RUNTIME, class, key) then
		check(class, key, value)
	end
	if type(value) == "number" and value ~= value then
		error(`NaN assigned to {class}.{key}`, 2)
	end
	if typeof(value) == "Vector3" and value.X ~= value.X then
		error(`NaN vector assigned to {class}.{key}`, 2)
	end
	if key == "MouseBehavior" then
		assert(tostring(value):find("MouseBehavior"), "bad enum")
	end
	local old = st.props[key]
	st.props[key] = value
	if key == "Sit" and class == "Humanoid" and value == false then
		Engine.unseat(self)
	end
	if old ~= value and st.changed[key] then
		st.changed[key]:Fire()
	end
end
meta.__tostring = function(self)
	return raw[self].props.Name
end

local function method(class, name, f)
	Methods[class] = Methods[class] or {}
	Methods[class][name] = f
end

-- Instance methods
method("Instance", "GetChildren", function(self)
	return table.clone(raw[self].children)
end)
local function descend(self, out)
	for _, c in raw[self].children do
		table.insert(out, c)
		descend(c, out)
	end
	return out
end
method("Instance", "GetDescendants", function(self)
	return descend(self, {})
end)
method("Instance", "FindFirstChild", function(self, name, recursive)
	assert(type(name) == "string", "FindFirstChild needs a name")
	for _, c in raw[self].children do
		if raw[c].props.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in descend(self, {}) do
			if raw[c].props.Name == name then
				return c
			end
		end
	end
	return nil
end)
method("Instance", "FindFirstChildOfClass", function(self, class)
	for _, c in raw[self].children do
		if raw[c].class == class then
			return c
		end
	end
	return nil
end)
method("Instance", "FindFirstChildWhichIsA", function(self, class)
	for _, c in raw[self].children do
		if isA(raw[c].class, class) then
			return c
		end
	end
	return nil
end)
method("Instance", "FindFirstAncestorOfClass", function(self, class)
	local p = raw[self].parent
	while p and raw[p].class ~= class do
		p = raw[p].parent
	end
	return p
end)
method("Instance", "WaitForChild", function(self, name, timeout)
	local deadline = clock + (timeout or 10)
	while true do
		local c = self:FindFirstChild(name)
		if c then
			return c
		end
		if clock >= deadline then
			if not timeout then
				error(`Infinite yield possible on {self:GetFullName()}:WaitForChild("{name}")`, 2)
			end
			return nil
		end
		task.wait()
	end
end)
method("Instance", "IsA", function(self, class)
	assert(db:GetClass(class), `IsA: unknown class {class}`)
	return isA(raw[self].class, class)
end)
method("Instance", "IsDescendantOf", function(self, other)
	local p = raw[self].parent
	while p and p ~= other do
		p = raw[p].parent
	end
	return p ~= nil
end)
method("Instance", "GetFullName", function(self)
	local names, p = {}, self
	while p do
		table.insert(names, 1, raw[p].props.Name)
		p = raw[p].parent
	end
	return table.concat(names, ".")
end)
method("Instance", "GetAttribute", function(self, name)
	return raw[self].attributes[name]
end)
method("Instance", "GetAttributes", function(self)
	return table.clone(raw[self].attributes or {})
end)
method("Instance", "SetAttribute", function(self, name, value)
	local st = raw[self]
	if st.attributes[name] ~= value then
		st.attributes[name] = value
		local signal = st.changed["@" .. name]
		if signal then
			signal:Fire()
		end
	end
end)
method("Instance", "GetAttributeChangedSignal", function(self, name)
	local st = raw[self]
	st.changed["@" .. name] = st.changed["@" .. name] or newSignal()
	return st.changed["@" .. name]
end)
method("Instance", "GetPropertyChangedSignal", function(self, name)
	local st = raw[self]
	assert(propInfo(st.class, name) or lookup(RUNTIME, st.class, name), `{name} is not a property of {st.class}`)
	st.changed[name] = st.changed[name] or newSignal()
	return st.changed[name]
end)
method("Instance", "ClearAllChildren", function(self)
	for _, child in self:GetChildren() do
		child:Destroy()
	end
end)
method("Instance", "Destroy", function(self)
	for _, c in table.clone(raw[self].children) do
		c:Destroy()
	end
	if raw[self].class == "Seat" and raw[self].props.Occupant then
		Engine.unseat(raw[self].props.Occupant)
	end
	setParent(self, nil)
	raw[self].destroyed = true
end)
local function clone(self, map)
	local st = raw[self]
	local copy = make(st.class)
	map[self] = copy
	raw[copy].props = table.clone(st.props)
	raw[copy].attributes = table.clone(st.attributes)
	for _, c in st.children do
		clone(c, map).Parent = copy
	end
	return copy
end
method("Instance", "Clone", function(self)
	local map = {}
	local copy = clone(self, map)
	for old, new in map do
		for k, v in raw[new].props do
			if map[v] then
				raw[new].props[k] = map[v]
			end
		end
	end
	return copy
end)

-- models
-- Without a primary part or a saved pivot, Roblox uses the middle of the model
local function middleOf(self)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, d in descend(self, {}) do
		local cf, size = raw[d].props.CFrame, raw[d].props.Size
		if cf and size then
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local half = Vector3.new(
				math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z,
				math.abs(r.Y) * size.X + math.abs(u.Y) * size.Y + math.abs(l.Y) * size.Z,
				math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z
			) / 2
			low, high = low:Min(cf.Position - half), high:Max(cf.Position + half)
		end
	end
	return if low.X < math.huge then CFrame.new((low + high) / 2) else CFrame.new()
end
local function pivotOf(self)
	if isA(raw[self].class, "BasePart") then
		return self.CFrame * self.PivotOffset
	end
	local pp = raw[self].props.PrimaryPart
	return if pp then pp.CFrame * pp.PivotOffset else (raw[self].props.WorldPivot or middleOf(self))
end
method("PVInstance", "GetPivot", pivotOf)
method("PVInstance", "PivotTo", function(self, target)
	assert(typeof(target) == "CFrame", "PivotTo needs a CFrame")
	local delta = target * pivotOf(self):Inverse()
	raw[self].props.WorldPivot = target
	for _, d in descend(self, { self }) do
		if raw[d].props.CFrame then
			raw[d].props.CFrame = delta * raw[d].props.CFrame
		end
	end
	-- a seated character moves with its assembly
	for _, d in descend(self, {}) do
		if raw[d].class == "Seat" and raw[d].props.Occupant then
			Engine.followSeat(d)
		end
	end
end)
method("ParticleEmitter", "Emit", function(_, count)
	assert(type(count) == "number")
end)
method("Model", "ScaleTo", function(self, k)
	assert(type(k) == "number" and k > 0)
end)
method("Model", "GetScale", function()
	return 1
end)
method("BasePart", "SetNetworkOwner", function(self, player)
	assert(not self.Anchored, "Can only call Network Ownership API on a part that is unanchored")
	raw[self].owner = player
end)
method("BasePart", "ApplyImpulse", function(self, impulse)
	raw[self].props.AssemblyLinearVelocity = self.AssemblyLinearVelocity + impulse / self.AssemblyMass
end)

-- characters and seats
function Engine.followSeat(seat)
	local root = raw[raw[seat].props.Occupant].parent.PrimaryPart
	raw[root].props.CFrame = seat.CFrame * CFrame.new(0, 2.4, 0)
end
method("Seat", "Sit", function(self, humanoid)
	if raw[self].props.Occupant then
		return
	end
	local w = make("Weld", "SeatWeld")
	w.Parent = self
	raw[humanoid].props.SeatPart = self
	raw[humanoid].props.Sit = true
	raw[self].props.Occupant = humanoid
	Engine.followSeat(self)
	if raw[self].changed.Occupant then
		raw[self].changed.Occupant:Fire()
	end
end)
method("Humanoid", "SetStateEnabled", function() end)
function Engine.unseat(humanoid)
	local seat = raw[humanoid].props.SeatPart
	if seat then
		raw[humanoid].props.SeatPart = nil
		raw[humanoid].props.Sit = false
		raw[seat].props.Occupant = nil
		local w = seat:FindFirstChild("SeatWeld")
		if w then
			setParent(w, nil)
		end
		if raw[seat].changed.Occupant then
			raw[seat].changed.Occupant:Fire()
		end
	end
end
function Engine.assemblyRoot(part)
	return part
end

-- world queries: ground parts are upright boxes and discs, turned any way round
local groundBoxes, cell = {}, 120
local function cellKey(x, z)
	return math.floor(x / cell) * 10000 + math.floor(z / cell)
end
function Engine.indexGround(ground)
	for _, p in ground:GetChildren() do
		if raw[p].props.CanCollide ~= false and raw[p].class == "Part" and p.Transparency < 1 then
			local c, s = p.CFrame.Position, p.Size
			local vertical = tostring(p.Shape):find("Cylinder") ~= nil
			local hx, hy, hz = s.X / 2, s.Y / 2, s.Z / 2
			if vertical then
				hx, hy, hz = s.Y / 2, s.X / 2, s.Z / 2
			end
			local r = p.CFrame.RightVector
			local co, si = r.X, r.Z -- how far the box is turned about the vertical
			local disc = vertical and hx * hx
			if vertical then
				co, si = 1, 0
			end
			local ex, ez = math.abs(co) * hx + math.abs(si) * hz, math.abs(si) * hx + math.abs(co) * hz
			local box = { c.X - ex, c.X + ex, c.Z - ez, c.Z + ez, c.Y + hy, c.X, c.Z, co, si, hx, hz, disc, p }
			for gx = math.floor(box[1] / cell), math.floor(box[2] / cell) do
				for gz = math.floor(box[3] / cell), math.floor(box[4] / cell) do
					local k = gx * 10000 + gz
					groundBoxes[k] = groundBoxes[k] or {}
					table.insert(groundBoxes[k], box)
				end
			end
		end
	end
end
function Engine.groundY(x, z)
	local best, part = -0.45, nil -- the terrain, which is this level near every road
	for _, b in groundBoxes[cellKey(x, z)] or {} do
		if x >= b[1] and x <= b[2] and z >= b[3] and z <= b[4] and b[5] > best then
			local dx, dz = x - b[6], z - b[7]
			local inside
			if b[12] then
				inside = dx * dx + dz * dz <= b[12]
			else
				inside = math.abs(dx * b[8] + dz * b[9]) <= b[10] and math.abs(dz * b[8] - dx * b[9]) <= b[11]
			end
			if inside then
				best, part = b[5], b[13]
			end
		end
	end
	return best, part
end
method("WorldRoot", "Raycast", function(_, origin, direction, params)
	assert(typeof(origin) == "Vector3" and typeof(direction) == "Vector3", "Raycast needs vectors")
	assert(params == nil or params.isRaycastParams, "Raycast needs RaycastParams")
	if direction.Y >= -0.3 * direction.Magnitude then
		return nil
	end
	local y, part = Engine.groundY(origin.X, origin.Z)
	local t = (y - origin.Y) / direction.Y
	if t < 0 or t > 1 then
		return nil
	end
	return {
		Position = origin + direction * t,
		Normal = Vector3.yAxis,
		Distance = direction.Magnitude * t,
		Instance = part or Engine.service("Workspace").Terrain,
		Material = if part then part.Material else roblox.Enum.Material.Grass,
	}
end)
-- finds nothing, unless a test sets Engine.overlap to look for itself
method("WorldRoot", "GetPartBoundsInBox", function(_, cf, size)
	assert(typeof(cf) == "CFrame" and typeof(size) == "Vector3", "GetPartBoundsInBox needs a CFrame and a Vector3")
	return if Engine.overlap then Engine.overlap(cf, size) else {}
end)
method("Workspace", "GetServerTimeNow", function()
	return 1.8e9 + clock
end)

-- services
local services = {}
local game = make("DataModel", "Game")
raw[game].props.JobId = "test-job"
function Engine.service(name)
	if not services[name] then
		services[name] = make(name, name)
		services[name].Parent = game
	end
	return services[name]
end
method("ServiceProvider", "GetService", function(_, name)
	assert(db:GetClass(name), `{name} is not a service`)
	return Engine.service(name)
end)
Engine.closeCallbacks = {}
method("DataModel", "BindToClose", function(_, f)
	table.insert(Engine.closeCallbacks, f)
end)
method("Players", "GetPlayers", function(self)
	local out = {}
	for _, c in raw[self].children do
		table.insert(out, c)
	end
	return out
end)
method("Players", "GetPlayerByUserId", function(self, id)
	for _, c in raw[self].children do
		if c.UserId == id then
			return c
		end
	end
	return nil
end)
local keys = {}
Engine.keys = keys
method("UserInputService", "IsKeyDown", function(_, code)
	return keys[tostring(code):match("[^.]+$")] == true
end)
method("UserInputService", "IsMouseButtonPressed", function()
	return false
end)
method("UserInputService", "GetFocusedTextBox", function()
	return nil
end)
method("UserInputService", "GetGamepadState", function()
	return {}
end)
method("GuiService", "GetGuiInset", function()
	return roblox.Vector2.new(0, 36), roblox.Vector2.zero
end)
raw[Engine.service("GuiService")].props.TopbarInset = { Min = roblox.Vector2.zero, Max = roblox.Vector2.new(1280, 36) }
local coreGui = {}
Engine.coreGui = coreGui
method("StarterGui", "SetCoreGuiEnabled", function(_, kind, enabled)
	assert(type(enabled) == "boolean", "SetCoreGuiEnabled needs a boolean")
	coreGui[tostring(kind):match("[^.]+$")] = enabled
end)
method("StarterGui", "GetCoreGuiEnabled", function(_, kind)
	return coreGui[tostring(kind):match("[^.]+$")] ~= false
end)
method("DataModel", "IsLoaded", function()
	return true
end)
method("Player", "RequestStreamAroundAsync", function(_, position)
	assert(typeof(position) == "Vector3", "RequestStreamAroundAsync needs a Vector3")
	task.wait(0.1)
end)
Engine.friends = {} -- ["1:2"] = true, lower id first; Engine.friendsDown makes the request fail
method("Player", "IsFriendsWithAsync", function(self, userId)
	task.wait(0.1)
	assert(not Engine.friendsDown, "friends request failed (injected)")
	local mine = self.UserId
	return Engine.friends[`{math.min(mine, userId)}:{math.max(mine, userId)}`] == true
end)
method("SocialService", "CanSendGameInviteAsync", function()
	task.wait(0.1)
	return true
end)
method("SocialService", "PromptGameInvite", function()
	Engine.invites = (Engine.invites or 0) + 1
end)
method("Player", "GetNetworkPing", function()
	return 0.05
end)
local guids = 0
method("HttpService", "GenerateGUID", function()
	guids += 1
	return `guid-{guids}`
end)
Engine.analytics = {}
local function analytic(name, types)
	method("AnalyticsService", name, function(_, player, ...)
		assert(raw[player] and raw[player].class == "Player", `{name} needs a Player`)
		local args = { ... }
		for i, expected in types do
			assert(type(args[i]) == expected, `{name} argument {i + 1} should be a {expected}`)
		end
		table.insert(Engine.analytics, { name = name, player = player, args = args })
	end)
end
analytic("LogOnboardingFunnelStepEvent", { "number", "string" })
analytic("LogFunnelStepEvent", { "string", "string", "number", "string", "table" })
analytic("LogCustomEvent", { "string", "number", "table" })
local collisionGroups = { Default = true }
method("PhysicsService", "RegisterCollisionGroup", function(_, name)
	collisionGroups[name] = true
end)
method("PhysicsService", "CollisionGroupSetCollidable", function(_, a, b, collides)
	assert(collisionGroups[a] and collisionGroups[b], "both collision groups must be registered")
	assert(type(collides) == "boolean", "CollisionGroupSetCollidable needs a boolean")
end)
method("Model", "GetExtentsSize", function(self)
	local pivot, half = pivotOf(self), Vector3.zero
	for _, part in self:GetDescendants() do
		if part:IsA("BasePart") then
			local p, s = pivot:PointToObjectSpace(part.Position), part.Size / 2
			half = Vector3.new(math.max(half.X, math.abs(p.X) + s.X), math.max(half.Y, math.abs(p.Y) + s.Y), math.max(half.Z, math.abs(p.Z) + s.Z))
		end
	end
	return half * 2
end)
method("Model", "GetBoundingBox", function(self)
	local pivot, low, high = pivotOf(self), Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in self:GetDescendants() do
		if part:IsA("BasePart") then
			local p, s = pivot:PointToObjectSpace(part.Position), part.Size / 2
			low = Vector3.new(math.min(low.X, p.X - s.X), math.min(low.Y, p.Y - s.Y), math.min(low.Z, p.Z - s.Z))
			high = Vector3.new(math.max(high.X, p.X + s.X), math.max(high.Y, p.Y + s.Y), math.max(high.Z, p.Z + s.Z))
		end
	end
	return pivot * CFrame.new((low + high) / 2), high - low
end)
method("RunService", "BindToRenderStep", function(_, _name, priority, f)
	assert(type(priority) == "number")
	Engine.service("RunService").RenderStepped:Connect(f)
end)
method("RunService", "IsStudio", function()
	return Engine.studio == true
end)
method("Sound", "Play", function(self)
	Engine.played = Engine.played or {}
	Engine.played[self.Name] = (Engine.played[self.Name] or 0) + 1
end)
method("Sound", "Stop", function() end)
method("RemoteEvent", "FireClient", function(self, player, ...)
	assert(raw[player].class == "Player")
	local args = table.pack(...)
	Engine.checkPayload(args, self.Name)
	if player == services.Players.LocalPlayer then
		task.defer(function()
			self.OnClientEvent:Fire(table.unpack(args, 1, args.n))
		end)
	end
	if Engine.onClientEvent then
		Engine.onClientEvent(player, ...)
	end
end)
method("RemoteEvent", "FireServer", function(self, ...)
	local args = table.pack(...)
	Engine.checkPayload(args, self.Name)
	task.defer(function()
		self.OnServerEvent:Fire(services.Players.LocalPlayer, table.unpack(args, 1, args.n))
	end)
end)
for _, class in { "RemoteEvent", "UnreliableRemoteEvent" } do
	method(class, "FireAllClients", function(self, ...)
		Engine.checkPayload(table.pack(...), self.Name)
		self.OnClientEvent:Fire(...)
	end)
end
-- remotes silently mangle mixed or sparse tables; treat that as a bug
function Engine.checkPayload(value, path)
	if type(value) == "table" and not raw[value] then
		local numeric, other, max = 0, 0, 0
		for k in value do
			if type(k) == "number" then
				numeric += 1
				max = math.max(max, k)
			elseif k ~= "n" then
				other += 1
			end
		end
		assert(numeric == 0 or other == 0, `mixed table sent over a remote at {path}`)
		if value.n == nil then
			assert(max == numeric, `sparse array sent over a remote at {path}`)
		end
		for k, v in value do
			Engine.checkPayload(v, `{path}.{tostring(k)}`)
		end
	else
		assert(type(value) ~= "function" and type(value) ~= "thread", `cannot send a {type(value)} at {path}`)
	end
end
local function deep(v)
	if type(v) == "table" and not raw[v] then
		local o = {}
		for k, x in v do
			o[k] = deep(x)
		end
		return o
	end
	return v
end
method("RemoteFunction", "InvokeServer", function(self, ...)
	local handler = raw[self].props.OnServerInvoke
	assert(handler, `{self.Name} has no server handler`)
	task.wait(0.05) -- latency
	return handler(services.Players.LocalPlayer, ...)
end)
Engine.owned = {}
method("MarketplaceService", "UserOwnsGamePassAsync", function(_, userId, id)
	task.wait(0.1)
	if Engine.passFailures > 0 then
		Engine.passFailures -= 1
		error("HTTP 429 (injected)")
	end
	return (Engine.owned[`{userId}:{id}`] or false) ~= false
end)
-- Engine.owned: true = bought, "trial" = a free trial. Engine.passFailures makes the next questions fail.
Engine.passFailures = 0
method("MarketplaceService", "GetPassOwnershipAsync", function(_, player, id)
	task.wait(0.1)
	if Engine.passFailures > 0 then
		Engine.passFailures -= 1
		error("HTTP 429 (injected)")
	end
	local has = Engine.owned[`{player.UserId}:{id}`]
	return { Owned = has == true, Active = has ~= nil and has ~= false }
end)
Engine.subscribed = {}
method("MarketplaceService", "GetUserSubscriptionStatusAsync", function(_, player, id)
	task.wait(0.1)
	assert(type(id) == "string", "subscription ids are text")
	return { IsSubscribed = Engine.subscribed[player.UserId] == true, IsRenewing = true }
end)
method("MarketplaceService", "GetSubscriptionProductInfoAsync", function()
	task.wait(0.1)
	return { DisplayPrice = "R$ 249" }
end)
method("MarketplaceService", "PromptSubscriptionPurchase", function() end)
method("MarketplaceService", "PromptVIPServerPurchase", function() end)
method("TextService", "FilterStringAsync", function(_, words, userId)
	task.wait(0.1)
	assert(type(words) == "string" and type(userId) == "number", "FilterStringAsync(text, userId)")
	if Engine.filterDown then
		error("filter is down (injected)")
	end
	return {
		GetNonChatStringForBroadcastAsync = function()
			return if words:find("RUDE") then "####" else words
		end,
	}
end)
method("MarketplaceService", "GetProductInfo", function()
	task.wait(0.1)
	return { PriceInRobux = 42 }
end)
Engine.prompted = {} -- product and pass ids the player was asked to pay for
method("MarketplaceService", "PromptProductPurchase", function(_, _, id)
	table.insert(Engine.prompted, id)
end)
method("MarketplaceService", "PromptGamePassPurchase", function(_, _, id)
	table.insert(Engine.prompted, id)
end)
method("TweenService", "Create", function(_, object, info, goal)
	assert(info and info.Time, "Create needs a TweenInfo")
	for k, v in goal do
		check(raw[object].class, k, v)
	end
	local tween = make("Tween")
	raw[tween].run = function()
		task.delay(info.Time, function()
			if not raw[object].destroyed and not raw[tween].cancelled then
				for k, v in goal do
					object[k] = v
				end
			end
		end)
	end
	return tween
end)
method("TweenBase", "Play", function(self)
	raw[self].run()
end)
method("TweenBase", "Cancel", function(self)
	raw[self].cancelled = true
end)

-- DataStores: JSON-like deep copies, failure injection
Engine.stores = {}
Engine.storeFailures = 0
method("DataStoreService", "GetDataStore", function(_, name)
	Engine.stores[name] = Engine.stores[name] or {}
	local data = Engine.stores[name]
	local store = {}
	function store:UpdateAsync(key, f)
		task.wait(0.05)
		if Engine.storeFailures > 0 then
			Engine.storeFailures -= 1
			error("DataStore request failed (injected)")
		end
		local result, userIds = f(deep(data[key]))
		if result ~= nil then
			Engine.checkPayload(result, "DataStore")
			assert(type(userIds) == "table" and tostring(userIds[1]) == key:match("%d+$"), `{key} is saved without its UserId`)
			data[key] = deep(result)
		end
		return result
	end
	return store
end)

-- script environments -----------------------------------------------------------------------------
local RandomClass = {}
RandomClass.__index = RandomClass
local rngSeed = tonumber(require("@lune/process").env.SEED) or 7
local function newRandom(seed)
	if not seed then
		rngSeed += 1
		seed = rngSeed
	end
	return setmetatable({ s = (seed * 48271 + 11) % 2147483647 }, RandomClass)
end
function RandomClass:NextNumber(a, b)
	self.s = (self.s * 48271) % 2147483647
	local u = self.s / 2147483647
	return if a then a + (b - a) * u else u
end
function RandomClass:NextInteger(a, b)
	assert(a % 1 == 0 and b % 1 == 0 and a <= b, "NextInteger needs an integer range")
	return a + math.floor(self:NextNumber() * (b - a + 1))
end
function RandomClass:Shuffle(list)
	for i = #list, 2, -1 do
		local j = self:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end
Engine.Random = newRandom

function Engine.environment(cache)
	local env
	local function requireModule(module)
		assert(raw[module] and raw[module].class == "ModuleScript", `require needs a ModuleScript, got {tostring(module)}`)
		local entry = cache[module]
		if entry == "loading" then
			error(`cyclic require of {module:GetFullName()}`)
		end
		if not entry then
			cache[module] = "loading"
			entry = { Engine.load(module, env)() }
			cache[module] = entry
		end
		return entry[1]
	end
	env = {
		game = game,
		workspace = Engine.service("Workspace"),
		Instance = { new = instanceNew },
		Enum = roblox.Enum,
		task = task,
		require = requireModule,
		Random = { new = newRandom },
		TweenInfo = {
			new = function(t, style, dir)
				return { Time = t or 1, EasingStyle = style, EasingDirection = dir }
			end,
		},
		OverlapParams = {
			new = function()
				return { FilterType = nil, FilterDescendantsInstances = {} }
			end,
		},
		RaycastParams = {
			new = function()
				return { isRaycastParams = true, FilterType = nil, FilterDescendantsInstances = {} }
			end,
		},
		os = {
			date = os.date,
			clock = Engine.now,
			time = function()
				return math.floor(1.8e9 + clock) + (Engine.dayOffset or 0) * 86400
			end,
		},
		typeof = typeName,
		warn = function(...)
			local parts = {}
			for _, v in { ... } do
				table.insert(parts, tostring(v))
			end
			table.insert(Engine.warnings, table.concat(parts, " "))
		end,
	}
	for _, k in
		{
			"Vector3",
			"Vector2",
			"CFrame",
			"Color3",
			"UDim",
			"UDim2",
			"Font",
			"NumberRange",
			"NumberSequence",
			"ColorSequence",
			"ColorSequenceKeypoint",
			"NumberSequenceKeypoint",
			"PhysicalProperties",
			"Rect",
			"BrickColor",
			"Content",
		}
	do
		env[k] = (roblox :: any)[k]
	end
	return env
end
function Engine.load(scriptInstance, env)
	local own = table.clone(env) -- Lune copies plain entries only, so no metatable here
	own.script = scriptInstance
	local bytecode = luau.compile(raw[scriptInstance].props.Source, { optimizationLevel = 1, debugLevel = 2 })
	return luau.load(bytecode, { debugName = scriptInstance:GetFullName(), environment = own })
end

-- place loading -----------------------------------------------------------------------------------
local SKIP = { UniqueId = true, HistoryId = true, SourceAssetId = true }
local readable: { [string]: { string } } = {}
local function read(source, name)
	return source[name]
end
local function import(source, parent)
	local class = source.ClassName
	local inst = if parent == game then (services[class] or make(class, class)) else make(class)
	if parent == game then
		services[class] = inst
	end
	local st = raw[inst]
	st.props.Name = source.Name
	local names = readable[class]
	if not names then -- a place file stores the same properties for everything of one class, so ask only once
		names = {}
		for name, info in propInfo(class, "Name") and propCache[class] or {} do
			if not SKIP[name] and info.Datatype ~= "Ref" and pcall(read, source, name) then
				table.insert(names, name)
			end
		end
		readable[class] = names
	end
	for _, name in names do
		if st.props[name] == nil then
			st.props[name] = source[name]
		end
	end
	for k, v in source:GetAttributes() do
		st.attributes[k] = v
	end
	st.parent = parent
	table.insert(raw[parent].children, inst)
	for _, child in source:GetChildren() do
		import(child, inst)
	end
	if class == "Model" then
		local ok, pp = pcall(function()
			return source.PrimaryPart
		end)
		if ok and pp then
			st.props.PrimaryPart = inst:FindFirstChild(pp.Name)
		end
	end
	return inst
end
function Engine.loadPlace(path, fullCity)
	local place = roblox.deserializePlace(fs.readFile(path))
	for _, service in place:GetChildren() do
		if service.ClassName == "Workspace" and not fullCity then
			for _, group in service:FindFirstChild("City"):GetChildren() do
				if group.Name ~= "Ground" and group.Name ~= "Plants" and group.ClassName ~= "SpawnLocation" then
					group:Destroy() -- scenery is irrelevant to the simulation and slow to import
				end
			end
		end
		import(service, game)
	end
	Engine.indexGround(Engine.service("Workspace").City.Ground)
	local camera = make("Camera", "Camera")
	raw[camera].props.ViewportSize = roblox.Vector2.new(1280, 720)
	raw[camera].props.CFrame = CFrame.new()
	camera.Parent = Engine.service("Workspace")
	Engine.service("Workspace").CurrentCamera = camera
end

-- players -----------------------------------------------------------------------------------------
function Engine.addPlayer(name, userId, isLocal)
	local p = make("Player", name)
	raw[p].props.UserId, raw[p].props.DisplayName = userId, name
	make("PlayerGui", "PlayerGui").Parent = p
	local ps = make("PlayerScripts", "PlayerScripts")
	ps.Parent = p
	local pm = make("ModuleScript", "PlayerModule")
	raw[pm].props.Source =
		"local C = { enabled = true } function C:Enable() self.enabled = true end function C:Disable() self.enabled = false end return { GetControls = function() return C end }"
	pm.Parent = ps
	if isLocal then
		raw[Engine.service("Players")].props.LocalPlayer = p
	end
	p.Parent = Engine.service("Players")
	return p
end
function Engine.spawnCharacter(player, x, z)
	local c = make("Model", player.Name)
	local root = make("Part", "HumanoidRootPart")
	root.Size = Vector3.new(2, 2, 1)
	raw[root].props.CFrame = CFrame.new(x, 3.5, z)
	root.Parent = c
	c.PrimaryPart = root
	make("Humanoid", "Humanoid").Parent = c
	c.Parent = Engine.service("Workspace")
	raw[player].props.Character = c
	fire(player, "CharacterAdded", c)
	return c
end

-- stepping ----------------------------------------------------------------------------------------
local function integrate(chassis, dt)
	local st = raw[chassis].props
	local drive, turn = chassis:FindFirstChild("Drive"), chassis:FindFirstChild("Turn")
	local m = chassis.AssemblyMass
	local s = chassis.Size
	local I = Vector3.new(s.Y ^ 2 + s.Z ^ 2, s.X ^ 2 + s.Z ^ 2, s.X ^ 2 + s.Y ^ 2) * (m / 12)
	local v, w, cf = chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity, chassis.CFrame
	local n = 4
	local h = dt / n
	for _ = 1, n do
		v += (drive.Force / m + Vector3.new(0, -196.2, 0)) * h
		local tl = cf:VectorToObjectSpace(turn.Torque)
		local wl = cf:VectorToObjectSpace(w)
		wl += Vector3.new(tl.X / I.X, tl.Y / I.Y, tl.Z / I.Z) * h
		w = cf:VectorToWorldSpace(wl)
		local pos = cf.Position + v * h
		local angle = w.Magnitude * h
		local rotation = cf.Rotation
		if angle > 1e-9 then
			rotation = CFrame.fromAxisAngle(w.Unit, angle) * rotation
		end
		cf = rotation + pos
		-- hull resting on the ground
		local floor = Engine.groundY(cf.X, cf.Z) + s.Y / 2
		if cf.Y < floor then
			cf = cf + Vector3.new(0, floor - cf.Y, 0)
			v = Vector3.new(v.X * 0.98, math.max(0, v.Y), v.Z * 0.98)
		end
	end
	st.CFrame, st.AssemblyLinearVelocity, st.AssemblyAngularVelocity = cf, v, w
end

function Engine.step(dt)
	clock += dt
	local rs = Engine.service("RunService")
	runDue()
	fire(rs, "RenderStepped", dt)
	fire(rs, "PreRender", dt)
	fire(rs, "PreSimulation", dt)
	local folder = Engine.service("Workspace"):FindFirstChild("Vehicles")
	if folder then
		for _, model in raw[folder].children do
			local chassis = model:FindFirstChild("Chassis")
			if chassis and not chassis.Anchored then
				local before = chassis.CFrame
				integrate(chassis, dt)
				local seat = model:FindFirstChild("Seat")
				if seat and raw[seat].props.Occupant then
					raw[seat].props.CFrame = chassis.CFrame * before:Inverse() * seat.CFrame
					Engine.followSeat(seat)
				end
			end
		end
	end
	fire(rs, "Heartbeat", dt)
	runDue()
end
function Engine.run(seconds, dt)
	dt = dt or 1 / 60
	for _ = 1, math.ceil(seconds / dt) do
		Engine.step(dt)
	end
end
-- jump ahead without physics (reward timers, cooldowns)
function Engine.skip(seconds)
	local stop = clock + seconds
	while clock < stop do
		clock = math.min(stop, clock + 1)
		runDue()
	end
end

Engine.game = game
Engine.roblox = roblox
return Engine
