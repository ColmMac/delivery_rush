--!strict
--[[
	Settings: graphics, sound, game and the controls for whatever the player is holding. A small cog beside Roblox's own
	buttons opens it, with its key next to it: P, or D-pad left. What each setting does is in the module it belongs to: World/Quality, Audio,
	Drive/FollowCamera and Hud.
]]
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Audio = require(script.Parent.Parent.Audio)
local Quality = require(script.Parent.Parent.World.Quality)
local Settings = require(script.Parent.Parent.Settings)
local Store = require(script.Parent.Parent.Store)
local Cog = require(script.Parent.Cog)
local Kit = require(script.Parent.Plate)
local Results = require(script.Parent.Results)
local C = Kit.Color

local SettingsScreen = {}
local WIDE, TALL, GAP = 746, 73, 9 -- of a row
local CONTROL = 354 -- width of what is on the right of it
local HALF = 333 -- width of one control in the list of them
local TABS = { "Graphics", "Sound", "Game", "Controls" }
local GLYPHS = { "@bulb", "@siren", "@car", "@sliders" }
local LEVELS = { "High", "Medium", "Low" } -- Quality.level 0, 1 and 2

local window: any
local open = false
local current = 1
local pages: { Frame } = {}
local tabs: { TextButton } = {}
local slide: ((number) -> ())? = nil -- the slider being dragged

-- Controls ----------------------------------------------------------------------------------------
-- short words are drawn as key caps, longer ones as text
type Row = { string | { string } }
type Section = { title: string, rows: { Row } }
local KEYS: { [string]: { Section } } = {
	Keyboard = {
		{
			title = "On the road",
			rows = {
				{ "Drive", { "W" } },
				{ "Brake and reverse", { "S" } },
				{ "Steer", { "A", "D" } },
				{ "Drift", { "Space" } },
				{ "Nitro", { "Shift" } },
				{ "Horn", { "F" } },
				{ "Reset the car", { "R" } },
				{ "Look around", { "Hold right mouse button" } },
				{ "Help at a breakdown", { "E" } },
				{ "Time trial, at the line", { "T" } },
			},
		},
		{
			title = "Menus",
			rows = {
				{ "Jobs", { "N", "Q" } },
				{ "Garage", { "G" } },
				{ "Maps", { "M" } },
				{ "Goals", { "J" } },
				{ "Rewards", { "B" } },
				{ "Depot", { "H" } },
				{ "Shop", { "K" } },
				{ "Settings", { "P" } },
				{ "Road map", { "Click the small map" } },
				{ "Close a window", { "Backspace" } },
			},
		},
		{
			title = "In the garage",
			rows = {
				{ "Open a page", { "1", "2", "3", "4" } },
				{ "Change tab", { "Q", "E" } },
				{ "Choose", { "Left", "Right" } },
				{ "Turn the car", { "Z", "X" } },
				{ "Buy or fit", { "Enter" } },
				{ "Back", { "Backspace" } },
			},
		},
	},
	Gamepad = {
		{
			title = "On the road",
			rows = {
				{ "Drive", { "ButtonR2" } },
				{ "Brake and reverse", { "ButtonL2" } },
				{ "Steer", { "Left stick" } },
				{ "Look around", { "Right stick" } },
				{ "Drift", { "ButtonX" } },
				{ "Nitro", { "ButtonA" } },
				{ "Horn", { "Press the left stick" } },
				{ "Reset the car", { "D-pad down" } },
				{ "Help at a breakdown", { "D-pad up" } },
			},
		},
		{
			title = "Menus",
			rows = {
				{ "Jobs", { "ButtonY" } },
				{ "Maps", { "ButtonSelect" } },
				{ "Settings", { "D-pad left" } },
				{ "Close", { "ButtonB" } },
			},
		},
		{
			title = "In the garage",
			rows = {
				{ "Change tab", { "ButtonL1", "ButtonR1" } },
				{ "Choose", { "D-pad left or right" } },
				{ "Buy or fit", { "ButtonA" } },
				{ "Back", { "ButtonB" } },
			},
		},
	},
	Touch = {
		{
			title = "On the road",
			rows = {
				{ "Drive", { "Gas" } },
				{ "Brake and reverse", { "Brake" } },
				{ "Steer", { "<", ">" } },
				{ "Drift", { "Drift" } },
				{ "Nitro", { "Nitro" } },
				{ "Horn", { "Horn" } },
				{ "Reset the car", { "Reset" } },
				{ "Look around", { "Drag the screen" } },
				{ "Help at a breakdown", { "Tap Help out" } },
			},
		},
		{
			title = "Menus",
			rows = {
				{ "Jobs", { "Tap Choose a job" } },
				{ "Current job", { "Tap the track at the top" } },
				{ "Everything else", { "Buttons at the top" } },
				{ "Road map", { "Tap the small map" } },
				{ "Zoom the road map", { "Pinch" } },
				{ "Turn the car in the garage", { "Drag it" } },
			},
		},
	},
}
local DEVICES = { Keyboard = "Keyboard and mouse", Gamepad = "Controller", Touch = "Touch screen" }

