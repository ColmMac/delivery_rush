--!strict
--[[
	Teaches the game while it is being played: one short prompt at the bottom of the screen, a ring and an arrow
	on the button to press, and a cheer when it has been done. What to say is decided in shared/TutorialConfig.
	Nothing here ever stops the player from doing something else instead.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GoalConfig = require(Shared.GoalConfig)
local TutorialConfig = require(Shared.TutorialConfig)
local VehicleStats = require(Shared.VehicleStats)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Net = require(script.Parent.Parent.Net)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Store = require(script.Parent.Parent.Store)
local Icons = require(script.Parent.Icons)
local DailyRewards = require(script.Parent.DailyRewards)
local Garage = require(script.Parent.Garage)
local Kit = require(script.Parent.Kit)
local Phone = require(script.Parent.Phone)
local Prompts = require(script.Parent.Prompts)
local Results = require(script.Parent.Results)
local C = Kit.Color

local Coach = {}
Coach.step = nil :: TutorialConfig.Step? -- read by the tests

local HOLD = 1.4 -- seconds a prompt stays up at least, so it can be read
local OUTSIDE = 4 -- seconds out of the car before saying how to get back; joining and respawning take a moment
local READ = 3 -- seconds with the daily goals open before they count as seen
local STUCK = 7 -- seconds of going nowhere before offering a way out
local learned: { [string]: boolean } = {}
local practice: { [string]: number } = {} -- seconds spent doing each skill
local NEEDED: { [string]: number } = { drive = 0.8, steer = 0.4, nitro = 0.4, drift = 0.01 }

-- Where the things the prompts point at live on the screen
local GARAGE = { Home = "Garage", Cars = "Showroom", Performance = "Parts", Looks = "Style", Body = "Style" }
local PLACES: { [string]: { string } } = {
	Garage = { "Menu", "Garage" },
	Rewards = { "Menu", "Rewards" },
	NextJob = { "Hud", "NextJob" },
	Accept = { "Phone", "Accept" },
	Reset = { "Controls", "Reset" },
	Goals = { "Menu", "Goals" },
	DailyGoal = { "Phone", "Challenge1" },
	ClaimGoal = { "Phone", "ClaimGoal" },
	Upgrade = { "Garage", "HomePerformance" },
	Cars = { "Garage", "HomeCars" },
	Buy = { "Garage", "Main" },
	ToGarage = { "Results", "ToGarage" },
	Leave = { "Garage", "Back" },
	Drive = { "Garage", "Main" },
	Claim = { "DailyRewards", "ClaimDaily" },
	gas = { "Controls", "gas" },
	steer = { "Controls", "steer" },
	brake = { "Controls", "brake" },
	nitro = { "Controls", "nitro" },
}

local function onScreen(object: GuiObject): boolean
	local at: Instance? = object
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("ScreenGui") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

local function find(name: string): GuiObject?
	local place = PLACES[name]
	if name == "NewCar" then -- the card of the next car they can afford, named after it
		local p = Store.get("Profile")
		local car = p and GoalConfig.nextCar(p)
		place = if car then { "Garage", car.id } else nil
	end
	local screen = place and Players.LocalPlayer.PlayerGui:FindFirstChild(place[1])
	local object = screen and screen:FindFirstChild(place[2], true)
	return if object and object:IsA("GuiObject") and onScreen(object) then object else nil
end

-- What the player is up to -----------------------------------------------------------------------
local function straightAhead(): number
	local route, walked = Navigator.route, 0
	for i = 1, #route - 1 do
		local a, b, c = route[i], route[i + 1], route[i + 2]
		local one = Vector2.new(b.x - a.x, b.z - a.z)
		walked += one.Magnitude
		if c then
			local two = Vector2.new(c.x - b.x, c.z - b.z)
			if one.Magnitude > 1 and two.Magnitude > 1 and one.Unit:Dot(two.Unit) < 0.9 then
				return walked
			end
		end
	end
	return walked
end

local function cheapestUpgrade(car: string): number
	return VehicleStats.upgradeCost(car, 1)
end

local still, outside = 0, 0
local reading = 0 -- seconds spent looking at the daily goals
local function look(): TutorialConfig.State?
	local p = Store.get("Profile")
	local garage, rewards, results = Garage.page(), DailyRewards.isOpen(), Results.isOpen()
	if not p or Store.busy() or (Kit.panelOpen() and not Phone.isOpen() and not garage and not rewards and not results) then
		return nil
	end
	local d, raid, offers, gifts = Store.get("Delivery"), Store.get("Raid"), Store.get("Offers"), Store.get("Rewards")
	local ride, at = DriveController.ride, Navigator.position()
	local upgraded = GoalConfig.upgraded(p)
	local goalDone = false
	for _, quest in if gifts then gifts.quests else {} do
		goalDone = goalDone or (not quest.weekly and not quest.claimed and quest.progress >= quest.goal)
	end
	local nextCar = GoalConfig.nextCar(p)
	local richEnough = nextCar ~= nil and p.cash >= nextCar.price
	local target = Navigator.target
	return {
		driving = ride ~= nil,
		thrownOut = outside > OUTSIDE,
		deliveries = p.deliveries,
		stage = if d then d.stage else nil,
		loading = d and d.loading or false,
		distance = if d and at and target then (Vector2.new(at.X, at.Z) - Vector2.new(target.x, target.z)).Magnitude else math.huge,
		speed = if ride then DriveController.telemetry.forwardSpeed else 0,
		straight = straightAhead(),
		stuck = still > STUCK,
		chased = raid ~= nil and not raid.over and p.raidsEscaped == 0,
		page = if garage then GARAGE[garage] elseif rewards then "Rewards" elseif results then "Results" elseif Phone.isOpen() then Phone.page() else nil,
		hasOffer = offers ~= nil and #offers.jobs > 0,
		canUpgrade = not upgraded and not richEnough and p.cash >= cheapestUpgrade(p.equipped),
		upgraded = upgraded,
		canClaim = gifts ~= nil and gifts.dailyClaimable and not p.dailyClaimed,
		goalDone = goalDone,
		canBuyCar = (p.boughtCars or 1) <= 1 and richEnough,
		learned = learned,
	}
end

-- On screen --------------------------------------------------------------------------------------
local gui: ScreenGui
local bubble: Frame
local picture: ImageLabel
local words: TextLabel
local caps: Frame
local content: Frame
local pointers: { { ring: Frame, arrow: Frame } } = {}
local party: Frame -- confetti flies from here; inside the prompt it would stretch it
local cheering = 0

-- A slim arrowhead pointing down, amber on a dark edge; turned to point the other ways
local ARROW = 34
local function newArrow(): Frame
	local arrow =
		Kit.new("Frame", { Name = "Arrow", Parent = gui, BackgroundTransparency = 1, Size = UDim2.fromOffset(ARROW, ARROW), Visible = false, ZIndex = 3 })
	for layer = 1, 2 do -- edge first, colour on top
		local grow = if layer == 1 then 4 else 0
		for side = -1, 1, 2 do
			Kit.new("Frame", {
				Parent = arrow,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, side * 6.4, 0.5, 0),
				Size = UDim2.fromOffset(24 + grow, 6 + grow),
				Rotation = -45 * side,
				BackgroundColor3 = if layer == 1 then C.line else C.amber,
				ZIndex = layer,
			}, { Kit.corner(5) })
		end
	end
	return arrow
end

local function build()
	gui = Kit.screen("Coach", 25)
	bubble = Kit.block({
		Name = "Prompt",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if Kit.touch then -5 else -16),
		Size = UDim2.fromOffset(0, 54),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.bg,
		BackgroundTransparency = 0.08,
		Visible = false,
	}, 12)
	content = Kit.new("Frame", {
		Name = "Content",
		Parent = bubble,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
	}, {
		Kit.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12),
		}),
		Kit.new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 20) }),
	})
	Kit.scale().Parent = bubble
	party = Kit.new("Frame", {
		Name = "Party",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = bubble.Position,
		Size = UDim2.fromOffset(10, 62),
		ZIndex = 0,
	})
	picture = Kit.icon(content, "@car", 0, 0, 30, { LayoutOrder = 1, ImageColor3 = C.amber })
	words = Kit.label({
		Name = "Words",
		Parent = content,
		LayoutOrder = 2,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		TextSize = 24,
	})
	caps = Kit.new("Frame", {
		Name = "Keys",
		Parent = content,
		LayoutOrder = 3,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
	}, {
		Kit.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
	})
	for i = 1, 2 do
		local ring = Kit.new(
			"Frame",
			{ Name = "Ring", Parent = gui, BackgroundTransparency = 1, Visible = false, ZIndex = 2 },
			{ Kit.corner(12), Kit.stroke(C.amber, 2.5) }
		)
		pointers[i] = { ring = ring, arrow = newArrow() }
	end
