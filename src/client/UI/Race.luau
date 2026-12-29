--!strict
--[[
	What a racer sees (server: RaceService, our own car: Drive/RaceRun). A board with place, lap and time in the spot of the
	delivery, the countdown, a warning when going the wrong way, and after the finish the result over the picture from
	the grandstand. Menus stay shut until it is over. The screen goes dark while the player is taken there and back.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local Format = require(Shared.Format)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Net = require(script.Parent.Parent.Net)
local RaceRun = require(script.Parent.Parent.Drive.RaceRun)
local Store = require(script.Parent.Parent.Store)
local DailyRewards = require(script.Parent.DailyRewards)
local Garage = require(script.Parent.Garage)
local Gifts = require(script.Parent.Gifts)
local Kit = require(script.Parent.Plate)
local MapScreen = require(script.Parent.MapScreen)
local Maps = require(script.Parent.Maps)
local Personal = require(script.Parent.Personal)
local Phone = require(script.Parent.Phone)
local Results = require(script.Parent.Results)
local SettingsScreen = require(script.Parent.SettingsScreen)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Race = {}
local LAPS = EventConfig.Town.Race.laps
local KEEP = { "RaceDark", "Hud", "Minimap", "Controls", "Toasts", "Settings", "SettingsButton", "Takedown", "TakedownTip" } -- layers that stay during a race
local BARS = 0.11 -- of the height of the screen, above and below the picture
local ARRIVE = 12 -- the longest it stays dark, seconds
local CALL = 1.6 -- seconds that a new lap is called out

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function ordinal(n: number): string
	return n .. (if n == 1 then "st" elseif n == 2 then "nd" elseif n == 3 then "rd" else "th")
end

local function clock(seconds: number): string
	return string.format("%d:%04.1f", seconds // 60, math.floor(seconds % 60 * 10) / 10)
end

-- Everything off the screen but the layers named, Roblox's own as well. Returns a function that brings it all back.
local function bare(gui: ScreenGui, keep: { string }): () -> ()
	local hidden = Kit.hideScreens(gui, keep)
	local core = {}
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat } do
		if StarterGui:GetCoreGuiEnabled(kind) then
			table.insert(core, kind)
			StarterGui:SetCoreGuiEnabled(kind, false)
		end
	end
	return function()
		hidden()
		for _, kind in core do
			StarterGui:SetCoreGuiEnabled(kind, true)
		end
	end
end

function Race.start()
	local gui = Kit.screen("Race", 14)
	local shade = Kit.new("Frame", {
		Name = "Shade",
		Parent = Kit.screen("RaceDark", 95),
		Position = UDim2.fromOffset(-Kit.Bleed, 0),
		Size = UDim2.new(1, Kit.Bleed * 2, 1, 0),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
	})
	local function middle(props: { [string]: any }): TextLabel
		props.TextXAlignment = Enum.TextXAlignment.Center
		return Kit.label(props)
	end

	-- place, lap and time --------------------------------------------------------------------
	local PART = 146 -- width of each
	local board = Kit.block({
		Name = "Board",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(PART * 3 + 12, 78),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = Kit.Glass,
		Visible = false,
	}, { rim = C.orange })
	Kit.scale().Parent = board
	local values: { TextLabel } = {}
	for i, name in { "PLACE", "LAP", "TIME" } do
		local x = 6 + PART * (i - 1)
		middle({ Parent = board, Text = name, Position = UDim2.fromOffset(x, 9), Size = UDim2.fromOffset(PART, 16), TextSize = 15, TextColor3 = C.muted })
		values[i] = middle({
			Name = name,
			Parent = board,
			Text = "",
			Font = Kit.Black,
			Position = UDim2.fromOffset(x, 25),
			Size = UDim2.fromOffset(PART, 46),
			TextSize = 42,
		})
		if i > 1 then
			Kit.new("Frame", { Parent = board, Position = UDim2.fromOffset(x - 1, 16), Size = UDim2.new(0, 2, 1, -32), BackgroundColor3 = C.slate })
		end
	end
	local place, lap, time = values[1], values[2], values[3]
	local prize = middle({
		Name = "Prize",
		Parent = board,
		Text = "",
		Font = Kit.Black,
		Outline = 2,
		Position = UDim2.new(0, 0, 1, 5),
		Size = UDim2.new(1, 0, 0, 24),
		TextSize = 19,
	})

	-- 3, 2, 1 --------------------------------------------------------------------------------
	local count = middle({
		Name = "Count",
		Parent = gui,
		Text = "",
		Font = Kit.Black,
		Outline = 6,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(700, 180),
		TextSize = 170,
		Visible = false,
	})
	Kit.scale().Parent = count

	local wrong = Kit.block({
		Name = "WrongWay",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.33),
		Size = UDim2.fromOffset(330, 66),
		BackgroundColor3 = C.red,
		Visible = false,
	}, nil)
	Kit.scale().Parent = wrong
	middle({ Parent = wrong, Text = "WRONG WAY", Font = Kit.Black, Outline = 2.5, Size = UDim2.fromScale(1, 1), TextSize = 40 })

	-- giving up takes two presses
	local sure = 0
	local quit: TextButton
	quit = Kit.button({
		Name = "Leave",
		Parent = gui,
		Text = "Leave race",
		Size = if Kit.touch then UDim2.fromOffset(150, 44) else UDim2.fromOffset(Kit.Column, 38),
		TextSize = 18,
		BackgroundColor3 = C.slate,
		Visible = false,
	}, function()
		if os.clock() - sure > 3 then
			sure = os.clock()
			quit.Text, quit.BackgroundColor3 = "Really leave?", C.red
			task.delay(3, function()
				quit.Text, quit.BackgroundColor3 = "Leave race", C.slate
			end)
			return
		end
		local ok, message = Net.call("JoinRace", false)
		if not ok and message then
			Toasts.notice(tostring(message), nil, "warn")
		end
	end)
	Kit.scale().Parent = quit
	if not Kit.touch then
		Kit.dock(quit, 2) -- over the small map
	end
	Kit.onLayout(function(inset, scale)
		board.Position = UDim2.new(0.5, 0, 0, if Kit.touch then inset + 8 else 12)
		if Kit.touch then
			quit.Position = UDim2.fromOffset(16, inset + 12) -- where the money is otherwise
		end
		count.Position = UDim2.new(0.5, 0, 0.36, 20 * scale)
	end)

	-- the finish -----------------------------------------------------------------------------
	local bars: { Frame } = {}
	for i = 1, 2 do
		bars[i] = Kit.new("Frame", {
			Name = "Bar",
			Parent = gui,
			AnchorPoint = Vector2.new(0, i - 1),
			Position = UDim2.new(0, -Kit.Bleed, i - 1, 0),
			Size = UDim2.new(1, Kit.Bleed * 2, 0, 0),
			BackgroundColor3 = Color3.new(0, 0, 0),
		})
	end
	local flash = Kit.new("Frame", {
		Name = "Flash",
		Parent = gui,
		Position = UDim2.fromOffset(-Kit.Bleed, 0),
		Size = UDim2.new(1, Kit.Bleed * 2, 1, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		ZIndex = 4,
	})
	local result = Kit.new("Frame", {
		Name = "Result",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(700, 196),
		Visible = false,
		ZIndex = 3,
	}, { Kit.scale() })
	local function line(name: string, y: number, tall: number, color: Color3, outline: number): TextLabel
		return Kit.label({
			Name = name,
			Parent = result,
			Text = "",
			Font = Kit.Black,
			Outline = outline,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, tall),
			TextSize = tall * 0.96,
			TextColor3 = color,
		})
	end
	local heading, final, won = line("Heading", 0, 30, C.text, 2), line("Place", 26, 112, C.amber, 5), line("Won", 142, 52, C.cash, 3)
	Kit.tag(heading, "flag", 34)

	local uncover: (() -> ())? = nil
	local function cinema() -- nothing but the picture, between two black bars
		uncover = uncover or bare(gui, { "RaceDark" })
		for _, bar in bars do
			Kit.tween(bar, 0.45, { Size = UDim2.new(1, Kit.Bleed * 2, BARS, 0) })
		end
	end

	local visit = 0
	local function showResult(r: any)
		visit += 1
		local mine = visit
		if r.timeUp then
			cinema()
		else
			task.wait(0.45) -- the picture first
		end
		if mine ~= visit then
			return
		end
		heading.Text = if r.timeUp then "TIME IS UP" else `{LAPS} LAPS IN {clock(r.seconds)}`
		final.Text = `{ordinal(r.place):upper()} PLACE`
		final.TextColor3 = if r.place <= 3 then C.amber else C.text
		won.Text = ""
		result.Visible = true
		local home = UDim2.new(0, if Kit.touch then 70 else 64, 1 - BARS, -14)
		result.Position = home - UDim2.fromOffset(760, 0)
		Kit.tween(result, 0.5, { Position = home })
		Audio.play(if r.place <= 3 then "Fanfare" elseif r.timeUp then "Late" else "Complete")
		if r.place == 1 then
			Kit.burst(result)
		end
		task.wait(0.55)
		local extra = if r.xp > 0 then `+{r.xp} XP` else ""
		if r.cash == 0 then
			won.Text, won.TextColor3 = extra, C.text
			return
		end
		won.TextColor3 = C.cash
		for i = 1, 16 do
			if mine ~= visit then
				return
			end
			won.Text = `+{Format.money(r.cash * i / 16)}   {extra}`
			if i % 3 == 1 then
				Audio.play("Coin", 0.7, 1 + i * 0.03)
			end
			task.wait(0.035)
		end
	end

	-- there and back -------------------------------------------------------------------------
	local on, trip = false, 0
	local restore: (() -> ())? = nil
	local function dark(yes: boolean, seconds: number)
		Kit.tween(shade, seconds, { BackgroundTransparency = if yes then 0 else 1 })
	end
	local function clear()
		visit += 1
		result.Visible = false
		for _, bar in bars do
			bar.Size = UDim2.new(1, Kit.Bleed * 2, 0, 0)
		end
		if uncover then
			uncover()
			uncover = nil
		end
	end
	local function enter()
		trip += 1
		local mine = trip
		Store.set("RaceResult", nil)
		for _, window in { DailyRewards, Garage, Maps, MapScreen, Results, Gifts, Personal, SettingsScreen, Phone } :: { any } do
			window.close()
		end
		dark(true, 0.35)
		task.wait(0.4)
		if mine ~= trip then
			return
		end
		clear()
		restore = restore or Kit.hideScreens(gui, KEEP)
		local til = os.clock() + ARRIVE
		while mine == trip and not RaceRun.placed and os.clock() < til do
			task.wait(0.1)
		end
		task.wait(0.4) -- the camera swings in behind the car
		if mine == trip then
			dark(false, 0.6)
		end
	end
	local function leave()
		trip += 1
		local mine = trip
		local til = os.clock() + 3
		while mine == trip and not (DriveController.ride and not DriveController.ride.chassis.Anchored) and os.clock() < til do
			task.wait(0.1)
		end
		if mine ~= trip then
			return
		end
		clear()
		if restore then
			restore()
			restore = nil
		end
		dark(false, 0.6)
	end
	Store.on("Race", function(me)
		local was = on
		on = not not me
		if on and not was then
			enter()
		elseif was and not on then
			leave()
		elseif on and me.stage == "Back" then
			trip += 1
			dark(true, 0.4)
		end
	end)
	Store.on("RaceResult", function(r)
		if r then
			showResult(r)
		end
	end)
	Store.on("Finish", function(filming)
		if filming then
			cinema()
			flash.BackgroundTransparency = 0.25
			Kit.tween(flash, 0.5, { BackgroundTransparency = 1 })
			Audio.play("Whoosh", 0.7, 0.8)
		elseif on then
			clear() -- the server did not agree, so it goes on
		end
	end)

	-- as it goes along -----------------------------------------------------------------------
	local shown, lastPlace, lastLap = "", 0, 1
	local call, callTil = "", 0
	RunService.Heartbeat:Connect(function()
		local me = Store.get("Race")
		local driving = not not me and (me.stage == "Grid" or me.stage == "Race") and not RaceRun.filming
		board.Visible, quit.Visible = driving, driving
		wrong.Visible = driving and me.stage == "Race" and RaceRun.wrong > 0.9
		if not driving then
			count.Visible, shown = false, ""
			lastPlace, lastLap = 0, 1
			return
		end
		local left = if me.startsAt then me.startsAt - now() else math.huge
		local field = Store.get("RaceField")
		place.Text = `{me.place}/{if field then #field.cars else me.place}`
		place.TextColor3 = if me.place <= #me.prizes then C.amber else C.text
		lap.Text = `{me.lap}/{LAPS}`
		time.Text = clock(math.max(0, -left))
		local pays = me.prizes[me.place]
		prize.Text = if pays then `{ordinal(me.place):upper()} PLACE WINS {Format.money(pays)}` else "THE FIRST THREE WIN CASH"
		prize.TextColor3 = if pays then C.cash else C.text
		prize.Visible = left <= 0 and not Store.get("TakedownShown") -- on a phone it would hide the starting lamps
		if me.stage == "Race" then
			if lastPlace ~= me.place then
				if lastPlace > me.place then
					Kit.pop(place, 1.35, 1, 0.35)
				end
				lastPlace = me.place
			end
			if me.lap > lastLap then
				Audio.play("Pickup")
				Kit.pop(lap, 1.35, 1, 0.35)
				call, callTil = if me.lap == LAPS then "FINAL LAP!" else `LAP {me.lap}`, os.clock() + CALL
			end
			lastLap = me.lap
		end

		local words = if left > EventConfig.Town.Race.countdown
			then ""
			elseif left > 3 then "GET READY"
			elseif left > 0 then tostring(math.ceil(left))
			elseif left > -1.1 then "GO!"
			elseif os.clock() < callTil then call
			else ""
		if words ~= shown then
			shown = words
			count.Text, count.Visible = words, words ~= ""
			count.TextSize = if #words > 3 then 72 else 150
			count.TextColor3 = if words == "GO!" then C.bright elseif left > 3 then C.text else C.amber
			if words == "GO!" then
				Audio.play("Event")
				Kit.pop(count, 0.5, 1.1, 0.3)
			elseif #words == 1 then
				Audio.play("Tick", 1.6, 0.8)
				Kit.pop(count, 1.5, 1, 0.35)
			elseif left < 0 then
				Kit.pop(count, 0.6, 1, 0.3)
			end
		end
	end)
end

return Race
