--!strict
-- Driving buttons for touch screens, plus Reset on every platform. There is no getting out of the car.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Input = require(script.Parent.Parent.Drive.Input)
local Takedown = require(script.Parent.Parent.Drive.Takedown)
local Horn = require(script.Parent.Parent.Horn)
local Store = require(script.Parent.Parent.Store)
local Net = require(script.Parent.Parent.Net)
local Kit = require(script.Parent.Plate)
local Prompts = require(script.Parent.Prompts)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Controls = {}

-- Also the way back into the car, should anything ever throw the player out of it
local function reset()
	local ok, message = Net.call("ResetVehicle", DriveController.ride == nil)
	if not ok and message then
		Toasts.notice(tostring(message), nil, "warn")
	end
end

--[[
	Touch screens. The left thumb has a steering wheel in a slot: where the thumb lands is where the wheel is, at once, and
	from there it can slide either way without letting go. Two thirds of the way out is full lock; the glowing ends beyond
	that swing the tail out, further the further it goes, so there is no button for drifting. The right thumb has a gas and
	a brake pedal and the nitro, and rolls from one to the next without letting go either. Nitro is gas as well (Drive/Input).

	Roblox keeps this layer clear of notches and rounded corners by itself; EDGE is for the thumb's own comfort.
]]
local EDGE = 20 -- free space along the edge of the screen
local SLOT = Vector2.new(392, 118) -- the steering slot
local WHEEL = 104
local REACH = Vector2.new(470, 250) -- the area round it that counts as steering: nobody looks where the thumb goes
local REST = 0.05 -- share of the slot in the middle that is straight ahead
local FIRST = 0.4 -- the least a touch steers, so that a tap does something
local LOCK = 0.62 -- share of the way out that is full lock

-- From how far out the thumb is (-1 to 1) to the wheel, and to how hard the tail swings
function Controls.steering(out: number): (number, number)
	local far = math.abs(out)
	if far < REST then
		return 0, 0
	end
	local share = math.clamp((far - REST) / (LOCK - REST), 0, 1)
	return math.sign(out) * (FIRST + (1 - FIRST) * share), math.clamp((far - LOCK) / (1 - LOCK), 0, 1)
end