end

-- Keyboard keys drawn as real keys, or controller buttons; touch screens get an arrow on the button instead
local function showKeys(action: string?)
	Kit.clear(caps)
	local entry = if action then TutorialConfig.Keys[action] else nil
	local device = Prompts.device()
	local names = if not entry or device == "Touch" then {} elseif device == "Gamepad" then entry.pad else entry.keys
	caps.Visible = #names > 0
	for i, key in names do
		local name = Prompts.printed(key)
		local wide = math.max(36, 20 + #name * 10)
		local cap = Kit.new("Frame", {
			Name = "Key",
			Parent = caps,
			LayoutOrder = i,
			Size = UDim2.fromOffset(wide, 36),
			BackgroundColor3 = C.line,
		}, { Kit.corner(8), Kit.stroke(C.text, 2), Kit.new("UIScale", {}) })
		Kit.label({
			Parent = cap,
			Text = name,
			TextSize = if #name > 1 then 16 else 20,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		if device == "Gamepad" then
			Prompts.draw(cap, key)
		end
	end
end

-- At the bottom of the screen, or the top while the garage's cards, the results or the list of goals are there
local function settle()
	local up = Garage.page() ~= nil or Results.isOpen() or (Phone.isOpen() and Phone.page() == "Goals")
	local at = if up then UDim2.new(0.5, 0, 0, 12) else UDim2.new(0.5, 0, 1, if Kit.touch then -5 else -16)
	if bubble.Position ~= at then
		bubble.AnchorPoint, bubble.Position = Vector2.new(0.5, if up then 0 else 1), at
		party.AnchorPoint, party.Position = bubble.AnchorPoint, at
	end
end

local function paint(color: Color3)
	local rim = bubble:FindFirstChildOfClass("UIStroke") :: UIStroke
	rim.Color, rim.Transparency = color, 0.3
	picture.ImageColor3 = color
end

local function show(step: TutorialConfig.Step)
	paint(if step.id == "raid" then C.red else C.amber)
	Icons.set(picture, `@{step.icon}`)
	words.Text = step.text
	showKeys(step.action)
	bubble.Visible = true
	Kit.pop(bubble, 0.7, 1, 0.35)
end

-- "Nice!" with a tick, for a moment
local function cheer()
	cheering = os.clock() + 1
	paint(C.bright)
	Icons.set(picture, "@check")
	words.Text = TutorialConfig.Praise[math.random(#TutorialConfig.Praise)]
	showKeys(nil)
	bubble.Visible = true
	Audio.play("Pickup")
	Kit.pop(bubble, 0.6, 1, 0.4)
	Kit.burst(party)
end

local function targets(step: TutorialConfig.Step?): { GuiObject }
	local out = {}
	if step and os.clock() >= cheering then
		local entry = if step.action then TutorialConfig.Keys[step.action] else nil
		for _, name in step.point or (if entry and Prompts.device() == "Touch" then entry.touch else nil) or {} do
			local object = find(name)
			if object then
				table.insert(out, object)
				-- `point` lists places in order of preference; only steering needs two buttons at once
				if step.point or #out == #pointers then
					break
				end
			end
		end
	end
	return out
end

-- Beside a button near the edge of the screen, so the arrow never lands on its neighbours; else above or below it
local function placeArrow(arrow: Frame, at: Vector2, size: Vector2, away: number)
	local middle, view = at + size / 2, gui.AbsoluteSize
	local x, y, turn = middle.X, middle.Y, 0
	local gap = 12 + ARROW / 2 + away
	local row = size.X > size.Y * 1.6
	if row and middle.X < view.X * 0.3 then
		x, turn = at.X + size.X + gap, 90
	elseif row and middle.X > view.X * 0.7 then
		x, turn = at.X - gap, -90
	elseif at.Y < 90 then
		y, turn = at.Y + size.Y + gap, 180
	else
		y = at.Y - gap
	end
	arrow.Position, arrow.Rotation = UDim2.fromOffset(x - ARROW / 2, y - ARROW / 2), turn
end

local function drawPointers()
	settle()
	local wanted = targets(Coach.step)
	local t = os.clock()
	local bounce = math.abs(math.sin(t * 5))
	for i, pointer in pointers do
		local object = wanted[i]
		pointer.ring.Visible, pointer.arrow.Visible = object ~= nil, object ~= nil
		if object then
			local size = object.AbsoluteSize
			local at = object.AbsolutePosition - gui.AbsolutePosition
			local grow = 3 + 3 * (0.5 + 0.5 * math.sin(t * 6))
			local shape = object:FindFirstChildOfClass("UICorner")
			local scale = if object.Size.Y.Offset > 0 then size.Y / object.Size.Y.Offset else 1
			local corner = pointer.ring:FindFirstChildOfClass("UICorner") :: UICorner
			corner.CornerRadius = UDim.new(0, (if shape then shape.CornerRadius.Offset * scale else 14) + grow)
			pointer.ring.Position = UDim2.fromOffset(at.X - grow, at.Y - grow)
			pointer.ring.Size = UDim2.fromOffset(size.X + grow * 2, size.Y + grow * 2)
			placeArrow(pointer.arrow, at, size, 8 * bounce)
		end
	end
	for _, cap in caps:GetChildren() do
		local scale = cap:FindFirstChildOfClass("UIScale")
		if scale then
			scale.Scale = 1 - 0.1 * bounce
		end
	end
end

-- Learning ---------------------------------------------------------------------------------------
local function learn(skill: string)
	learned[skill] = true
	local step = Coach.step
	if step and (step.id == skill) then
		cheer()
	end
	task.spawn(function()
		for _ = 1, 5 do
			if Net.call("Milestone", skill) then
				return
			end
			task.wait(1)
		end
	end)
end

local function watch(dt: number)
	if not learned.goals and Phone.isOpen() and find("DailyGoal") then
		reading += dt
		if reading > READ then
			learn("goals")
		end
	end
	if Store.get("GarageOpen") then
		still, outside = 0, 0 -- the car brakes by itself in there
		return
	elseif not DriveController.ride then
		still = 0
		outside = if Store.get("Cutscene") then 0 else outside + dt
		return
	end
	outside = 0
	local speed = DriveController.telemetry.forwardSpeed
	-- only while they are trying to get somewhere
	still = if math.abs(speed) < 4 and DriveController.throttle ~= 0 then still + dt elseif math.abs(speed) > 12 then 0 else still
	local doing = {
		drive = speed > 14,
		steer = math.abs(DriveController.steer) > 0.25 and speed > 8,
		nitro = DriveController.nitroActive,
		drift = DriveController.miniBoost,
	}
	for skill in NEEDED do
		if not learned[skill] and (doing :: any)[skill] then
			practice[skill] = (practice[skill] or 0) + dt
			if practice[skill] >= NEEDED[skill] then
				learn(skill)
			end
		end
	end
end

function Coach.start()
	build()
	Store.on("Profile", function(p)
		for skill in p.learned or {} do
			learned[skill] = true
		end
	end)
	Store.on("Rewards", function(r)
		for _, quest in r.quests do
			if quest.claimed and not learned.prize and Store.get("Profile") then
				learn("prize")
			end
		end
	end)
	-- things the server sees them do for the first time
	local before: any = nil
	Store.on("Profile", function(p)
		local step = Coach.step
		if before and step then
			if step.id == "upgrade" and p.cash < before.cash or step.id == "claim" and p.dailyClaimed and not before.dailyClaimed then
				cheer()
			end
		end
		before = p
	end)

	local timer, changed = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		watch(dt)
		timer += dt
		if timer < 0.1 then
			return
		end
		timer = 0
		local state = look()
		local step = if state then TutorialConfig.pick(state) else nil
		local now, old = os.clock(), Coach.step
		if now < cheering then
			Coach.step = step
			changed = 0
			return
		end
		-- the same prompt can point somewhere else once another page is open
		local same = (step and step.id) == (old and old.id) and (step and step.point and step.point[1]) == (old and old.point and old.point[1])
		if same and changed > 0 then
			return
		end
		-- do not flicker: a prompt about driving stays long enough to read, unless a window opened over it
		if step == nil and old and state and not state.page and now - changed < HOLD then
			return
		end
		changed = now
		Coach.step = step
		Store.set("Lesson", step and step.id)
		if step then
			show(step)
			if old then
				Audio.play("Notify")
			end
		else
			bubble.Visible = false
		end
	end)
	RunService.PreRender:Connect(drawPointers)
	Prompts.on(function() -- another button does it once they pick up something else
		local step = Coach.step
		if step and bubble.Visible and os.clock() >= cheering then
			showKeys(step.action)
		end
	end)
end

return Coach
