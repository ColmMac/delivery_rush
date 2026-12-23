--!strict
--[[
	Presents the tutorial: Dot's speech card, a spotlight on the next button to press, a marker over the car,
	key caps that light up as you use them, and little side goals. Which step we are on comes from the server.
	Nothing here blocks input, so a player can never get stuck behind it.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").TutorialConfig)
local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Input = require(script.Parent.Parent.Drive.Input)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local FullMap = require(script.Parent.FullMap)
local Juice = require(script.Parent.Juice)
local Kit = require(script.Parent.Kit)
local Phone = require(script.Parent.Phone)
local C = Kit.Color

local Tutorial = {}
local current = 0
local gui: ScreenGui
local card: Frame
local speech: TextLabel
local title: TextLabel
local dots: { Frame } = {}
local extrasRow: Frame
local shades: { Frame } = {}
local ring: Frame
local pointer: TextLabel
local keys: { [string]: Frame } = {}
local keyRow: Frame
local bubble: BillboardGui
local glow: Highlight
local ticked: { [string]: boolean } = {}
local typing = 0

function Tutorial.active(): boolean
	return current > 0 and current < Config.Done
end

local function say(text: string)
	speech.Text = text
	typing += 1
	local mine = typing
	speech.MaxVisibleGraphemes = 0
	task.spawn(function()
		for i = 1, #text, 2 do
			if typing ~= mine then
				return
			end
			speech.MaxVisibleGraphemes = i
			task.wait(1 / 45)
		end
		if typing == mine then
			speech.MaxVisibleGraphemes = -1
		end
	end)
end

local function stepId(): string
	local step = Config.Steps[current]
	return if step then step.id else ""
end

local function drawExtras()
	Kit.clear(extrasRow)
	for i, extra in Config.Extras[stepId()] or {} do
		local done = ticked[extra.id]
		Kit.new("TextLabel", {
			Name = extra.id,
			LayoutOrder = i,
			Text = (if done then "✓  " else "") .. (if Kit.touch then extra.touch else extra.text),
			TextSize = 12,
			BackgroundTransparency = 0,
			BackgroundColor3 = if done then C.accentDark else C.raised,
			TextColor3 = if done then C.accent else C.text,
			Size = UDim2.fromOffset(if Kit.touch then 170 else 212, 26),
			Parent = extrasRow,
		}, { Kit.corner(13) })
	end
end

local function tick(id: string)
	if not ticked[id] and Tutorial.active() then
		for _, extra in Config.Extras[stepId()] or {} do
			if extra.id == id then
				ticked[id] = true
				Audio.play("Pickup")
				drawExtras()
			end
		end
	end
end

-- The button the player should press next, if there is one on screen
local function goal(): GuiObject?
	local id = stepId()
	local phoneGui = (Players.LocalPlayer :: any).PlayerGui:FindFirstChild("Phone")
	if not phoneGui then
		return nil
	end
	local function find(name: string): GuiObject?
		return phoneGui:FindFirstChild(name, true) :: GuiObject?
	end
	if id == "Phone" or id == "Accept" or id == "Upgrade" then
		if not Phone.isOpen() then
			return find("Launcher")
		elseif id == "Accept" then
			return if Phone.tab() == "Jobs" then find("Accept") else find("TabJobs")
		elseif id == "Upgrade" then
			if Phone.tab() ~= "Garage" then
				return find("TabGarage")
			end
			return find("BuyEngine") or find("Tune")
		end
	end
	return nil
end

local function spotlight(target: GuiObject?)
	if target and target.AbsoluteSize.X < 1 then
		target = nil -- not laid out yet: never dim the screen around nothing
	end
	local on = target ~= nil
	for _, shade in shades do
		shade.Visible = on
	end
	ring.Visible, pointer.Visible = on, on
	if not target then
		return
	end
	local origin = gui.AbsolutePosition
	local p, s = target.AbsolutePosition - origin, target.AbsoluteSize
	local pad = 8 + 3 * math.sin(os.clock() * 5)
	local x0, y0, x1, y1 = p.X - pad, p.Y - pad, p.X + s.X + pad, p.Y + s.Y + pad
	shades[1].Position, shades[1].Size = UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, math.max(0, y0))
	shades[2].Position, shades[2].Size = UDim2.fromOffset(0, y1), UDim2.new(1, 0, 1, -y1)
	shades[3].Position, shades[3].Size = UDim2.fromOffset(0, y0), UDim2.fromOffset(math.max(0, x0), y1 - y0)
	shades[4].Position, shades[4].Size = UDim2.fromOffset(x1, y0), UDim2.new(1, -x1, 0, y1 - y0)
	ring.Position, ring.Size = UDim2.fromOffset(x0, y0), UDim2.fromOffset(x1 - x0, y1 - y0)
	pointer.Position = UDim2.fromOffset(x0 - 26 - 8 * math.abs(math.sin(os.clock() * 4)), (y0 + y1) / 2)
end

local function markCar(show: boolean)
	local folder = Workspace:FindFirstChild("Vehicles")
	local model = folder and folder:FindFirstChild(tostring(Players.LocalPlayer.UserId))
	local chassis = model and model:FindFirstChild("Chassis")
	if show and model and chassis then
		glow.Adornee, bubble.Adornee = model, chassis
		bubble.StudsOffsetWorldSpace = Vector3.new(0, 8 + 0.8 * math.sin(os.clock() * 4), 0)
	end
	glow.Enabled, bubble.Enabled = show and model ~= nil, show and model ~= nil
end

local function show(step: number)
	local before = current
	current = step
	local info = Config.Steps[step]
	card.Visible = info ~= nil
	if not info then
		spotlight(nil)
		markCar(false)
		return
	end
	if before > 0 and step > before then
		Audio.play("StepDone")
		Juice.burst(card.AbsolutePosition.X - gui.AbsolutePosition.X + 40, card.AbsolutePosition.Y - gui.AbsolutePosition.Y + 40, C.accent)
	end
	title.Text = info.title
	say(if Kit.touch and info.touchSay then info.touchSay else info.say)
	for i, dot in dots do
		dot.BackgroundColor3 = if i < step then C.accent elseif i == step then C.text else C.line
	end
	keyRow.Visible = info.id == "Drive" and not Kit.touch
	drawExtras()
end

local function build()
	gui = Kit.screen("Tutorial", 24)
	for i = 1, 4 do
		shades[i] =
			Kit.new("Frame", { Name = "Shade", BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.5, Visible = false, Active = false, Parent = gui })
	end
	ring = Kit.new(
		"Frame",
		{ Name = "Ring", BackgroundTransparency = 1, Visible = false, ZIndex = 2, Parent = gui },
		{ Kit.corner(16), Kit.stroke(C.amber, 4) }
	)
	pointer = Kit.new(
		"TextLabel",
		{
			Name = "Pointer",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(50, 50),
			Text = "👉",
			TextSize = 38,
			Visible = false,
			ZIndex = 3,
			Parent = gui,
		}
	)

	card = Kit.new("Frame", {
		Name = "Coach",
		Size = UDim2.fromOffset(500, 104),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = 0.04,
		Visible = false,
		ZIndex = 4,
		Parent = gui,
		AnchorPoint = if Kit.touch then Vector2.new(0.5, 0) else Vector2.new(0.5, 1),
		Position = if Kit.touch then UDim2.new(0.5, 0, 0, 56 + Kit.topInset()) else UDim2.new(0.5, 0, 1, -26),
	}, { Kit.corner(20), Kit.stroke(C.accent, 2, 0.15), Kit.scale() })
	Kit.new(
		"TextLabel",
		{
			Name = "Dot",
			Text = "👩‍💼",
			TextSize = 38,
			BackgroundTransparency = 0,
			BackgroundColor3 = C.accentDark,
			Position = UDim2.fromOffset(14, 16),
			Size = UDim2.fromOffset(64, 64),
			Parent = card,
		},
		{ Kit.corner(32), Kit.stroke(C.accent, 2) }
	)
	title = Kit.label({
		Name = "Title",
		Position = UDim2.fromOffset(94, 11),
		Size = UDim2.fromOffset(260, 20),
		TextSize = 17,
		Font = Kit.Black,
		TextColor3 = C.accent,
		Parent = card,
	})
	speech = Kit.label({
		Name = "Speech",
		Position = UDim2.fromOffset(94, 34),
		Size = UDim2.fromOffset(392, 40),
		TextSize = 15,
		Font = Kit.Medium,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = card,
	})
	for i in Config.Steps do
		dots[i] = Kit.new(
			"Frame",
			{ Name = "Step", Position = UDim2.fromOffset(94 + (i - 1) * 26, 86), Size = UDim2.fromOffset(20, 5), BackgroundColor3 = C.line, Parent = card },
			{ Kit.corner(3) }
		)
	end
	local skip = Kit.new(
		"TextButton",
		{
			Name = "Skip",
			Text = "Skip tutorial",
			TextSize = 12,
			TextColor3 = C.muted,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 6),
			Size = UDim2.fromOffset(100, 28),
			Parent = card,
		}
	)
	local sure = false
	skip.Activated:Connect(function()
		if sure then
			Net.call("SkipTutorial")
		else
			sure = true
			skip.Text = "Really skip?"
			task.delay(3, function()
				sure = false
				skip.Text = "Skip tutorial"
			end)
		end
	end)

	-- both rows sit just outside the card, on whichever side has room
	local outside = if Kit.touch then UDim2.new(0.5, 0, 1, 8) else UDim2.new(0.5, 0, 0, -8)
	local anchor = if Kit.touch then Vector2.new(0.5, 0) else Vector2.new(0.5, 1)
	extrasRow = Kit.new(
		"Frame",
		{ Name = "Extras", BackgroundTransparency = 1, AnchorPoint = anchor, Position = outside, Size = UDim2.new(1, 0, 0, 26), Parent = card },
		{ Kit.list(8, true, Enum.HorizontalAlignment.Center) }
	)
	keyRow = Kit.new(
		"Frame",
		{ Name = "Keys", BackgroundTransparency = 1, AnchorPoint = anchor, Position = outside, Size = UDim2.new(1, 0, 0, 48), Visible = false, Parent = card },
		{ Kit.list(8, true, Enum.HorizontalAlignment.Center) }
	)
	for i, name in { "A", "W", "S", "D" } do
		keys[name] = Kit.new(
			"TextLabel",
			{
				Name = name,
				LayoutOrder = i,
				Text = name,
				TextSize = 22,
				Font = Kit.Black,
				BackgroundTransparency = 0,
				BackgroundColor3 = C.bg,
				Size = UDim2.fromOffset(48, 48),
				Parent = keyRow,
			},
			{ Kit.corner(10), Kit.stroke(C.text, 2, 0.4) }
		)
	end

	glow = Instance.new("Highlight")
	glow.Name = "TutorialGlow"
	glow.FillTransparency = 0.8
	glow.FillColor = C.accent
	glow.OutlineColor = C.accent
	glow.Enabled = false
	glow.Parent = gui
	bubble = Instance.new("BillboardGui")
	bubble.Name = "TutorialCar"
	bubble.Size = UDim2.fromOffset(150, 70)
	bubble.AlwaysOnTop = true
	bubble.Enabled = false
	Kit.new(
		"TextLabel",
		{ Text = "Your car\n⬇", TextSize = 20, Font = Kit.Black, Size = UDim2.fromScale(1, 1), Parent = bubble },
		{ Kit.new("UIStroke", { Color = C.bg, Thickness = 3 }) }
	)
	bubble.Parent = gui