local function isTouch(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

-- Two strokes that make an arrowhead, `way` -1 to the left and 1 to the right
local function chevron(parent: Instance, x: UDim, way: number, long: number, color: Color3)
	for side = -1, 1, 2 do
		Kit.new("Frame", {
			Name = "Chevron",
			Parent = parent,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(x.Scale, x.Offset, 0.5, side * long * 0.33),
			Size = UDim2.fromOffset(long, 9),
			Rotation = 45 * side * -way,
			BackgroundColor3 = color,
			ZIndex = 3,
		}, { Kit.corner(5) })
	end
end

local function steeringSlot(parent: Frame)
	local slot = Kit.block({
		Name = "steer",
		Parent = parent,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, EDGE, 1, -EDGE),
		Size = UDim2.fromOffset(SLOT.X, SLOT.Y),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = 0.42,
	}, { rim = C.edge, cut = 26 })
	local ends: { Frame } = {}
	for i, way in { -1, 1 } do
		ends[i] = Kit.new("Frame", {
			Name = "Slide",
			Parent = slot,
			AnchorPoint = Vector2.new(i - 1, 0.5),
			Position = UDim2.new(i - 1, -way * 5, 0.5, 0),
			Size = UDim2.new((1 - LOCK) / 2, 0, 1, -10),
			BackgroundColor3 = C.orange,
			BackgroundTransparency = 0.72,
			ZIndex = 1,
		}, {
			Kit.corner(20),
			Kit.new("UIGradient", { Transparency = NumberSequence.new(if way < 0 then 0 else 1, if way < 0 then 1 else 0) }),
		})
		chevron(slot, UDim.new(i - 1, -way * 40), way, 26, C.text)
	end
	-- a rim, a hub and three spokes
	local wheel = Kit.new("Frame", {
		Name = "Wheel",
		Parent = slot,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WHEEL - 14, WHEEL - 14),
		BackgroundColor3 = C.black,
		BackgroundTransparency = 0.35,
		ZIndex = 4,
	}, { Kit.corner(WHEEL), Kit.stroke(C.text, 9) })
	local rim = wheel:FindFirstChildOfClass("UIStroke") :: UIStroke
	for _, turn in { 90, -90, 180 } do
		local arm = Kit.new("Frame", {
			Parent = wheel,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Rotation = turn,
			ZIndex = 5,
		})
		Kit.new("Frame", {
			Parent = arm,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.new(0, 11, 0.5, 0),
			BackgroundColor3 = C.text,
			ZIndex = 5,
		})
	end
	Kit.new("Frame", {
		Name = "Hub",
		Parent = wheel,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = C.orange,
		ZIndex = 6,
	}, { Kit.corner(15) })

	local zone = Kit.new("TextButton", {
		Name = "SteerZone",
		Parent = parent,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(REACH.X, REACH.Y),
		BackgroundTransparency = 1,
		Selectable = false,
		ZIndex = 8,
	}) :: TextButton
	local owner: InputObject? = nil
	local function show(out: number)
		local steer, swing = Controls.steering(out)
		Input.touch.steer, Input.touch.swing = steer, swing
		-- the thumb is on the wheel: no easing here, or it would look as if the car were late
		wheel.Position = UDim2.new(0.5, out * (SLOT.X - WHEEL - 6) / 2, 0.5, 0)
		wheel.Rotation = steer * 75 + math.sign(steer) * swing * 45
		rim.Color = C.text:Lerp(C.orange, swing)
		for i, way in { -1, 1 } do
			ends[i].BackgroundTransparency = if way * steer > 0 then 0.72 - 0.72 * swing else 0.72
		end
	end
	local function follow(input: InputObject)
		local half = math.max(1, slot.AbsoluteSize.X / 2)
		local middle = slot.AbsolutePosition.X + half
		show(math.clamp((input.Position.X - middle) / (half * 0.86), -1, 1))
	end
	zone.InputBegan:Connect(function(input)
		if not owner and isTouch(input) then
			owner = input
			Kit.rim(slot, C.orange)
			follow(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if
			owner and (input == owner or (owner.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement))
		then
			follow(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if owner and input == owner then
			owner = nil
			Kit.rim(slot, C.edge)
			show(0)
		end
	end)
	return function()
		owner = nil
		show(0)
	end
end

type Pedal = { field: string, button: TextButton, holders: number }

-- Gas, brake and nitro. A thumb that slides from one onto another presses that one instead
local function pedalBox(parent: Frame): (() -> (), Pedal)
	local pedals: { Pedal } = {}
	local function add(field: string, props: { [string]: any }): Pedal
		props.Name, props.Parent, props.Selectable = field, parent, false
		props.AnchorPoint = Vector2.new(1, 1)
		local button = Kit.new("TextButton", props, { Kit.new("UIScale", {}) }) :: TextButton
		local pedal = { field = field, button = button, holders = 0 }
		table.insert(pedals, pedal)
		return pedal
	end
	-- a metal pedal with rubber ribs
	local function pedal(field: string, words: string, x: number, wide: number, tall: number, color: Color3)
		local made = add(field, {
			Position = UDim2.new(1, -x, 1, -EDGE),
			Size = UDim2.fromOffset(wide, tall),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.2,
		}).button
		Kit.skin(made, { cut = 18 })
		local ribs = math.floor((tall - 52) / 20)
		for i = 1, ribs do
			Kit.new("Frame", {
				Name = "Rib",
				Parent = made,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 18 + (i - 1) * 20),
				Size = UDim2.new(1, -40, 0, 8),
				BackgroundColor3 = C.black,
				BackgroundTransparency = 0.55,
				ZIndex = 3,
			}, { Kit.corner(4) })
		end
		Kit.label({
			Parent = made,
			Text = words,
			Font = Kit.Black,
			Outline = 2,
			TextSize = 24,
			Position = UDim2.new(0, 0, 1, -38),
			Size = UDim2.new(1, 0, 0, 26),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		})
	end
	local GAS, BRAKE = Vector2.new(128, 186), Vector2.new(134, 112)
	pedal("gas", "GAS", EDGE, GAS.X, GAS.Y, C.accent)
	pedal("brake", "BRAKE", EDGE + GAS.X + 14, BRAKE.X, BRAKE.Y, Color3.fromRGB(150, 44, 46))
	-- up and to the left of the gas, where a thumb goes when it stretches
	local size = 116
	local nitro = add("nitro", {
		Position = UDim2.new(1, -(EDGE + GAS.X + 20), 1, -(EDGE + BRAKE.Y + 16)),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.12,
	})
	Kit.corner(size).Parent = nitro.button
	Kit.icon(nitro.button, "nitro", size / 2 - 32, 12, 64, { ZIndex = 3 })
	Kit.label({
		Name = "Words",
		Parent = nitro.button,
		Text = "NITRO",
		Font = Kit.Black,
		Outline = 2,
		Position = UDim2.fromOffset(0, size - 42),
		Size = UDim2.new(1, 0, 0, 24),
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
	})

	local function set(made: Pedal, by: number)
		made.holders = math.max(0, made.holders + by)
		local down = made.holders > 0
		(Input.touch :: any)[made.field] = down
		Kit.pop(made.button, nil, if down then 0.92 else 1, if down then 0.06 else 0.2)
	end
	local holding: { [InputObject]: Pedal } = {}
	local function under(input: InputObject): Pedal?
		for _, made in pedals do
			local at, box = made.button.AbsolutePosition, made.button.AbsoluteSize
			if input.Position.X >= at.X and input.Position.X <= at.X + box.X and input.Position.Y >= at.Y and input.Position.Y <= at.Y + box.Y then
				return made
			end
		end
		return nil
	end
	for _, made in pedals do
		made.button.InputBegan:Connect(function(input)
			if isTouch(input) and not holding[input] then
				holding[input] = made
				set(made, 1)
			end
		end)
	end
	UserInputService.InputChanged:Connect(function(input)
		local was = holding[input]
		local now = if was then under(input) else nil
		if was and now and now ~= was then -- between two pedals the last one stays down
			holding[input] = now
			set(was, -1)
			set(now, 1)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local was = holding[input]
		if was then
			holding[input] = nil
			set(was, -1)
		end
	end)
	return function()
		table.clear(holding)
		for _, made in pedals do
			set(made, -made.holders)
		end
	end, nitro
end

-- The nitro button is its own gauge: blue up to what is left in the tank, and a ring that closes in as it charges
local function gauge(made: Pedal)
	local button = made.button
	local tank = Kit.new("UIGradient", { Rotation = 90, Parent = button }) :: UIGradient
	local ring = Kit.stroke(C.text, 3)
	ring.Parent = button
	local words = button:FindFirstChild("Words") :: TextLabel
	local shown = -1
	RunService.PreRender:Connect(function()
		if not button.Visible then
			return
		end
		local level = math.floor(DriveController.nitro * 50 + 0.5) / 50
		if level ~= shown then
			shown = level
			local edge = math.clamp(1 - level, 0.002, 0.996)
			tank.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, C.bg),
				ColorSequenceKeypoint.new(edge, C.bg),
				ColorSequenceKeypoint.new(edge + 0.002, C.blue),
				ColorSequenceKeypoint.new(1, C.blue),
			})
		end
		local pulse = 0.5 + 0.5 * math.sin(os.clock() * 12)
		if Takedown.ready then
			ring.Color, ring.Thickness, words.Text = C.red:Lerp(C.amber, pulse), 7 + 3 * pulse, "HIT!"
		elseif Takedown.charge > 0 then
			ring.Color, ring.Thickness, words.Text = C.amber, 3 + 6 * Takedown.charge, "CHARGING"
		else
			local teach = Store.get("TakedownTip") == true
			ring.Color, ring.Thickness, words.Text = if teach then C.amber else C.text, if teach then 3 + 5 * pulse else 3, "NITRO"
		end
	end)
