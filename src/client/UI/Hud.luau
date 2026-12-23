--!strict
-- Always-on information: cash, level, active delivery, speed, nitro, events and raid meter. Prompts are in Coach.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local GoalConfig = require(Shared.GoalConfig)
local RankConfig = require(Shared.RankConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local TutorialConfig = require(Shared.TutorialConfig)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Store = require(script.Parent.Parent.Store)
local Icons = require(script.Parent.Icons)
local DailyRewards = require(script.Parent.DailyRewards)
local Garage = require(script.Parent.Garage)
local Kit = require(script.Parent.Kit)
local Phone = require(script.Parent.Phone)
local C = Kit.Color

local Hud = {}

local function pill(props: { [string]: any }, children: { Instance }): Frame
	props.BackgroundColor3, props.BackgroundTransparency = C.bg, Kit.Glass
	local frame = Kit.block(props, 10)
	for _, child in children do
		child.Parent = frame
	end
	return frame
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

function Hud.start()
	local gui = Kit.screen("Hud", 10)

	-- cash + level ---------------------------------------------------------------------------
	local wide = if Kit.touch then 212 else Kit.Column
	local cash = Kit.label({ Text = "£0", Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -52, 1, 0), TextSize = 23, TextColor3 = C.cash })
	local note = Icons.new("@cash")
	note.AnchorPoint, note.Position = Vector2.new(0, 0.5), UDim2.new(0, 13, 0.5, 0)
	note.Size, note.ImageColor3 = UDim2.fromOffset(25, 25), C.cash
	local wallet = pill({ Name = "Wallet", Size = UDim2.fromOffset(wide, if Kit.touch then 36 else 42), Parent = gui }, { note, cash, Kit.scale() })
	Kit.fit(cash, wallet, 23)
	local level = Kit.label({ Text = "Level 1", Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.6, 0, 0, 18), TextSize = 16 })
	local streak = Kit.label({
		Text = "",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -13, 0, 6),
		Size = UDim2.fromOffset(60, 18),
		TextSize = 15,
		TextColor3 = C.amber,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	Kit.tag(streak, "@flame", 15)
	local xpBar, xpFill = Kit.bar({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -9), Size = UDim2.new(1, -28, 0, 7) }, C.amber)
	local levelCard = pill({ Name = "Level", Size = UDim2.fromOffset(wide, if Kit.touch then 40 else 46), Parent = gui }, { level, streak, xpBar, Kit.scale() })
	local boost = Kit.label({
		Text = "",
		Outline = true,
		Parent = wallet,
		Position = UDim2.new(1, 10, 0, 0),
		Size = UDim2.new(0, 110, 1, 0),
		TextSize = 17,
		TextColor3 = C.amber,
		ZIndex = 6,
	})

	-- "+£120" floats up out of the wallet
	local function gained(amount: number)
		local gain = Kit.label({
			Parent = wallet,
			Text = `+{Format.money(amount)}`,
			Outline = true,
			Position = UDim2.new(1, 12, 0, 6),
			Size = UDim2.fromOffset(150, 30),
			TextSize = 24,
			TextColor3 = C.cash,
			ZIndex = 7,
		})
		local outline = gain:FindFirstChild("Outline") :: UIStroke
		Kit.pop(gain, 0.6, 1, 0.25)
		Kit.pop(note, 1.25, 1, 0.4)
		task.wait(0.9)
		Kit.tween(gain, 0.5, { TextTransparency = 1, Position = UDim2.new(1, 12, 0, -20) })
		Kit.tween(outline, 0.4, { Transparency = 1 })
		task.wait(0.55)
		gain:Destroy()
	end

	local together = Kit.label({
		Text = "",
		Parent = levelCard,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -62, 0, 6),
		Size = UDim2.fromOffset(66, 18),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	})
	Kit.tag(together, "@friends", 16)
	Store.on("Friends", function(f)
		together.Text = if #f.names > 0 then `+{math.floor((f.bonus - 1) * 100 + 0.5)}%` else ""
	end)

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

	local shown, loaded = 0, false
	Store.on("Profile", function(p)
		level.Text = if p.stars > 0 then `Level {p.level}  {p.stars} star{if p.stars > 1 then "s" else ""}` else `Level {p.level}`
		streak.Text = if p.streak > 0 then `{p.streak}` else ""
		if not Kit.touch then -- the Shop button sits beside the cash once it has appeared
			wallet.Size = UDim2.fromOffset(wide - (if p.deliveries >= TutorialConfig.MenuAfter.Shop then 84 else 0), 42)
		end
		Kit.tween(xpFill, 0.5, { Size = UDim2.fromScale(math.clamp(p.xpInto / p.xpNeeded, 0, 1), 1) })
		local from = shown
		shown = p.cash
		if loaded and p.cash > from then
			task.spawn(gained, p.cash - from)
		end
		loaded = true
		for i = 1, 14 do
			if shown ~= p.cash then
				return
			end
			cash.Text = Format.money(from + (p.cash - from) * i / 14)
			task.wait(1 / 40)
		end
	end)

	-- active delivery ------------------------------------------------------------------------
	local icon = Icons.new("box")
	icon.Position, icon.Size = UDim2.fromOffset(9, 8), UDim2.fromOffset(52, 52)
	local heading = Kit.label({ Position = UDim2.fromOffset(72, 9), Size = UDim2.new(1, -176, 0, 22), TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd })
	local detail = Kit.label({
		Position = UDim2.fromOffset(72, 32),
		Size = UDim2.new(1, -176, 0, 18),
		TextSize = 15,
		TextColor3 = C.muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local timer = Kit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 6),
		Size = UDim2.fromOffset(100, 28),
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local distance = Kit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 32),
		Size = UDim2.fromOffset(100, 18),
		TextSize = 15,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local timeBar, timeFill = Kit.bar({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 72, 1, -9), Size = UDim2.new(1, -86, 0, 6) }, C.bright)
	local card = pill(
		{ Name = "Delivery", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(410, 72), Visible = false, Parent = gui },
		{ icon, heading, detail, timer, distance, timeBar, Kit.scale() }
	)

	-- town event -----------------------------------------------------------------------------
	local eventTitle = Kit.label({ Position = UDim2.fromOffset(46, 5), Size = UDim2.new(1, -104, 0, 18), TextSize = 16, TextColor3 = C.amber })
	local eventLabel = Kit.label({
		Position = UDim2.fromOffset(46, 23),
		Size = UDim2.new(1, -54, 0, 16),
		TextSize = 14,
		TextColor3 = C.muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local eventTime = Kit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -13, 0, 5),
		Size = UDim2.fromOffset(60, 18),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local eventIcon = Icons.new("@flag")
	eventIcon.Position, eventIcon.Size, eventIcon.ImageColor3 = UDim2.fromOffset(12, 10), UDim2.fromOffset(25, 25), C.amber
	local eventPill = pill({
		Name = "TownEvent",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(Kit.Column, 45),
		Visible = false,
		Parent = gui,
	}, { eventTitle, eventLabel, eventTime, eventIcon, Kit.scale() });
	(eventPill:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = C.amber;
	(eventPill:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 0.35

	-- raid -----------------------------------------------------------------------------------
	local raidText =
		Kit.label({ Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -24, 0, 22), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center })
	Kit.tag(raidText, "@raider", 20)
	local raidBar, raidFill = Kit.bar({ Position = UDim2.new(0, 14, 0, 32), Size = UDim2.new(1, -28, 0, 7) }, C.red)
	local raidPill = pill(
		{ Name = "Raid", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(330, 48), Visible = false, Parent = gui },
		{ raidText, raidBar, Kit.scale() }
	)
	do
		local rim = raidPill:FindFirstChildOfClass("UIStroke") :: UIStroke
		rim.Color, rim.Thickness, rim.Transparency = C.red, 1.5, 0.1
	end

	-- Roblox's chat window defaults to the corner the wallet is in; the right-hand side is free
	local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chat then
		chat.HorizontalAlignment = Enum.HorizontalAlignment.Right
		chat.VerticalAlignment = Enum.VerticalAlignment.Center
		chat.HeightScale = 0.6
	end

	-- the way into the job list while there is no delivery (N does the same, see Phone) ----------------
	local nextButton = Kit.button({
		Icon = "@jobs",
		Key = "N",
		Name = "NextJob",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(250, if Kit.touch then 54 else 46),
		Text = "Choose a job",
		TextSize = 20,
		BackgroundColor3 = C.amber,
		Visible = false,
	}, function()
		Phone.open("Jobs")
	end)
	Kit.scale().Parent = nextButton

	-- what to do next: starter goals, then the next car ------------------------------------------------
	local goalAction: string? = nil
	local goalTitle = Kit.label({ Position = UDim2.fromOffset(46, 6), Size = UDim2.new(1, -58, 0, 15), TextSize = 13, TextColor3 = C.amber, ZIndex = 3 })
	local goalText = Kit.label({
		Position = UDim2.fromOffset(46, 20),
		Size = UDim2.new(1, -58, 0, 18),
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
	})
	local goalIcon = Icons.new("@flag")
	goalIcon.Position, goalIcon.Size, goalIcon.ZIndex = UDim2.fromOffset(13, 13), UDim2.fromOffset(24, 24), 3
	local goalBar, goalFill = Kit.bar({ Position = UDim2.new(0, 46, 0, 41), Size = UDim2.new(1, -60, 0, 5) }, C.amber)
	local goalCard = Kit.button(
		{ Name = "Goal", Parent = gui, Size = UDim2.fromOffset(wide, 53), BackgroundColor3 = C.bg, BackgroundTransparency = Kit.Glass, Visible = false },
		function()
			if goalAction == "upgrade" then
				Garage.open("Performance")
			elseif goalAction == "daily" then
				DailyRewards.open()
			elseif goalAction == "rank" then
				Phone.open("Progress")
			elseif goalAction == "car" then
				Garage.open("Cars")
			end
		end
	)
	for _, item in { goalIcon, goalTitle, goalText, goalBar, Kit.scale() } do
		item.Parent = goalCard
	end
	Store.on("Profile", function(p)
		local goal, car = GoalConfig.current(p), GoalConfig.nextCar(p)
		if car and p.cash >= car.price and (p.boughtCars or 1) <= 1 then
			goal = nil -- a first new car beats any goal; the prompt points here
		end
		goalAction = if goal then goal.id else "car"
		-- after the starter goals: whichever is closer, the next car or the next rank
		local track, count, needed = RankConfig.nearest(p)
		if not goal and track and (not car or (p.cash < car.price and count / needed > p.cash / car.price)) then
			goalAction = "rank"
			goalTitle.Text = "Next rank"
			goalText.Text = `{track.name}  {count} / {needed}`
			goalFill.Size = UDim2.fromScale(math.clamp(count / needed, 0, 1), 1)
		elseif goalAction == "car" and car then
			local ready = p.cash >= car.price
			goalTitle.Text = if ready then "You can afford it" elseif goal then `Goal  +{Format.money(goal.cash)}` else "Next car"
			goalText.Text = if ready then `Buy the {car.name}` else `{car.name}  {Format.money(p.cash)} / {Format.money(car.price)}`
			goalFill.Size = UDim2.fromScale(math.clamp(p.cash / car.price, 0, 1), 1)
		elseif goal then
			goalTitle.Text = `Goal  +{Format.money(goal.cash)}`
			goalText.Text = goal.text
			goalFill.Size = UDim2.fromScale(GoalConfig.progress(goal, p) / goal.goal, 1)
		end
		Icons.set(
			goalIcon,
			if goalAction == "rank" and track
				then Icons.flat(track.icon)
				elseif goalAction == "car" then "@car"
				elseif goalAction == "upgrade" then "@wrench"
				elseif goalAction == "daily" then "@gift"
				else "@flag"
		)
		goalCard.Visible = p.deliveries > 0 and (goal ~= nil or car ~= nil or track ~= nil)
	end)

	-- speed + nitro ----------------------------------------------------------------------------
	local speedText = Kit.label({
		Position = UDim2.fromOffset(0, 3),
		Size = UDim2.new(1, -62, 0, 50),
		TextSize = 50,
		Font = Kit.Black,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "0",
	})
	local mph = Kit.label({
		Text = "mph",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 25),
		Size = UDim2.fromOffset(50, 20),
		TextSize = 17,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local nitroBar, nitroFill = Kit.bar({ Position = UDim2.new(0, 14, 1, -15), Size = UDim2.new(1, -28, 0, 7) }, C.amber)
	local nitroText = Kit.label({ Text = "Nitro", Position = UDim2.fromOffset(14, 54), Size = UDim2.fromOffset(100, 18), TextSize = 14, TextColor3 = C.muted })
	Kit.tag(nitroText, "@nitro", 15)
	local nitroKey = if Kit.touch then nil else Kit.key(gui, "Shift", 19, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 53) })
	local speedo = pill(
		{ Name = "Speed", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(190, 98), Visible = false, Parent = gui },
		{ speedText, mph, nitroText, nitroBar, Kit.scale() }
	)
	if nitroKey then
		nitroKey.Parent = speedo
	end

	if not Kit.touch then
		for rank, panel in { eventPill, goalCard, levelCard, wallet } :: { GuiObject } do
			Kit.dock(panel, 1 + rank) -- the minimap is 1, the menu 6
		end
	end
	Kit.onLayout(function(inset, scale)
		local top = 12 + inset
		card.Position = UDim2.new(0.5, 0, 0, top)
		raidPill.Position = UDim2.new(0.5, 0, 0, top + 80 * scale)
		if Kit.touch then -- across the top, because the thumbs need the bottom corners; a computer has Kit.dock
			wallet.Position = UDim2.fromOffset(16, top)
			levelCard.Position = UDim2.fromOffset(16, top + 41 * scale)
			goalCard.Position = if Kit.goalBeside() then UDim2.fromOffset(16 + 220 * scale, top) else UDim2.fromOffset(16, top + 87 * scale)
			eventPill.Position = UDim2.new(1, -14, 0, top)
		end
		nextButton.Position = UDim2.new(0.5, 0, 1, if Kit.touch then -18 - 122 * scale else -36 - 66 * scale)
		speedo.Position = if Kit.touch then UDim2.new(1, -14, 1, -8 - 318 * scale) else UDim2.new(1, -16, 1, -16)
	end)

	Store.on("Delivery", function(d)
		card.Visible = d ~= false
		if not d then
			return
		end
		local t = DeliveryConfig.Types[d.job.type]
		local target = RoadNetwork.LocationById[d.target]
		Icons.set(icon, DeliveryConfig.icon(d.job))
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
				local color = if f > 0.4 then C.bright elseif f > 0.15 then C.amber else C.red
				timeFill.BackgroundColor3 = color
				timer.TextColor3 = if f > 0.4 then C.text else color
				if left > 0 and left < 10 and math.ceil(left) ~= lastTick then
					lastTick = math.ceil(left)
					Audio.play("Tick")
				end
			else
				timer.Text = Format.money(d.job.payment * d.job.mapPay)
				timer.TextColor3 = C.cash
				timeFill.Size = UDim2.fromScale(0, 1)
			end
		end

		local event = Store.get("TownEvent")
		local profile = Store.get("Profile")
		local started = profile ~= nil and profile.deliveries > 0 -- the first delivery has the screen to itself
		eventPill.Visible = started and event and event.endsAt > now() or false
		if eventPill.Visible then
			Icons.set(eventIcon, `@{event.icon}`)
			eventTitle.Text = event.title
			eventLabel.Text = if event.goal then `{event.done} of {event.goal} delivered` else event.body
			eventTime.Text = Format.time(event.endsAt - now())
		end

		local raid = Store.get("Raid")
		raidPill.Visible = raid and not raid.over or false
		if raidPill.Visible then
			local waiting = raid.startsAt > now()
			raidText.Text = if waiting then "Raiders incoming!" else `Lose the raiders!  {Format.time(raid.endsAt - now())}`
			raidFill.Size = UDim2.fromScale(raid.meter, 1)
		end

		local ride = DriveController.ride
		speedo.Visible = ride ~= nil
		if ride then
			speedText.Text = tostring(math.floor(math.abs(DriveController.telemetry.forwardSpeed) * GameConfig.SpeedDisplayFactor + 0.5))
			nitroFill.Size = UDim2.fromScale(DriveController.nitro, 1)
			nitroFill.BackgroundColor3 = if DriveController.nitroActive
					or DriveController.miniBoost
					or DriveController.driftCharge >= 1
				then C.orange
				else C.amber
		end

		local lesson = Store.get("Lesson")
		local basics = lesson == "drive" or lesson == "steer" -- one thing at a time
		local offers = Store.get("Offers")
		nextButton.Visible = ride ~= nil and not d and not basics and not Store.get("PhoneOpen") and offers ~= nil and #offers.jobs > 0
	end)

	-- near-miss callout
	local miss = Kit.label({
		Name = "NearMiss",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.64),
		Size = UDim2.fromOffset(400, 50),
		TextSize = 34,
		Outline = true,
		TextColor3 = C.amber,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = gui,
	})
	local missStroke = miss:FindFirstChild("Outline") :: UIStroke
	missStroke.Transparency = 1
	Kit.scale().Parent = miss
	Store.on("NearMiss", function(combo)
		miss.Text = if combo > 1 then `Near miss x{combo}!` else "Near miss!"
		miss.TextTransparency, missStroke.Transparency = 0, 0.35
		Kit.pop(miss, 0.5, 1, 0.3)
		Kit.tween(miss, 1.1, { TextTransparency = 1 })
		Kit.tween(missStroke, 1.1, { Transparency = 1 })
	end)

	local bites = 0
	Store.on("Raid", function(raid)
		local taken = raid.bites or 0
		if taken > bites then
			Audio.play("Late")
			require(script.Parent.Toasts).notice(
				"They grabbed some of the load!",
				`{math.floor(raid.lost * 100 + 0.5)}% of the pay is gone. Keep moving!`,
				"bad"
			)
		end
		bites = taken
		if raid.over == "escaped" then
			Audio.play("Purchase")
			require(script.Parent.Toasts).notice("Raiders lost!", "Escape bonus added to this delivery", "good")
		elseif raid.over == "stolen" then
			Audio.play("Late")
			require(script.Parent.Toasts).notice(
				if raid.lost >= 0.9 then "The raiders cleaned you out" else "The raiders are gone",
				`Deliver what is left for {math.floor((1 - raid.lost) * 100 + 0.5)}% of the pay`,
				"bad"
			)
		end
	end)
end

return Hud
