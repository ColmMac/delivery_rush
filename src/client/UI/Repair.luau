--!strict
--[[
	Helping a stranded driver: the offer beside the road, and the repair itself. A repair is two quick jobs out of three:

	wires    join each colour to its partner, by dragging or by pressing one and then the other
	bolts    stop the needle in the green, three times
	coolant  hold to pour, and let go in the green

	The delivery clock waits meanwhile. The server times the repair and pays for it (BreakdownService).
]]
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local Format = require(Shared.Format)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local Stranded = require(script.Parent.Parent.World.Stranded)
local Kit = require(script.Parent.Plate)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color
local Config = EventConfig.Breakdown

local Repair = {}
local WIDE, TALL, HEAD = 660, 430, 58
local BODY_WIDE, BODY_TALL = WIDE - 48, 262
local CENTRE = Enum.TextXAlignment.Center

-- A job fills `body` and calls `done` once. `press` and `release` are the space bar, a controller's A and the like.
type Job = { name: string, hint: string, build: (body: Frame, done: () -> ()) -> ((dt: number) -> ())?, press: (() -> ())?, release: (() -> ())? }

local function holder(parent: Instance, x: number, y: number, w: number, h: number): Frame
	return Kit.new("Frame", { Parent = parent, BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) })
end

local function shaken(object: GuiObject)
	local home = object.Position
	task.spawn(function()
		for i = 1, 6 do
			object.Position = home + UDim2.fromOffset((if i % 2 == 0 then 1 else -1) * (8 - i), 0)
			task.wait(0.03)
		end
		object.Position = home
	end)
end

local function shuffled(count: number): { number }
	local list = {}
	for i = 1, count do
		list[i] = i
	end
	for i = count, 2, -1 do
		local k = math.random(i)
		list[i], list[k] = list[k], list[i]
	end
	return list
end

-- In a random order with nothing left in its own place, so that nothing is straight across from its partner
local function jumbled(count: number): { number }
	while true do
		local list, straight = shuffled(count), false
		for i, k in list do
			straight = straight or i == k
		end
		if not straight then
			return list
		end
	end
end

-- Wires -------------------------------------------------------------------------------------------
local WIRES = { { C.red, "A" }, { C.amber, "B" }, { C.blue, "C" }, { C.bright, "D" } } -- lettered, for those who cannot tell the colours