-- What Roblox calls a button, and what is printed on it. PlayStation pads report names of their own.
local PRINTED = {
	ButtonA = "A",
	ButtonB = "B",
	ButtonX = "X",
	ButtonY = "Y",
	ButtonL1 = "LB",
	ButtonR1 = "RB",
	ButtonL2 = "LT",
	ButtonR2 = "RT",
	ButtonSelect = "View",
	ButtonCross = "Cross",
	ButtonCircle = "Circle",
	ButtonSquare = "Square",
	ButtonTriangle = "Triangle",
	ButtonTouchpad = "Touchpad",
	ButtonShare = "Share",
}
local SONY = { ButtonL1 = "L1", ButtonR1 = "R1", ButtonL2 = "L2", ButtonR2 = "R2" }

local function printed(button: string): string
	if button:sub(1, 6) ~= "Button" then
		return button
	end
	local function named(code: string): string
		local ok, name = pcall(function()
			return UserInputService:GetStringForKeyCode((Enum.KeyCode :: any)[code])
		end)
		return if ok and type(name) == "string" and name ~= "" then name else code
	end
	local name = named(button)
	return (if named("ButtonA") == "ButtonCross" then SONY[button] else nil) or PRINTED[name] or PRINTED[button] or button
end

-- What the player is using right now; plugging in a controller changes it
local function device(): string
	local preferred = (UserInputService :: any).PreferredInput
	if preferred == Enum.PreferredInput.Gamepad then
		return "Gamepad"
	elseif preferred == Enum.PreferredInput.Touch or (preferred == nil and Kit.touch) then
		return "Touch"
	end
	return "Keyboard"
end

-- One control in half of a section's plate: what it does, then its keys
local function control(plate: Frame, x: number, y: number, row: Row)
	Kit.label({
		Parent = plate,
		Text = (row[1] :: string):upper(),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(200, 36),
		TextSize = 16,
	})
	local right = x + HALF
	local keys = row[2] :: { string }
	for i = #keys, 1, -1 do
		local words = printed(keys[i])
		if #words > 9 then
			Kit.label({
				Parent = plate,
				Text = words,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromOffset(right, y),
				Size = UDim2.fromOffset(200, 36),
				TextSize = 15,
				TextColor3 = C.muted,
				TextXAlignment = Enum.TextXAlignment.Right,
			})
		else
			local cap = Kit.key(plate, words, 24, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromOffset(right, y + 18) })
			right -= cap.Size.X.Offset + 6
		end
	end
end