end

function Controls.start()
	local gui = Kit.screen("Controls", 8)
	local thumbs: { Frame } = {}
	local letGo: { () -> () } = {}
	if Kit.touch then
		-- one group per thumb, sized together so the buttons never overlap
		local left = Kit.new("Frame", {
			Name = "Steer",
			Parent = gui,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.fromOffset(REACH.X, REACH.Y),
		}, { Kit.scale() })
		letGo[1] = steeringSlot(left)
		local horn = Kit.new("TextButton", {
			Name = "Horn",
			Parent = left,
			Position = UDim2.new(0, EDGE, 1, -EDGE - SLOT.Y - 14 - 60),
			Size = UDim2.fromOffset(104, 60),
			BackgroundColor3 = C.bg,
			BackgroundTransparency = 0.42,
			ZIndex = 9,
		}, {
			Kit.label({
				Text = "HORN",
				Font = Kit.Black,
				Outline = 1.5,
				TextSize = 20,
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 10,
			}),
		}) :: TextButton
		Kit.skin(horn, { rim = C.edge, cut = 14 })
		horn.Activated:Connect(Horn.honk)
		local right = Kit.new("Frame", {
			Name = "Pedals",
			Parent = gui,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromScale(1, 1),
			Size = UDim2.fromOffset(330, 320),
		}, { Kit.scale() })
		local release, nitro = pedalBox(right)
		letGo[2] = release
		gauge(nitro)
		thumbs = { left, right }
	end
	-- beside the speedometer, over the nitro tank; in the middle between the thumbs on a phone
	local wide, tall = if Kit.touch then 112 else 78, if Kit.touch then 46 else 62
	local button = Kit.button({
		Name = "Reset",
		Parent = gui,
		Key = "R",
		Text = if Kit.touch then "Reset" else "",
		TextSize = 18,
		AnchorPoint = if Kit.touch then Vector2.new(0.5, 1) else Vector2.new(1, 1),
		Size = UDim2.fromOffset(wide, tall),
		BackgroundColor3 = C.slate,
	}, reset)
	Kit.scale().Parent = button
	Kit.onLayout(function(_, scale)
		button.Position = if Kit.touch then UDim2.new(0.5, 0, 1, -10 - 68 * scale) else UDim2.new(1, -30 - 214 * scale, 1, -18 - 92 * scale)
	end)
	if not Kit.touch then
		Kit.icon(button, "refresh", wide / 2 - 17, 5, 34, { ZIndex = 3 })
		Kit.label({
			Parent = button,
			Text = "RESET",
			Font = Kit.Black,
			Outline = 2,
			TextSize = 16,
			Position = UDim2.new(0, 0, 1, -23),
			Size = UDim2.new(1, 0, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		})
	end

	-- out of the way without a car, and for whoever picks up a controller
	local function changed()
		local shown = #thumbs > 0 and DriveController.ride ~= nil and Prompts.device() ~= "Gamepad"
		for _, group in thumbs do
			group.Visible = shown
		end
		for _, release in letGo do
			release()
		end
		Input.touch.shown = shown
	end
	DriveController.onChanged(changed)
	Prompts.on(changed)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or Store.get("Cutscene") or Store.get("Filming") or Store.get("Finish") or Store.get("GarageOpen") or Store.get("Repairing") then
			return
		end
		-- in a menu the D-pad chooses a button
		if input.KeyCode == Enum.KeyCode.R or (input.KeyCode == Enum.KeyCode.DPadDown and not Kit.panelOpen()) then
			reset()
		elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonL3 then
			Horn.honk()
		end
	end)
end

return Controls