local function wires(): Job
	return {
		name = "Reconnect the wires",
		hint = "Join each colour to its partner",
		build = function(body, done)
			local left, right = {}, {} -- the plugs by colour
			local joined, count = {}, 0
			local held: number? = nil
			local line: Frame? = nil

			local function stretch(wire: Frame, a: Vector2, b: Vector2)
				local way = b - a
				wire.Size = UDim2.fromOffset(way.Magnitude, 11)
				wire.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
				wire.Rotation = math.deg(math.atan2(way.Y, way.X))
			end
			local function newLine(i: number): Frame
				return Kit.new(
					"Frame",
					{ Parent = body, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = WIRES[i][1], ZIndex = 3 },
					{ Kit.corner(6), Kit.stroke(C.black, 2) }
				)
			end
			local function middle(plug: TextButton, isLeft: boolean): Vector2
				return Vector2.new(plug.Position.X.Offset + (if isLeft then 92 else 8), plug.Position.Y.Offset + 24)
			end
			local function drop()
				if line then
					line:Destroy()
					line = nil
				end
				if held then
					Kit.rim(left[held], C.edge)
				end
				held = nil
			end
			local function take(i: number)
				if joined[i] then
					return
				end
				drop()
				held, line = i, newLine(i)
				Kit.rim(left[i], C.text)
				stretch(line :: Frame, middle(left[i], true), middle(left[i], true) + Vector2.new(34, 0))
				Audio.play("Click")
			end
			local function join(i: number)
				if not held or joined[i] then
					return
				elseif held ~= i then
					Audio.play("Late", 0.6, 1.4)
					shaken(right[i])
					drop()
					return
				end
				stretch(line :: Frame, middle(left[i], true), middle(right[i], false))
				Kit.rim(left[i], C.bright)
				Kit.rim(right[i], C.bright)
				line, held = nil, nil
				joined[i] = true
				count += 1
				Audio.play("Coin")
				if count == #WIRES then
					done()
				end
			end

			for isRight, order in { [false] = { 1, 2, 3, 4 }, [true] = jumbled(#WIRES) } :: any do
				for row, i in order do
					local plug = Kit.new("TextButton", {
						Name = `{if isRight then "Socket" else "Wire"}{i}`,
						Parent = body,
						Position = UDim2.fromOffset(if isRight then BODY_WIDE - 100 else 0, (row - 1) * 66 + 8),
						Size = UDim2.fromOffset(100, 48),
						BackgroundColor3 = WIRES[i][1],
						ZIndex = 4,
					})
					Kit.skin(plug, { rim = C.edge })
					Kit.label({
						Parent = plug,
						Text = WIRES[i][2],
						Size = UDim2.fromScale(1, 1),
						TextSize = 26,
						Font = Kit.Black,
						Outline = 2,
						TextXAlignment = CENTRE,
						ZIndex = 5,
					})
					if isRight then
						right[i] = plug
						plug.Activated:Connect(function()
							join(i)
						end)
					else
						left[i] = plug
						plug.InputBegan:Connect(function(input)
							if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
								take(i)
							end
						end)
						plug.Activated:Connect(function(input)
							if input.UserInputType == Enum.UserInputType.Gamepad1 then
								take(i)
							end
						end)
					end
				end
			end

			-- the loose end follows the pointer, and letting go over a socket plugs it in
			local function place(at: Vector3): Vector2
				local scale = body.AbsoluteSize.X / BODY_WIDE
				return (Vector2.new(at.X, at.Y) - body.AbsolutePosition) / math.max(scale, 0.01)
			end
			local moved = UserInputService.InputChanged:Connect(function(input)
				if held and line and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
					local to = place(input.Position)
					stretch(line, middle(left[held], true), Vector2.new(math.clamp(to.X, 0, BODY_WIDE), math.clamp(to.Y, 0, BODY_TALL)))
				end
			end)
			local ended = UserInputService.InputEnded:Connect(function(input)
				if held and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
					local at = place(input.Position)
					for i, socket in right do
						local p = socket.Position
						if at.X > p.X.Offset - 26 and at.Y > p.Y.Offset - 8 and at.Y < p.Y.Offset + 56 then
							join(i)
							return
						end
					end
				end
			end)
			body.Destroying:Connect(function()
				moved:Disconnect()
				ended:Disconnect()
			end)
			return nil
		end,
		press = nil,
		release = nil,
	}
end

-- Bolts -------------------------------------------------------------------------------------------
local BOLTS = 3

local function bolts(): Job
	local job: Job
	local tighten = function() end
	job = {
		name = "Tighten the bolts",
		hint = "Stop the needle in the green",
		build = function(body, done)
			local wheel = holder(body, 22, 8, 210, 210)
			Kit.icon(wheel, "tyre", 0, 0, 210)
			local nuts = {}
			for i = 1, BOLTS do
				local a = (i - 1) / BOLTS * math.pi * 2 - math.pi / 2
				nuts[i] = Kit.new("Frame", {
					Parent = wheel,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, math.cos(a) * 44, 0.5, math.sin(a) * 44),
					Size = UDim2.fromOffset(34, 34),
					BackgroundColor3 = C.raised,
					ZIndex = 4,
				}, { Kit.corner(17), Kit.stroke(C.black, 3) })
				Kit.new("Frame", {
					Parent = nuts[i],
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(20, 5),
					BackgroundColor3 = C.black,
					ZIndex = 5,
				}, { Kit.corner(2) })
			end
			local x, w = 270, BODY_WIDE - 280
			local track = Kit.new(
				"Frame",
				{ Parent = body, Position = UDim2.fromOffset(x, 62), Size = UDim2.fromOffset(w, 40), BackgroundColor3 = C.line },
				{ Kit.corner(8), Kit.stroke(C.edge, 2) }
			)
			local zone = Kit.new(
				"Frame",
				{ Name = "Zone", Parent = track, Size = UDim2.fromScale(0.2, 1), BackgroundColor3 = C.accent, ZIndex = 2 },
				{ Kit.corner(6) }
			)
			local needle = Kit.new(
				"Frame",
				{ Name = "Needle", Parent = track, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, 8, 1, 18), BackgroundColor3 = C.text, ZIndex = 3 },
				{ Kit.corner(4), Kit.stroke(C.black, 2) }
			)
			local tight, share, from, clock, resting = 0, 0.24, 0.5, 0, 0
			local function aim()
				share = 0.25 - tight * 0.04
				from = 0.08 + math.random() * (0.84 - share)
				zone.Position, zone.Size = UDim2.fromScale(from, 0), UDim2.fromScale(share, 1)
			end
			aim()
			nuts[1].BackgroundColor3 = C.amber
			tighten = function()
				if tight >= BOLTS or resting > 0 then
					return
				end
				resting = 0.35
				local at = needle.Position.X.Scale
				if at >= from - 0.012 and at <= from + share + 0.012 then
					tight += 1
					nuts[tight].BackgroundColor3 = C.bright
					Kit.tween(nuts[tight], 0.35, { Rotation = 180 })
					Kit.pop(nuts[tight], 1.4, 1, 0.35)
					Audio.play("Coin")
					if tight == BOLTS then
						done()
						return
					end
					nuts[tight + 1].BackgroundColor3 = C.amber
					aim()
				else
					resting = 0.7 -- so that mashing the button is slower than looking
					Audio.play("Late", 0.6, 1.4)
					shaken(track)
				end
			end
			Kit.button({
				Name = "Tighten",
				Parent = body,
				Key = "Space",
				Text = "Tighten",
				Position = UDim2.fromOffset(x, 138),
				Size = UDim2.fromOffset(w, 62),
				TextSize = 28,
				BackgroundColor3 = C.orange,
			}, function()
				tighten()
			end)
			return function(dt)
				resting = math.max(0, resting - dt)
				if resting == 0 and tight < BOLTS then
					clock += dt * (2.5 + tight * 0.5)
				end
				needle.Position = UDim2.fromScale(0.5 + 0.48 * math.sin(clock), 0.5)
			end
		end,
		press = function()
			tighten()
		end,
		release = nil,
	}
	return job