local function controlsPage(page: Frame)
	local list = Kit.scroller({ Parent = page, Size = UDim2.fromScale(1, 1) }, 10)
	local function render()
		Kit.clear(list)
		local kind = device()
		for i, section in KEYS[kind] do
			local lines = math.ceil(#section.rows / 2)
			local plate = Kit.block({
				Name = "Section",
				Parent = list,
				LayoutOrder = i,
				Size = UDim2.fromOffset(WIDE - 12, 46 + lines * 38),
			}, { cut = 16 })
			Kit.label({
				Parent = plate,
				Text = section.title:upper(),
				Font = Kit.Black,
				Outline = 2,
				Position = UDim2.fromOffset(22, 9),
				Size = UDim2.fromOffset(300, 28),
				TextSize = 22,
				TextColor3 = C.orange,
			})
			if i == 1 then
				Kit.label({
					Name = "Device",
					Parent = plate,
					Text = DEVICES[kind],
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -20, 0, 9),
					Size = UDim2.fromOffset(300, 28),
					TextSize = 16,
					TextColor3 = C.muted,
					TextXAlignment = Enum.TextXAlignment.Right,
				})
			end
			for k, row in section.rows do
				local side, down = (k - 1) % 2, (k - 1) // 2
				local x, y = 22 + side * (HALF + 24), 40 + down * 38
				control(plate, x, y, row)
				if down > 0 then -- a hairline between lines, like the receipt
					Kit.new("Frame", {
						Name = "Rule",
						Parent = plate,
						Position = UDim2.fromOffset(x, y - 1),
						Size = UDim2.fromOffset(HALF, 2), -- a single pixel can vanish when the window is scaled down
						BackgroundColor3 = C.edge,
						BackgroundTransparency = 0.6,
					})
				end
			end
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput" :: any):Connect(render)
	render()
end

-- Rows --------------------------------------------------------------------------------------------
local function row(page: Frame, index: number, icon: string, title: string, hint: string): (Frame, TextLabel)
	local plate = Kit.block({
		Name = `Row{index}`,
		Parent = page,
		Position = UDim2.fromOffset(4, 4 + (index - 1) * (TALL + GAP)),
		Size = UDim2.fromOffset(WIDE, TALL),
	}, { cut = 16 })
	Kit.icon(plate, icon, 20, (TALL - 48) / 2, 48)
	local left = 84
	local room = WIDE - CONTROL - 24 - left
	Kit.label({
		Parent = plate,
		Name = "Title",
		Text = title:upper(),
		Font = Kit.Black,
		Outline = 2,
		Position = UDim2.fromOffset(left, 10),
		Size = UDim2.fromOffset(room, 28),
		TextSize = 22,
	})
	local small = Kit.label({
		Parent = plate,
		Name = "Hint",
		Text = hint,
		Position = UDim2.fromOffset(left, 39),
		Size = UDim2.fromOffset(room, 20),
		TextSize = 15,
		TextColor3 = C.muted,
	})
	return plate, small
end