end

-- The send-off: what they earned and what to aim for next
local function farewell(cash: number)
	Audio.play("Fanfare")
	Juice.confetti(1.6)
	local panel = Kit.new(
		"Frame",
		{
			Name = "Farewell",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(430, 292),
			BackgroundColor3 = C.bg,
			Active = true,
			ZIndex = 6,
			Parent = gui,
		},
		{ Kit.corner(24), Kit.stroke(C.accent, 3), Kit.scale() }
	)
	Kit.new(
		"TextLabel",
		{ Text = "You're a courier now!", TextSize = 27, Font = Kit.Black, Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 32), Parent = panel }
	)
	Kit.new(
		"TextLabel",
		{
			Text = `Dot chips in £{cash} to get you going.`,
			TextSize = 15,
			Font = Kit.Medium,
			TextColor3 = C.muted,
			Position = UDim2.fromOffset(0, 56),
			Size = UDim2.new(1, 0, 0, 20),
			Parent = panel,
		}
	)
	for i, line in
		{
			{ "⚡", "Express and multi-drop jobs pay more" },
			{ "🚐", "Save £2,500 for the Haulster van" },
			{ "🎁", "Claim today's free reward on your phone" },
		}
	do
		local row = Kit.new(
			"Frame",
			{ Position = UDim2.fromOffset(24, 48 + i * 42), Size = UDim2.new(1, -48, 0, 36), BackgroundColor3 = C.card, Parent = panel },
			{ Kit.corner(10) }
		)
		Kit.new("TextLabel", { Text = line[1], TextSize = 20, Size = UDim2.fromOffset(42, 36), Parent = row })
		Kit.label({ Text = line[2], TextSize = 14, Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -54, 1, 0), Parent = row })
	end
	local function close()
		if panel.Parent then
			panel:Destroy()
		end
	end
	Kit.button({ Name = "Go", Text = "Let's go!", TextSize = 17, Position = UDim2.new(0, 24, 1, -64), Size = UDim2.new(1, -48, 0, 44), Parent = panel }, close)
	task.delay(12, close)
