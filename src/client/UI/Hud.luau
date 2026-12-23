--!strict
-- Always-on information: cash, level, active delivery, speed, nitro, events, raid meter and hints.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CareerConfig = require(Shared.CareerConfig)
local DeliveryConfig = require(Shared.DeliveryConfig)
local EventConfig = require(Shared.EventConfig)
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local Goals = require(Shared.Goals)
local RoadNetwork = require(Shared.RoadNetwork)
local TutorialConfig = require(Shared.TutorialConfig)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local C = Kit.Color

local Hud = {}

local function pill(props: { [string]: any }, children: { Instance }): Frame
	props.BackgroundColor3 = C.bg
	props.BackgroundTransparency = 0.12
	local frame = Kit.new("Frame", props, children)
	Kit.corner(14).Parent = frame
	return frame
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

function Hud.start()
	local gui = Kit.screen("Hud", 10)
	local top = 12 + Kit.topInset()

	-- cash + level ---------------------------------------------------------------------------
	local cash = Kit.label({ Text = "£0", Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 28), TextSize = 26, Font = Kit.Black })
	local level = Kit.label({ Text = "Level 1", Position = UDim2.fromOffset(16, 37), Size = UDim2.new(0.6, 0, 0, 14), TextSize = 12, TextColor3 = C.muted })
	local streak = Kit.label({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 37), Size = UDim2.new(0.4, 0, 0, 14), TextSize = 12, TextColor3 = C.amber, TextXAlignment = Enum.TextXAlignment.Right })
	local xpBar, xpFill = Kit.bar({ Position = UDim2.new(0, 16, 0, 56), Size = UDim2.new(1, -30, 0, 5) }, C.accent)
	local boost = Kit.label({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Size = UDim2.fromOffset(90, 16), TextSize = 13, TextColor3 = C.blue, TextXAlignment = Enum.TextXAlignment.Right })
	local goalText = Kit.label({ Name = "Goal", Text = "", Position = UDim2.fromOffset(16, 66), Size = UDim2.new(1, -30, 0, 14), TextSize = 11, RichText = true, TextTruncate = Enum.TextTruncate.AtEnd })
	local goalBar, goalFill = Kit.bar({ Position = UDim2.new(0, 16, 0, 84), Size = UDim2.new(1, -30, 0, 4) }, C.amber)
	pill({ Name = "Wallet", Position = UDim2.fromOffset(14, top), Size = UDim2.fromOffset(196, 96), Parent = gui }, { cash, level, streak, boost, xpBar, goalText, goalBar, Kit.scale() })

	local boostEnds = 0
	Store.on("Rewards", function(rewards)
		boostEnds = now() + rewards.boostLeft
	end)
	task.spawn(function()
		while true do
			local left = boostEnds - now()
			boost.Text = if left > 0 then `2x  {Format.time(left)}` else ""
			task.wait(0.5)
		end
	end)

	local shown = 0
	local wasReady: boolean? = nil
	Store.on("Profile", function(p)
		level.Text = `{CareerConfig.rank(p.level).icon} Level {p.level}`
		local goal = Goals.next(p)
		goalText.Text = if goal.ready then `<font color="#F7BE48">{goal.icon} {goal.text}</font>` elseif goal.money then `{goal.icon} {goal.text}  <font color="#9CA7BA">{Format.money(goal.need - goal.have)} to go</font>` else `{goal.icon} {goal.text}`
		Kit.tween(goalFill, 0.6, { Size = UDim2.fromScale(math.clamp(goal.have / goal.need, 0, 1), 1) })
		if goal.ready and wasReady == false then
			Audio.play("StepDone")
			require(script.Parent.Toasts).notice(`{goal.icon} {goal.text}`, "You have saved enough. Visit Rush Motors", "good")
		end
		wasReady = goal.ready
		streak.Text = if p.streak > 0 then `🔥 {p.streak}` else ""
		Kit.tween(xpFill, 0.5, { Size = UDim2.fromScale(math.clamp(p.xpInto / p.xpNeeded, 0, 1), 1) })
		local from = shown
		shown = p.cash
		for i = 1, 14 do
			if shown ~= p.cash then
				return
			end
			cash.Text = Format.money(from + (p.cash - from) * i / 14)
			task.wait(1 / 40)
		end
	end)

	-- active delivery ------------------------------------------------------------------------
	local icon = Kit.new("TextLabel", { BackgroundTransparency = 0, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(44, 44), TextSize = 23 }, { Kit.corner(11) })
	local heading = Kit.label({ Position = UDim2.fromOffset(64, 10), Size = UDim2.new(1, -172, 0, 20), TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd })
	local detail = Kit.label({ Position = UDim2.fromOffset(64, 32), Size = UDim2.new(1, -172, 0, 18), TextSize = 13, Font = Kit.Medium, TextColor3 = C.muted, TextTruncate = Enum.TextTruncate.AtEnd })
	local timer = Kit.label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), Size = UDim2.fromOffset(92, 26), TextSize = 23, Font = Kit.Black, TextXAlignment = Enum.TextXAlignment.Right })
	local distance = Kit.label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 34), Size = UDim2.fromOffset(92, 16), TextSize = 13, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right })
	local timeBar, timeFill = Kit.bar({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -7), Size = UDim2.new(1, -20, 0, 4) }, C.accent)
	local card = pill({ Name = "Delivery", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top), Size = UDim2.fromOffset(410, 72), Visible = false, Parent = gui },
		{ icon, heading, detail, timer, distance, timeBar, Kit.scale() })

	-- town event -----------------------------------------------------------------------------
	local eventLabel = Kit.label({ Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -72, 0, 18), TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd })
	local eventTime = Kit.label({ Name = "Time", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 7), Size = UDim2.fromOffset(60, 18), TextSize = 14, TextColor3 = C.amber, TextXAlignment = Enum.TextXAlignment.Right })
	local eventBody = Kit.label({ Name = "Body", Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -24, 0, 14), TextSize = 11, Font = Kit.Medium, TextColor3 = C.muted, TextTruncate = Enum.TextTruncate.AtEnd })
	local eventGoal = Kit.label({ Name = "Progress", Position = UDim2.fromOffset(12, if Kit.touch then 25 else 43), Size = UDim2.new(1, -24, 0, 14), TextSize = 11 })
	local eventBar, eventFill = Kit.bar({ Position = UDim2.new(0, 12, 0, if Kit.touch then 42 else 60), Size = UDim2.new(1, -24, 0, 5) }, C.amber)
	local eventPill = pill({ Name = "TownEvent", AnchorPoint = Vector2.new(if Kit.touch then 1 else 0, 0),
		-- on desktop this stays clear of Roblox's player list
		Position = if Kit.touch then UDim2.new(1, -14, 0, top) else UDim2.fromOffset(14, top + 106), Size = UDim2.fromOffset(264, 72), Visible = false, Parent = gui },
		{ eventLabel, eventTime, eventBody, eventGoal, eventBar, Kit.stroke(C.amber, 1.5, 0.3), Kit.scale() })

	-- raid -----------------------------------------------------------------------------------
	local raidText = Kit.label({ Position = UDim2.fromOffset(16, 7), Size = UDim2.new(1, -32, 0, 18), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center })
	local raidBar, raidFill = Kit.bar({ Position = UDim2.new(0, 16, 0, 30), Size = UDim2.new(1, -32, 0, 8) }, C.red)
	local raidPill = pill({ Name = "Raid", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top + 82), Size = UDim2.fromOffset(330, 48), Visible = false, Parent = gui },
		{ raidText, raidBar, Kit.stroke(C.red, 2, 0.1), Kit.scale() })

	-- speed + nitro ----------------------------------------------------------------------------
	local speedText = Kit.label({ Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, -62, 0, 50), TextSize = 46, Font = Kit.Black, TextXAlignment = Enum.TextXAlignment.Right, Text = "0" })
	local mph = Kit.label({ Text = "mph", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 30), Size = UDim2.fromOffset(40, 18), TextSize = 14, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right })
	local nitroBar, nitroFill = Kit.bar({ Position = UDim2.new(0, 16, 0, 60), Size = UDim2.new(1, -32, 0, 8) }, C.blue)
	local nitroLabel = Kit.label({ Text = if Kit.touch then "NITRO" else "NITRO  ·  SHIFT", Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 0, 12), TextSize = 10, TextColor3 = C.muted })
	local speedo = pill({
		Name = "Speed", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(176, 90), Visible = false, Parent = gui,
		Position = if Kit.touch then UDim2.new(1, -14, 1, -196) else UDim2.new(1, -14, 1, -14),
	}, { speedText, mph, nitroBar, nitroLabel, Kit.scale() })

	-- hint -----------------------------------------------------------------------------------
	local hint = Kit.label({ Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 1), TextSize = 15, RichText = true, TextXAlignment = Enum.TextXAlignment.Center })
	local hintPill = pill({ Name = "Hint", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if Kit.touch then -20 else -28), Size = UDim2.fromOffset(430, 38), Parent = gui }, { hint, Kit.scale() })

	Store.on("Delivery", function(d)
		card.Visible = d ~= false
		if not d then
			return
		end
		local t = DeliveryConfig.Types[d.job.type]
		local target = RoadNetwork.LocationById[d.target]
		icon.Text = t.icon
		icon.BackgroundColor3 = t.color
		if d.stage == "ToPickup" then
			heading.Text = `Collect {d.job.item:lower()}`
			detail.Text = target.name
		else
			local many = #d.job.dropoffs > 1
			heading.Text = if many then `Drop {d.stop} of {#d.job.dropoffs}` else `Deliver {d.job.item:lower()}`
			detail.Text = target.name .. (if t.fragile then `  ·  {math.floor(d.integrity * 100)}% intact` else "")
		end
	end)

	local lastTick = 0
	RunService.Heartbeat:Connect(function()
		local d = Store.get("Delivery")
		if d then
			if d.loading then
				distance.Text = if d.stage == "ToPickup" then "Loading…" else "Unloading…"
			else
				distance.Text = Format.distance(Navigator.distance)
			end
			if d.deadline then
				local left = d.deadline - now()
				timer.Text = if left >= 0 then Format.time(left) else "Late"
				local f = math.clamp(left / d.job.timeLimit, 0, 1)
				timeFill.Size = UDim2.fromScale(f, 1)
				local color = if f > 0.4 then C.accent elseif f > 0.15 then C.amber else C.red
				timeFill.BackgroundColor3 = color
				timer.TextColor3 = if f > 0.4 then C.text else color
				if left > 0 and left < 10 and math.ceil(left) ~= lastTick then
					lastTick = math.ceil(left)
					Audio.play("Tick")
				end
			else
				timer.Text = Format.money(d.job.payment)
				timer.TextColor3 = C.accent
				timeFill.Size = UDim2.fromScale(0, 1)
			end
		end

		local event = Store.get("TownEvent")
		local coming = Store.get("NextEvent")
		local learningNow = Store.get("Tutorial")
		local running = event and event.endsAt > now()
		local soon = not running and coming and coming.at - now() < EventConfig.Announce and coming.at > now()
		-- one thing at a time: nothing here until the tutorial is done
		eventPill.Visible = (running or soon) and not (learningNow and learningNow.step < TutorialConfig.Done) or false
		if eventPill.Visible then
			eventBody.Visible, eventGoal.Visible, eventBar.Visible = running and not Kit.touch, running, running
			eventPill.Size = UDim2.fromOffset(264, if not running then 32 elseif Kit.touch then 52 else 72) -- phones leave out the explanation; it is on the Jobs page
			if running then
				local count = event.together or event.mine
				eventLabel.Text = `{event.icon} {event.title}`
				eventBody.Text = event.body
				eventTime.Text = Format.time(event.endsAt - now())
				eventGoal.Text = if event.won then "✅ Prize won!" else `{count} / {event.goal} {event.unit}` .. (if event.together then "  ·  as a town" else "")
				eventGoal.TextColor3 = if event.won then C.accent else C.text
				eventFill.Size = UDim2.fromScale(math.clamp(count / event.goal, 0, 1), 1)
			else
				eventLabel.Text = `Next: {coming.icon} {coming.title}`
				eventTime.Text = Format.time(coming.at - now())
			end
		end

		local raid = Store.get("Raid")
		raidPill.Visible = raid and not raid.over or false
		if raidPill.Visible then
			local waiting = raid.startsAt > now()
			raidText.Text = if waiting then "🚨 Raiders incoming!" else `🚨 Lose the raiders!  {Format.time(raid.endsAt - now())}`
			raidFill.Size = UDim2.fromScale(raid.meter, 1)
		end

		local ride = DriveController.ride
		speedo.Visible = ride ~= nil
		if ride then
			speedText.Text = tostring(math.floor(math.abs(DriveController.telemetry.forwardSpeed) * GameConfig.SpeedDisplayFactor + 0.5))
			nitroFill.Size = UDim2.fromScale(DriveController.nitro, 1)
			nitroFill.BackgroundColor3 = if DriveController.nitroActive then C.amber else C.blue
		end

		-- one line of guidance, only while it is useful
		local text = ""
		local profile = Store.get("Profile")
		local novice = profile and profile.deliveries < 3
		local learning = Store.get("Tutorial")
		if learning and learning.step < TutorialConfig.Done then
			text = "" -- Dot is already talking
		elseif not ride then
			text = if Kit.touch then "Tap your car to drive" else "Walk to your car and press <b>E</b> to drive"
		elseif d and d.stage == "ToPickup" and novice then
			text = "Follow the arrows and stop inside the ring to load up"
		elseif d and novice then
			text = "Beat the clock for a speed tip. Stop in the green ring"
		elseif not d and novice then
			text = if Kit.touch then "Open 📱 <b>Jobs</b> and accept a delivery" else "Press <b>Q</b> and accept a delivery"
		end
		hintPill.Visible = text ~= ""
		hint.Text = text
	end)

	local alarmFor = 0
	-- near-miss callout
	local miss = Kit.label({
		Name = "NearMiss", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.fromOffset(300, 40), TextSize = 26, Font = Kit.Black,
		TextColor3 = C.blue, TextTransparency = 1, TextXAlignment = Enum.TextXAlignment.Center, Parent = gui,
	})
	local missStroke = Kit.new("UIStroke", { Color = C.bg, Thickness = 3, Transparency = 1, Parent = miss })
	Kit.scale().Parent = miss
	Store.on("NearMiss", function(combo)
		miss.Text = if combo > 1 then `Near miss x{combo}!` else "Near miss!"
		miss.TextTransparency, missStroke.Transparency = 0, 0
		Kit.tween(miss, 1.1, { TextTransparency = 1 })
		Kit.tween(missStroke, 1.1, { Transparency = 1 })
	end)

	Store.on("Raid", function(raid)
		if not raid.over and raid.meter == 0 and raid.startsAt > now() and alarmFor ~= raid.startsAt then
			alarmFor = raid.startsAt
			Audio.play("Alarm")
		end
		if raid.over == "escaped" then
			Audio.play("Purchase")
			require(script.Parent.Toasts).notice("Raiders lost!", "Escape bonus added to this delivery", "good")
		elseif raid.over == "stolen" then
			Audio.play("Late")
			require(script.Parent.Toasts).notice("They grabbed part of the load", "Deliver the rest for reduced pay", "bad")
		end
	end)
end

return Hud