-- Buttons side by side, the chosen one lit
local function choice(plate: Frame, key: string, options: { any }, names: { string }?)
	local wide = (CONTROL - 6 * (#options - 1)) / #options
	wide = math.min(wide, 113)
	for i, option in options do
		local button = Kit.button({
			Name = `{key}{i}`,
			Parent = plate,
			Text = if names then names[i] else tostring(option),
			TextSize = 18,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14 - (#options - i) * (wide + 6), 0.5, 0),
			Size = UDim2.fromOffset(wide, 42),
			BackgroundColor3 = C.slate,
		}, function()
			Settings.set(key, option)
		end)
		Settings.on(key, function(value)
			button.BackgroundColor3 = if value == option then C.orange else C.slate
		end)
	end
end

-- Drag it, or press the ends for ten at a time
local function slider(plate: Frame, key: string)
	local function step(words: string, x: number, by: number)
		Kit.button({
			Name = `{key}{if by > 0 then "Up" else "Down"}`,
			Parent = plate,
			Text = words,
			TextSize = 24,
			Position = UDim2.new(1, x, 0.5, -18),
			Size = UDim2.fromOffset(36, 36),
			BackgroundColor3 = C.slate,
		}, function()
			Settings.set(key, math.clamp(Settings.get(key) + by, 0, 100))
		end)
	end
	step("-", -14 - CONTROL, -10)
	step("+", -14 - 92, 10)
	-- a tall clear button, so a thumb does not have to hit the thin bar
	local track = Kit.new("TextButton", {
		Name = `{key}Track`,
		Parent = plate,
		BackgroundTransparency = 1,
		Selectable = false,
		Position = UDim2.new(1, -14 - CONTROL + 52, 0, 4),
		Size = UDim2.new(0, CONTROL - 160, 1, -8),
	}) :: TextButton
	local _, fill = Kit.bar({ Parent = track, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 18) }, C.orange)
	local knob = Kit.new("Frame", {
		Name = "Knob",
		Parent = track,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = C.text,
		ZIndex = 3,
	}, { Kit.corner(26), Kit.stroke(C.black, 2) }) -- the dot on the delivery track
	local number = Kit.label({
		Parent = plate,
		Name = "Value",
		Position = UDim2.new(1, -66, 0, 0),
		Size = UDim2.new(0, 52, 1, 0),
		TextSize = 21,
		Font = Kit.Black,
		Outline = 2,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	Settings.on(key, function(value)
		fill.Size = UDim2.fromScale(value / 100, 1)
		knob.Position = UDim2.fromScale(value / 100, 0.5)
		number.Text = tostring(value)
	end)
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local function follow(x: number)
				local share = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
				Settings.set(key, math.floor(share * 100 + 0.5))
			end
			slide = follow
			follow(input.Position.X)
		end
	end)
end

local BUILD: { (Frame) -> () } = {
	function(page) -- graphics
		local plate, hint = row(page, 1, "bulb", "Graphics", "")
		choice(plate, Settings.Graphics, { "Auto", "Low", "Medium", "High" })
		local function explain()
			local chosen = Settings.get(Settings.Graphics)
			hint.Text = if chosen == "Auto"
				then `Adjusts to your device. Now: {LEVELS[Quality.level + 1]}`
				elseif chosen == "Low" then "Fastest: less traffic, light and rain"
				elseif chosen == "Medium" then "No shadows, fewer lamps and less rain"
				else "Everything on"
		end
		Settings.on(Settings.Graphics, explain)
		Quality.onChanged(explain)
		choice(row(page, 2, "chart", "Show frame rate", "Shown at the top of the screen"), "showFps", { true, false }, { "On", "Off" })
		Kit.label({
			Parent = page,
			Text = "Still slow? Turn down Graphics Quality in the Roblox menu as well.",
			Position = UDim2.fromOffset(10, 6 + 2 * (TALL + GAP)),
			Size = UDim2.fromOffset(WIDE - 36, 24),
			TextSize = 16,
			TextColor3 = C.muted,
		})
	end,
	function(page) -- sound
		slider(row(page, 1, "info", "Volume", "Everything in the game"), "volume")
		slider(row(page, 2, "phone", "Music", "Driving and chase music"), "Music")
		slider(row(page, 3, "car", "Cars and town", "Engines, crashes and weather"), "World")
		slider(row(page, 4, "gift", "Menus and rewards", "Clicks, alerts and prizes"), "Interface")
	end,
	function(page) -- game
		choice(row(page, 1, "truck", "Camera distance", "How far behind the car you are"), "camera", { "Close", "Normal", "Far" })
		choice(row(page, 2, "warn", "Camera shake", "Crashes, nitro and top speed"), "shake", { true, false }, { "On", "Off" })
		choice(row(page, 3, "gauge", "Speed", "Miles or kilometres per hour"), "units", { "MPH", "KM/H" })
		Kit.button({
			Name = "Defaults",
			Parent = row(page, 4, "refresh", "Start again", "Puts every setting back as it was"),
			Text = "Reset settings",
			TextSize = 20,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.fromOffset(232, 44),
			BackgroundColor3 = C.blue,
		}, Settings.reset)
	end,
	controlsPage,
}

-- The window ----------------------------------------------------------------------------------------
local function show(index: number)
	current = index
	slide = nil
	for i, page in pages do
		page.Visible = i == index
		tabs[i].BackgroundColor3 = if i == index then C.amber else C.slate
	end
end

function SettingsScreen.isOpen(): boolean
	return open
end

function SettingsScreen.close()
	if not open then
		return
	end
	open, slide = false, nil
	Kit.panel("Settings", false)
	window.close()
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(window.frame) then
		GuiService.SelectedObject = nil
	end
end

function SettingsScreen.open()
	if open or Store.get("Cutscene") or Store.get("GarageOpen") or Store.get("Repairing") or (Kit.panelOpen() and not Results.isOpen()) then
		return
	end
	Results.close()
	open = true
	Kit.panel("Settings", true)
	show(current)
	window.open()
	if device() == "Gamepad" then
		GuiService.SelectedObject = tabs[current]
	end
end

local function toggle()
	if open then
		SettingsScreen.close()
	else
		SettingsScreen.open()
	end
end

-- The cog in the free part of Roblox's top bar with the key that opens it, then the frame rate
local function corner()
	local gui = Kit.screen("SettingsButton", 11)
	gui.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	local button = Kit.new("TextButton", {
		Name = "Open",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0),
		Size = UDim2.new(0, 44, 1, 0), -- the whole height of the bar, for thumbs
	}) :: TextButton
	Cog.new(26, { Parent = button, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0) })
	Kit.press(button, toggle)
	local rate = Kit.label({
		Name = "Fps",
		Parent = gui,
		Text = "",
		Outline = 2,
		Size = UDim2.fromOffset(80, 20),
		TextSize = 17,
		Visible = false,
	})
	local function name()
		local old = button:FindFirstChild("Key")
		if old then
			old:Destroy()
		end
		local kind, wide = device(), 44
		if kind ~= "Touch" then
			local cap = Kit.key(button, if kind == "Gamepad" then "D-pad left" else "P", 20, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 41, 0.5, 0),
			})
			wide += cap.Size.X.Offset + 6
		end
		button.Size = UDim2.new(0, wide, 1, 0)
		-- clear of the level bar, which starts beside the cog on a computer and below it on a phone
		rate.Position = if kind == "Touch" then UDim2.new(0, wide + 12, 0.5, -10) else UDim2.new(0, 14, 1, -10)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput" :: any):Connect(name)
	name()

	local frames, elapsed = 0, 0
	Settings.on("showFps", function(on)
		rate.Visible, rate.Text = on, ""
		frames, elapsed = 0, 0
	end)
	RunService.PreRender:Connect(function(dt)
		if rate.Visible then
			frames += 1
			elapsed += dt
			if elapsed >= 0.5 then
				rate.Text = `{math.floor(frames / elapsed + 0.5)} FPS`
				frames, elapsed = 0, 0
			end
		end
	end)
