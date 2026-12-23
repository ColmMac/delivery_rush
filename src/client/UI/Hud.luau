--!strict
-- Always-on information: cash, level, active delivery, speed, nitro, events and raid meter. Prompts are in Coach.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local GoalConfig = require(Shared.GoalConfig)
local RankConfig = require(Shared.RankConfig)
local RoadNetwork = require(Shared.RoadNetwork)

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
local C = Kit.Color

local Hud = {}

local function pill(props: { [string]: any }, children: { Instance }): Frame
	props.BackgroundColor3 = props.BackgroundColor3 or C.bg
	local frame = Kit.block(props, 18)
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
	local cash = Kit.label({ Text = "£0", Position = UDim2.fromOffset(46, 4), Size = UDim2.new(1, -52, 0, 36), TextSize = 31, TextColor3 = C.cash })
	local note = Icons.new("cash")
	note.Position, note.Size = UDim2.fromOffset(4, 0), UDim2.fromOffset(42, 42)
	local xpBar, xpFill = Kit.bar({ Position = UDim2.new(0, 10, 0, 44), Size = UDim2.new(1, -20, 0, 20) }, C.blue)
	local level = Kit.label({ Text = "Level 1", Parent = xpBar, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0.6, 0, 1, 0), TextSize = 14, ZIndex = 3 })
	local streak = Kit.label({
		Text = "",
		Parent = xpBar,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -7, 0, 0),
		Size = UDim2.new(0.4, 0, 1, 0),
		TextSize = 14,
		TextColor3 = C.amber,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	})
	Kit.tag(streak, "flame", 22)
	local wallet = pill({ Name = "Wallet", Size = UDim2.fromOffset(212, 72), Parent = gui }, { note, cash, xpBar, Kit.scale() })
	local boost = Kit.label({
		Text = "",
		Parent = wallet,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 8, 0, 0),
		Size = UDim2.fromOffset(110, 22),
		TextSize = 17,
		Rotation = 4,
		TextColor3 = C.amber,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6,
	})

	-- "+£120" floats up out of the wallet
	local function gained(amount: number)
		local gain = Kit.label({
			Parent = wallet,
			Text = `+{Format.money(amount)}`,
			Position = UDim2.new(1, 12, 0, 16),
			Size = UDim2.fromOffset(150, 30),
			TextSize = 25,
			TextColor3 = C.cash,
			ZIndex = 7,
		})
		local outline = gain:FindFirstChild("Outline") :: UIStroke
		Kit.pop(gain, 0.3, 1, 0.3)
		Kit.pop(note, 1.5, 1, 0.5)
		task.wait(0.9)
		Kit.tween(gain, 0.5, { TextTransparency = 1, Position = UDim2.new(1, 12, 0, -14) })
		Kit.tween(outline, 0.4, { Transparency = 1 })
		task.wait(0.55)
		gain:Destroy()
	end

	local together = Kit.label({
		Text = "",
		Parent = wallet,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 13),
		Size = UDim2.fromOffset(70, 20),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	})
	Kit.tag(together, "friends")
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
	icon.Position, icon.Size = UDim2.fromOffset(3, 3), UDim2.fromOffset(64, 64)
	local heading = Kit.label({ Position = UDim2.fromOffset(68, 7), Size = UDim2.new(1, -178, 0, 24), TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd })
	local detail = Kit.label({
		Position = UDim2.fromOffset(68, 32),
		Size = UDim2.new(1, -178, 0, 20),
		TextSize = 15,
		TextColor3 = C.muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local timer = Kit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 3),
		Size = UDim2.fromOffset(100, 30),
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local distance = Kit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 33),
		Size = UDim2.fromOffset(100, 18),
		TextSize = 15,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local timeBar, timeFill = Kit.bar({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 68, 1, -7), Size = UDim2.new(1, -80, 0, 9) }, C.accent)
	local card = pill(
		{ Name = "Delivery", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(410, 72), Visible = false, Parent = gui },
		{ icon, heading, detail, timer, distance, timeBar, Kit.scale() }
	)

	-- town event -----------------------------------------------------------------------------
	local eventLabel = Kit.label({
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -28, 1, 0),
		TextSize = 15,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local eventIcon = Kit.tag(eventLabel, "info", 28)
	local eventPill = pill({
		Name = "TownEvent",
		AnchorPoint = Vector2.new(if Kit.touch then 1 else 0, 0),
		Size = UDim2.fromOffset(330, 36),
		BackgroundColor3 = C.purple,
		Visible = false,
		Parent = gui,
	}, { eventLabel, Kit.scale() })

	-- raid -----------------------------------------------------------------------------------
	local raidText =
		Kit.label({ Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -24, 0, 22), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center })
	Kit.tag(raidText, "siren", 28)
	local raidBar, raidFill = Kit.bar({ Position = UDim2.new(0, 14, 0, 29), Size = UDim2.new(1, -28, 0, 12) }, C.amber)
	local raidPill = pill(
		{ Name = "Raid", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(330, 50), BackgroundColor3 = C.red, Visible = false, Parent = gui },
		{ raidText, raidBar, Kit.scale() }
	)

	-- Roblox's chat window defaults to the corner the wallet is in; the right-hand side is free
	local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chat then
		chat.HorizontalAlignment = Enum.HorizontalAlignment.Right
		chat.VerticalAlignment = Enum.VerticalAlignment.Center
		chat.HeightScale = 0.6
	end

	-- next job in one press: the closest offer, without opening the phone -------------------------
	local function nextJob(): any
		local offers = Store.get("Offers")
		local best = nil
		for _, job in if offers then offers.jobs else {} do
			if not best or job.pickupDistance < best.pickupDistance then
				best = job
			end
		end
		return best
	end
	local accepting = false
	local function takeNext()
		local job = nextJob()
		if job and not accepting and not Store.get("Delivery") and DriveController.ride then
			accepting = true
			Net.call("AcceptJob", job.id)
			accepting = false
		end
	end
	local nextButton = Kit.button({
		Icon = "box",
		Name = "NextJob",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(430, if Kit.touch then 58 else 50),
		TextSize = 20,
		Radius = 16,
		Visible = false,
	}, takeNext)
	local nextIcon = (nextButton :: any).Label.Picture :: ImageLabel
	Kit.scale().Parent = nextButton
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and not Store.get("GarageOpen") and (input.KeyCode == Enum.KeyCode.N or input.KeyCode == Enum.KeyCode.DPadRight) then
			takeNext()
		end
	end)

	-- what to do next: starter goals, then the next car ------------------------------------------------
	local goalAction: string? = nil
	local goalTitle = Kit.label({ Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -24, 0, 15), TextSize = 14, TextColor3 = C.amber })
	local goalText = Kit.label({ Position = UDim2.fromOffset(12, 22), Size = UDim2.new(1, -24, 0, 19), TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd })
	local goalIcon = Kit.tag(goalText, "flag", 24)
	local goalBar, goalFill = Kit.bar({ Position = UDim2.new(0, 12, 0, 45), Size = UDim2.new(1, -24, 0, 10) }, C.amber)
	local goalCard = Kit.button(
		{ Name = "Goal", Parent = gui, Size = UDim2.fromOffset(212, 66), BackgroundColor3 = C.card, Radius = 16, Visible = false },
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
	for _, item in { goalTitle, goalText, goalBar, Kit.scale() } do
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
			goalTitle.Text = "NEXT RANK"
			goalText.Text = `{track.name}  {count} / {needed}`
			goalFill.Size = UDim2.fromScale(count / needed, 1)
		elseif goalAction == "car" and car then
			local ready = p.cash >= car.price
			goalTitle.Text = if ready then "YOU CAN AFFORD IT" elseif goal then `GOAL   +{Format.money(goal.cash)}` else "NEXT CAR"
			goalText.Text = if ready then `Buy the {car.name}` else `{car.name}  {Format.money(p.cash)} / {Format.money(car.price)}`
			goalFill.Size = UDim2.fromScale(math.clamp(p.cash / car.price, 0, 1), 1)
		elseif goal then
			goalTitle.Text = `GOAL   +{Format.money(goal.cash)}`
			goalText.Text = goal.text
			goalFill.Size = UDim2.fromScale(GoalConfig.progress(goal, p) / goal.goal, 1)
		end
		Icons.set(
			goalIcon,
			if goalAction == "rank" and track
				then track.icon
				elseif goalAction == "car" then "car"
				elseif goalAction == "upgrade" then "wrench"
				elseif goalAction == "daily" then "gift"
				else "flag"
		)
		goalCard.Visible = p.deliveries > 0 and (goal ~= nil or car ~= nil or track ~= nil)
	end)

	-- speed + nitro ----------------------------------------------------------------------------
	local speedText =
		Kit.label({ Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, -66, 0, 56), TextSize = 54, TextXAlignment = Enum.TextXAlignment.Right, Text = "0" })
	local mph = Kit.label({
		Text = "mph",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 28),
		Size = UDim2.fromOffset(50, 22),
		TextSize = 19,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local nitroBar, nitroFill = Kit.bar({ Position = UDim2.new(0, 12, 0, 60), Size = UDim2.new(1, -24, 0, 24) }, C.blue)
	local nitroText = Kit.label({
		Parent = nitroBar,
		Text = if Kit.touch then "NITRO" else "NITRO  SHIFT",
		Size = UDim2.fromScale(1, 1),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	Kit.tag(nitroText, "nitro", 24)
	local speedo = pill(
		{ Name = "Speed", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(200, 94), Visible = false, Parent = gui },
		{ speedText, mph, nitroBar, Kit.scale() }
	)

	Kit.onLayout(function(inset, scale)
		local top = 12 + inset
		wallet.Position = UDim2.fromOffset(16, top)
		card.Position = UDim2.new(0.5, 0, 0, top)
		raidPill.Position = UDim2.new(0.5, 0, 0, top + 80 * scale)
		-- at the right, under the menu icons, on touch screens; under the goal card on a computer
		eventPill.Position = if Kit.touch then UDim2.new(1, -14, 0, top) else UDim2.fromOffset(16, top + 154 * scale)
		goalCard.Position = if Kit.goalBeside() then UDim2.fromOffset(16 + 222 * scale, top) else UDim2.fromOffset(16, top + 81 * scale)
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
		local profile = Store.get("Profile")
		local started = profile ~= nil and profile.deliveries > 0 -- the first delivery has the screen to itself
		eventPill.Visible = started and event and event.endsAt > now() or false
		if eventPill.Visible then
			local body = if event.goal then `Big order! {event.done} / {event.goal} delivered` else event.body
			Icons.set(eventIcon, event.icon)
			eventLabel.Text = `{body}  <font color="#FFE14A">{Format.time(event.endsAt - now())}</font>`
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
				else C.blue
		end

		local lesson = Store.get("Lesson")
		local basics = lesson == "drive" or lesson == "steer" -- one thing at a time
		local offer = if ride and not d and not basics and not Store.get("PhoneOpen") then nextJob() else nil
		nextButton.Visible = offer ~= nil
		if offer then
			Icons.set(nextIcon, DeliveryConfig.icon(offer))
			nextButton.Text = `Next job: {offer.item}  {Format.money(offer.payment)}` .. (if Kit.touch then "" else "   [N]")
		end
	end)

	-- near-miss callout
	local miss = Kit.label({
		Name = "NearMiss",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.64),
		Size = UDim2.fromOffset(400, 50),
		TextSize = 38,
		Rotation = -4,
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
		miss.TextTransparency, missStroke.Transparency = 0, 0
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
