--!strict
-- Always-on information: cash, level, active delivery, speed, nitro, events, raid meter and hints.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local RewardConfig = require(Shared.RewardConfig)
local SprintConfig = require(Shared.SprintConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local RoadNetwork = require(Shared.RoadNetwork)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local Dealership = require(script.Parent.Dealership)
local Kit = require(script.Parent.Kit)
local PaceMeter = require(script.Parent.PaceMeter)
local Phone = require(script.Parent.Phone)
local C = Kit.Color

local Hud = {}

local function pill(props: { [string]: any }, children: { any }): Frame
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

	-- cash + level ---------------------------------------------------------------------------
	local cash = Kit.label({ Text = "£0", Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 28), TextSize = 26, Font = Kit.Black })
	local level = Kit.label({ Text = "Level 1", Position = UDim2.fromOffset(16, 37), Size = UDim2.new(0.6, 0, 0, 14), TextSize = 12, TextColor3 = C.muted })
	local streak = Kit.label({
		Text = "",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 37),
		Size = UDim2.new(0.4, 0, 0, 14),
		TextSize = 12,
		TextColor3 = C.amber,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local xpBar, xpFill = Kit.bar({ Position = UDim2.new(0, 16, 0, 56), Size = UDim2.new(1, -30, 0, 5) }, C.accent)
	local boost = Kit.label({
		Text = "",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(90, 16),
		TextSize = 13,
		TextColor3 = C.blue,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local wallet = pill({ Name = "Wallet", Size = UDim2.fromOffset(196, 70), Parent = gui }, { cash, level, streak, boost, xpBar, Kit.scale() })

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
	Store.on("Profile", function(p)
		level.Text = `Level {p.level}`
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
	local icon = Kit.new(
		"TextLabel",
		{ BackgroundTransparency = 0, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(44, 44), TextSize = 23 },
		{ Kit.corner(11) }
	)
	local heading = Kit.label({ Position = UDim2.fromOffset(64, 10), Size = UDim2.new(1, -172, 0, 20), TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd })
	local detail = Kit.label({
		Position = UDim2.fromOffset(64, 32),
		Size = UDim2.new(1, -172, 0, 18),
		TextSize = 13,
		Font = Kit.Medium,
		TextColor3 = C.muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local timer = Kit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 8),
		Size = UDim2.fromOffset(92, 26),
		TextSize = 23,
		Font = Kit.Black,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local distance = Kit.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 34),
		Size = UDim2.fromOffset(92, 16),
		TextSize = 13,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local timeBar, timeFill = Kit.bar({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -7), Size = UDim2.new(1, -20, 0, 4) }, C.accent)
	local card = pill({
		Name = "Delivery",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(410, 72),
		Visible = false,
		Parent = gui,
	}, { icon, heading, detail, timer, distance, timeBar, PaceMeter.build(), Kit.scale() })

	-- town event -----------------------------------------------------------------------------
	local eventLabel = Kit.label({
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -24, 1, 0),
		TextSize = if Kit.touch then 12 else 13,
		TextWrapped = true,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local eventPill = pill({
		Name = "TownEvent",
		AnchorPoint = Vector2.new(if Kit.touch then 1 else 0, 0),
		Size = if Kit.touch then UDim2.fromOffset(228, 44) else UDim2.fromOffset(300, 34),
		Visible = false,
		Parent = gui,
	}, { eventLabel, Kit.stroke(C.amber, 1.5, 0.3), Kit.scale() })

	-- rush shift -------------------------------------------------------------------------------
	local shiftLabel = Kit.label({
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -24, 1, 0),
		TextSize = 13,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local shiftPill = pill({
		Name = "Shift",
		AnchorPoint = Vector2.new(if Kit.touch then 1 else 0, 0),
		Size = if Kit.touch then UDim2.fromOffset(228, 34) else UDim2.fromOffset(300, 34),
		Visible = false,
		Parent = gui,
	}, { shiftLabel, Kit.stroke(C.accent, 1.5, 0.3), Kit.scale() })

	-- raid -----------------------------------------------------------------------------------
	local raidText =
		Kit.label({ Position = UDim2.fromOffset(16, 7), Size = UDim2.new(1, -32, 0, 18), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center })
	local raidBar, raidFill = Kit.bar({ Position = UDim2.new(0, 16, 0, 30), Size = UDim2.new(1, -32, 0, 8) }, C.red)
	local raidScale = Kit.scale()
	local raidPill = pill({
		Name = "Raid",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(330, 48),
		Visible = false,
		Parent = gui,
	}, { raidText, raidBar, Kit.stroke(C.red, 2, 0.1), raidScale })

	-- speed + nitro ----------------------------------------------------------------------------
	local speedText = Kit.label({
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, -62, 0, 50),
		TextSize = 46,
		Font = Kit.Black,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "0",
	})
	local mph = Kit.label({
		Text = "mph",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 30),
		Size = UDim2.fromOffset(40, 18),
		TextSize = 14,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local nitroBar, nitroFill = Kit.bar({ Position = UDim2.new(0, 16, 0, 60), Size = UDim2.new(1, -32, 0, 8) }, C.blue)
	local nitroLabel = Kit.label({
		Text = if Kit.touch then "NITRO" else "NITRO  ·  SHIFT",
		Position = UDim2.fromOffset(16, 72),
		Size = UDim2.new(1, -32, 0, 12),
		TextSize = 10,
		TextColor3 = C.muted,
	})
	local speedo = pill({
		Name = "Speed",
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(176, 90),
		Visible = false,
		Parent = gui,
	}, { speedText, mph, nitroBar, nitroLabel, Kit.scale() })

	-- next job: accept the best offer without opening the phone --------------------------------
	local nextText = Kit.label({ Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -150, 0, 20), TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd })
	local nextDetail = Kit.label({
		Position = UDim2.fromOffset(16, 29),
		Size = UDim2.new(1, -150, 0, 18),
		TextSize = 13,
		Font = Kit.Medium,
		TextColor3 = C.muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local nextCard = pill({
		Name = "NextJob",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(410, 56),
		Visible = false,
		Parent = gui,
	}, { nextText, nextDetail, Kit.scale() })
	local nextJob: any = nil
	local function takeNext()
		if nextCard.Visible and nextJob then
			local ok, message = Net.call("AcceptJob", nextJob.id)
			if not ok and message then
				require(script.Parent.Toasts).notice(tostring(message), nil, "warn")
			end
		end
	end
	local nextButton = Kit.button({
		Parent = nextCard,
		Text = "Accept",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -9, 0.5, 0),
		Size = UDim2.fromOffset(118, 38),
		TextSize = 14,
	}, takeNext)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.T or input.KeyCode == Enum.KeyCode.DPadRight) then
			takeNext()
		end
	end)
	Store.on("Offers", function(offers)
		-- most pay per stud driven, the same sum a sensible courier would do
		nextJob = nil
		local best = 0
		for _, job in offers.jobs do
			local value = (job.payment + job.bonus) / (job.distance + job.pickupDistance + 300)
			if value > best then
				nextJob, best = job, value
			end
		end
		if nextJob then
			local t = DeliveryConfig.Types[nextJob.type]
			local twist = nextJob.modifier and DeliveryConfig.Modifiers[nextJob.modifier]
			nextText.Text = `{if twist then twist.icon else t.icon} {if twist then twist.name else t.name}  {Format.money(nextJob.payment + nextJob.bonus)}`
			nextDetail.Text = `{RoadNetwork.LocationById[nextJob.pickup].name}  ·  {Format.distance(nextJob.pickupDistance + nextJob.distance)} in all`
		end
	end)

	-- hint -----------------------------------------------------------------------------------
	local hint = Kit.label({
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -16, 1, 0),
		TextSize = if Kit.touch then 14 else 15,
		TextWrapped = true,
		TextScaled = false,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local hintPill = pill({
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = if Kit.touch then UDim2.fromOffset(256, 50) else UDim2.fromOffset(430, 38),
		Parent = gui,
	}, { hint, Kit.scale() })

	-- where everything goes ------------------------------------------------------------------
	local centre = 12
	Kit.onResize(function(f, view)
		centre = view.centre
		local left = view.bar + 4
		wallet.Position = UDim2.fromOffset(14, left)
		card.Position = UDim2.new(0.5, 0, 0, centre)
		nextCard.Position = UDim2.new(0.5, 0, 0, centre)
		if Kit.touch then
			eventPill.Position = UDim2.new(1, -14, 0, 12)
			shiftPill.Position = UDim2.new(1, -14, 0, 18 + 44 * f)
			speedo.Position = UDim2.new(1, -14, 1, -262 * f) -- above the pedals
			hintPill.Position = UDim2.new(0.5, -50 * f, 1, -14) -- between steering and pedals
		else
			-- on the left, clear of Roblox's player list
			eventPill.Position = UDim2.fromOffset(14, left + 80 * f)
			shiftPill.Position = UDim2.fromOffset(14, left + 122 * f)
			speedo.Position = UDim2.new(1, -14, 1, -14)
			hintPill.Position = UDim2.new(0.5, 0, 1, -28)
		end
	end)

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
			heading.Text = (if d.job.modifier then DeliveryConfig.Modifiers[d.job.modifier].icon .. " " else "") .. `Collect {d.job.item:lower()}`
			detail.Text = target.name
		else
			local many = #d.job.dropoffs > 1
			heading.Text = if many then `Drop {d.stop} of {#d.job.dropoffs}` else `Deliver {d.job.item:lower()}`
			detail.Text = target.name .. (if t.fragile then `  ·  {math.floor(d.integrity * 100)}% intact` else "")
		end
	end)

	local lastTick = 0
	RunService.Heartbeat:Connect(function(dt)
		local d = Store.get("Delivery")
		local pacing = PaceMeter.update(d, dt)
		card.Size = UDim2.fromOffset(410, if pacing then 72 + PaceMeter.Height else 72)
		timeBar.Visible = not pacing -- the meter says more than a draining bar
		raidPill.Position = UDim2.new(0.5, 0, 0, centre + 10 + (if pacing then 72 + PaceMeter.Height else 72) * raidScale.Scale)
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
				timer.Text = Format.money(d.job.payment + d.job.bonus)
				timer.TextColor3 = C.accent
				timeFill.Size = UDim2.fromScale(0, 1)
			end
		end

		local event = Store.get("TownEvent")
		eventPill.Visible = event and event.endsAt > now() or false
		if eventPill.Visible then
			eventLabel.Text = `{event.icon} {event.body}  <font color="#F7BE48">{Format.time(event.endsAt - now())}</font>`
		end

		local shift = Store.get("Shift")
		shiftPill.Visible = shift ~= nil and shift.active and shift.endsAt > now()
		if shiftPill.Visible then
			local goal = nil
			for _, medal in RewardConfig.Shift.Medals do
				if not goal and shift.drops < medal.drops then
					goal = medal
				end
			end
			shiftLabel.Text = `⏱️ {Format.time(shift.endsAt - now())}   `
				.. (if goal then `{shift.drops} of {goal.drops} drops for {goal.icon}` else `{shift.drops} drops  🥇`)
		end

		-- a sprint borrows the same pill; it matters more while it runs
		local sprint = Store.get("Sprint")
		if sprint and sprint.active then
			shiftPill.Visible = true
			local car = DriveController.ride
			local points = #SprintConfig.course(sprint.week).points
			if sprint.startedAt == 0 then
				shiftLabel.Text = "🏁 Cross the start line when ready"
			else
				local spent, goal = now() - sprint.startedAt, ""
				for i = #SprintConfig.Medals, 1, -1 do
					local allowed = if car then SprintConfig.goal(sprint.week, i, VehicleConfig.ById[car.id].topSpeed) else 0
					if spent <= allowed then
						goal = `{SprintConfig.Medals[i].icon} {Format.time(allowed)}`
						break
					end
				end
				shiftLabel.Text = `🏁 {sprint.next - 1} of {points - 1}   {Format.time(spent)}   {goal}`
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
		speedo.Visible = ride ~= nil and not Phone.isOpen()
		if ride then
			speedText.Text = tostring(math.floor(math.abs(DriveController.telemetry.forwardSpeed) * GameConfig.SpeedDisplayFactor + 0.5))
			nitroFill.Size = UDim2.fromScale(DriveController.nitro, 1)
			nitroFill.BackgroundColor3 = if DriveController.nitroActive then C.amber else C.blue
		end

		local known = Store.get("Profile")
		nextCard.Visible = ride ~= nil
			and not d
			and nextJob ~= nil
			and not (sprint and sprint.active)
			and known ~= nil
			and known.deliveries > 0
			and not Phone.isOpen()
		if nextCard.Visible then
			local device = Kit.device()
			nextButton.Text = if device == "touch" then "Accept" elseif device == "pad" then "Accept  ▶" else "Accept   T"
		end

		-- one line of guidance, only while it is useful
		local text = ""
		local profile = Store.get("Profile")
		local novice = profile and profile.deliveries < 3
		if not ride then
			text = if Kit.touch
				then "Tap your car to drive"
				elseif Kit.device() == "pad" then "Walk to your car and press <b>X</b> to drive"
				else "Walk to your car and press <b>E</b> to drive"
		elseif DriveController.stuckFor > 1.5 then
			local device = Kit.device()
			text = "Stuck? "
				.. (if device == "touch" then "Tap <b>Reset</b>" elseif device == "pad" then "Press <b>down</b> on the D-pad" else "Press <b>R</b>")
				.. " to get back on the road"
		elseif d and d.stage == "ToPickup" and novice then
			text = "Follow the arrows and stop inside the ring to load up"
		elseif d and novice then
			text = "The faster you get there, the bigger the pace bonus"
		elseif not d and novice then
			text = if Kit.touch
				then "Open 📱 <b>Jobs</b> and accept a delivery"
				elseif Kit.device() == "pad" then "Press <b>Y</b> and accept a delivery"
				else "Press <b>Q</b> and accept a delivery"
		end
		hintPill.Visible = text ~= "" and not Phone.isOpen() and not Dealership.isOpen()
		hint.Text = text
	end)

	-- near-miss callout
	local miss = Kit.label({
		Name = "NearMiss",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.64),
		Size = UDim2.fromOffset(300, 40),
		TextSize = 26,
		Font = Kit.Black,
		TextColor3 = C.blue,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = gui,
	})
	local missStroke = Kit.new("UIStroke", { Color = C.bg, Thickness = 3, Transparency = 1, Parent = miss })
	Kit.scale().Parent = miss
	local function callout(message: string, color: Color3)
		miss.Text, miss.TextColor3 = message, color
		miss.TextTransparency, missStroke.Transparency = 0, 0
		Kit.tween(miss, 1.1, { TextTransparency = 1 })
		Kit.tween(missStroke, 1.1, { Transparency = 1 })
	end
	Store.on("NearMiss", function(combo)
		callout(if combo > 1 then `Near miss x{combo}!` else "Near miss!", C.blue)
	end)
	Store.on("Callout", function(message)
		callout(message, C.amber)
	end)
	Store.on("PerfectStop", function()
		callout("Perfect stop!", C.accent)
	end)

	Store.on("Raid", function(raid)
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