end

function SettingsScreen.start()
	window = Kit.window(Kit.screen("Settings", 21), "Settings", SettingsScreen.close)
	window.icon.Visible = false
	Cog.new(46, { Parent = window.frame, Position = UDim2.fromOffset(24, 9), ZIndex = 3 })
	for i, name in TABS do
		tabs[i] = Kit.button({
			Name = `{name}Tab`,
			Parent = window.body,
			Icon = GLYPHS[i],
			Text = name,
			TextSize = 18,
			Position = UDim2.fromOffset(4 + (i - 1) * 188, 2),
			Size = UDim2.fromOffset(182, 36),
		}, function()
			show(i)
		end)
		pages[i] = Kit.new("Frame", {
			Name = name,
			Parent = window.body,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 46),
			Size = UDim2.new(1, 0, 1, -46),
		})
		BUILD[i](pages[i])
	end
	show(1)
	corner()

	UserInputService.InputChanged:Connect(function(input)
		if slide and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			slide(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if slide and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			slide = nil
			Audio.play("Click") -- to hear how loud it is now
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		local key = input.KeyCode
		-- B counts even while a button is selected
		if open and (key == Enum.KeyCode.ButtonB or (key == Enum.KeyCode.Backspace and not processed)) then
			SettingsScreen.close()
		elseif not processed and (key == Enum.KeyCode.P or (key == Enum.KeyCode.DPadLeft and not open)) then
			toggle()
		end
	end)
end

return SettingsScreen