end

-- Coolant -----------------------------------------------------------------------------------------
local function coolant(): Job
	local pouring, finished = false, false
	local let = function() end
	return {
		name = "Top up the coolant",
		hint = "Hold to pour, let go in the green",
		build = function(body, done)
			local low = 0.6 + math.random() * 0.18
			local high = low + 0.13
			local tank = Kit.new(
				"Frame",
				{ Parent = body, Position = UDim2.fromOffset(74, 4), Size = UDim2.fromOffset(140, 226), BackgroundColor3 = C.line, ClipsDescendants = true },
				{ Kit.corner(14), Kit.stroke(C.edge, 4) }
			)
			local fill = Kit.new("Frame", {
				Name = "Coolant",
				Parent = tank,
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.fromScale(1, 0),
				BackgroundColor3 = C.blue,
				ZIndex = 2,
			}, { Kit.corner(8) })
			local band = Kit.new("Frame", {
				Name = "Band",
				Parent = tank,
				Position = UDim2.fromScale(0, 1 - high),
				Size = UDim2.fromScale(1, high - low),
				BackgroundColor3 = C.accent,
				BackgroundTransparency = 0.35,
				ZIndex = 3,
			})
			for _, y in { 0, 1 } do
				Kit.new("Frame", {
					Parent = band,
					AnchorPoint = Vector2.new(0, y),
					Position = UDim2.fromScale(0, y),
					Size = UDim2.new(1, 0, 0, 3),
					BackgroundColor3 = C.bright,
					ZIndex = 4,
				})
			end
			local x, w = 270, BODY_WIDE - 280
			local word = Kit.label({
				Parent = body,
				Text = "",
				Position = UDim2.fromOffset(x, 40),
				Size = UDim2.fromOffset(w, 40),
				TextSize = 26,
				TextXAlignment = CENTRE,
			})
			local level, draining = 0, false
			let = function()
				if pouring and not finished then
					pouring = false
					if level >= low - 0.01 and level <= high + 0.01 then
						finished = true
						word.Text, word.TextColor3 = "Perfect!", C.bright
						done()
					elseif level < low then
						word.Text, word.TextColor3 = "A little more", C.amber
					end
				end
			end
			local button = Kit.button({
				Name = "Pour",
				Parent = body,
				Key = "Space",
				Text = "Hold to pour",
				Position = UDim2.fromOffset(x, 110),
				Size = UDim2.fromOffset(w, 76),
				TextSize = 28,
				BackgroundColor3 = C.blue,
			}, function() end)
			button.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					pouring = true
				end
			end)
			local ended = UserInputService.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					let()
				end
			end)
			body.Destroying:Connect(function()
				ended:Disconnect()
			end)
			return function(dt)
				if finished then
					return
				elseif draining then
					level = math.max(0, level - dt * 1.4)
					draining = level > 0.15
				elseif pouring then
					level += dt * (0.32 + level * 0.3)
					if level > high + 0.06 then
						draining, pouring = true, false
						word.Text, word.TextColor3 = "Too much!", C.red
						Audio.play("Late", 0.6, 1.4)
						shaken(tank)
					end
				end
				fill.Size = UDim2.fromScale(1, math.min(level, 1))
			end
		end,
		press = function()
			pouring = true
		end,
		release = function()
			let()
		end,
	}