end

function Tutorial.start()
	build()
	local shownKeys: { [string]: boolean } = {}
	Store.on("Tutorial", function(state)
		local active = Tutorial.active()
		show(state.step)
		if state.finished then
			if Phone.isOpen() then
				Phone.close()
			end
			farewell(state.cash)
		elseif active and state.skipped then
			spotlight(nil)
		end
	end)
	RunService.RenderStepped:Connect(function()
		if not Tutorial.active() then
			return
		end
		local id = stepId()
		-- the map covers everything; Dot can wait
		card.Visible = not FullMap.isOpen()
		spotlight(if FullMap.isOpen() then nil else goal())
		markCar(DriveController.ride == nil and id ~= "Upgrade")
		if id == "Drive" and not Kit.touch then
			local input = Input.read()
			for name, down in { W = input.throttle > 0, S = input.throttle < 0, A = input.steer < 0, D = input.steer > 0 } do
				if down and not shownKeys[name] then
					shownKeys[name] = true
					Audio.play("Tick")
				end
				keys[name].BackgroundColor3 = if down then C.accent elseif shownKeys[name] then C.accentDark else C.bg
			end
		end
		if DriveController.nitroActive then
			tick("Nitro")
		elseif DriveController.telemetry.slip > 0.35 and DriveController.telemetry.forwardSpeed > 25 then
			tick("Drift")
		end
		if FullMap.isOpen() then
			tick("Map")
		end
	end)
end

return Tutorial