end

-- The window --------------------------------------------------------------------------------------
local open = false
local round = 0 -- so a job from a closed window can never act on the next one
local current: Job? = nil
local step: ((number) -> ())? = nil

function Repair.isOpen(): boolean
	return open
end

function Repair.start()
	local gui = Kit.screen("Repair", 22)
	local shade = Kit.shade(gui, 0.55)
	shade.Visible = false
	local panel = Kit.new("Frame", {
		Name = "Panel",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDE, TALL),
		BackgroundColor3 = C.bg,
		Visible = false,
		Active = true,
	}, { Kit.windowScale() })
	Kit.skin(panel, { rim = C.orange })

	local function leave()
		if open then
			Net.call("BreakdownDone", false)
		end
	end
	Kit.header(panel, "wrench", "Roadside repair", HEAD, leave)
	local task_ = Kit.label({
		Parent = panel,
		Name = "Job",
		Text = "",
		Font = Kit.Black,
		Position = UDim2.fromOffset(24, HEAD + 18),
		Size = UDim2.fromOffset(430, 30),
		TextSize = 26,
	})
	local hint = Kit.label({
		Parent = panel,
		Text = "",
		Position = UDim2.fromOffset(24, HEAD + 48),
		Size = UDim2.fromOffset(430, 22),
		TextSize = 18,
		TextColor3 = C.muted,
	})
	local lights: { Frame } = {}
	for i = 1, 2 do
		lights[i] = Kit.new("Frame", {
			Parent = panel,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -26 - (2 - i) * 58, 0, HEAD + 28),
			Size = UDim2.fromOffset(50, 12),
			BackgroundColor3 = C.line,
		}, { Kit.corner(6), Kit.stroke(C.edge, 1.5) })
	end
	local body: Frame? = nil

	local function close()
		if not open then
			return
		end
		open, current, step = false, nil, nil
		round += 1
		panel.Visible, shade.Visible = false, false
		if body then
			body:Destroy()
			body = nil
		end
		GuiService.SelectedObject = nil
		Kit.panel("Repair", false)
		Store.set("Repairing", false)
	end

	local function show()
		if open then
			return
		end
		open = true
		round += 1
		local mine = round
		Store.set("Repairing", true) -- the car brakes by itself, see DriveController
		Kit.panel("Repair", true)
		panel.Visible, shade.Visible = true, true
		Kit.pop(panel, 0.9, 1, 0.3)
		for _, light in lights do
			light.BackgroundColor3 = C.line
		end
		local makers = { wires, bolts, coolant }
		table.remove(makers, math.random(#makers))
		if math.random() < 0.5 then
			makers[1], makers[2] = makers[2], makers[1]
		end
		local function run(i: number)
			if body then
				body:Destroy()
			end
			local job = makers[i]()
			local page = holder(panel, 24, HEAD + 86, BODY_WIDE, BODY_TALL)
			page.Name = "Body"
			body = page
			task_.Text, hint.Text = job.name:upper(), job.hint
			lights[i].BackgroundColor3 = C.orange
			current = job
			step = job.build(page, function()
				current = nil
				lights[i].BackgroundColor3 = C.bright
				Audio.play("StepDone")
				if i == 1 then
					Net.track("Repaired")
				end
				task.wait(0.55)
				if round ~= mine then
					return
				elseif i < #makers then
					run(i + 1)
				else
					step = nil
					task_.Text, hint.Text = "ALL FIXED!", "Off they go"
					Kit.burst(page)
					task.wait(0.7)
					if round == mine then
						local ok, message = Net.call("BreakdownDone", true)
						if not ok and round == mine then -- the server closes the window by saying the breakdown is over
							if message then
								Toasts.notice(tostring(message), nil, "warn")
							end
							leave()
						end
					end
				end
			end)
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = page:FindFirstChildWhichIsA("TextButton")
			end
		end
		run(1)
	end

	-- the offer beside the road ----------------------------------------------------------------------
	local asking = false
	local function help()
		if asking or open then
			return
		end
		asking = true
		local ok, message = Net.call("HelpBreakdown")
		asking = false
		if not ok and message then
			Toasts.notice(tostring(message), nil, "warn")
		end
	end
	local offer = Kit.button({
		Name = "Help",
		Parent = gui,
		Icon = "wrench",
		Key = "E",
		Text = "Help",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if Kit.touch then -90 else -110),
		Size = UDim2.fromOffset(330, 58),
		TextSize = 26,
		BackgroundColor3 = C.orange,
		Visible = false,
	}, help)
	Kit.scale().Parent = offer

	local told = false
	Store.on("Breakdown", function(b)
		if not b then
			told = false
			close()
		elseif b.helping then
			show()
		else
			offer.Text = `Help out +{Format.money(b.cash)}`
			close()
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		if open and step then
			step(math.min(dt, 0.05))
		end
		local b = Store.get("Breakdown")
		local away = if b then Stranded.distance() else math.huge
		if b and not told and away < Config.Notice then
			told = true
			Audio.play("Notify")
			Toasts.notice("Breakdown ahead", `Stop and help for {Format.money(b.cash)}. Your clock will wait`, nil, "wrench")
		end
		offer.Visible = b and not b.helping and away < Config.Near and DriveController.ride ~= nil and not Kit.panelOpen() or false
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		local key = input.KeyCode
		if offer.Visible and not processed and (key == Enum.KeyCode.E or key == Enum.KeyCode.DPadUp) then
			help()
		elseif open and current and current.press and (key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonX) then
			current.press()
		elseif open and not processed and (key == Enum.KeyCode.Backspace or key == Enum.KeyCode.ButtonB) then
			leave()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if open and current and current.release and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonX) then
			current.release()
		end
	end)
end

return Repair
