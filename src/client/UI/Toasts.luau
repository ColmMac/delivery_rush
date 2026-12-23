--!strict
-- Short notices, the delivery receipt and level-up banner. Nothing here ever takes over the controls.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Customers = require(Shared.Customers)
local DeliveryConfig = require(Shared.DeliveryConfig)
local DepotConfig = require(Shared.DepotConfig)
local Format = require(Shared.Format)
local MonetizationConfig = require(Shared.MonetizationConfig)
local RewardConfig = require(Shared.RewardConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local SprintConfig = require(Shared.SprintConfig)
local VehicleConfig = require(Shared.VehicleConfig)

local Audio = require(script.Parent.Parent.Audio)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local C = Kit.Color

local Toasts = {}
local stack: Frame
local receiptHolder: Frame
local order = 0

local MOST = 3 -- on screen at once; the rest wait their turn
local HOLD = 1.5 -- messages this fresh when a receipt opens are shown again after it
local showing, waiting = 0, {} :: { { any } }
local live: { [Frame]: { any } } = {} -- what each message on screen says, and when it appeared
local reading = 0 -- receipts on screen. They cover the messages, so nothing is shown until they close

local function nextWaiting()
	while showing < MOST and reading == 0 and #waiting > 0 do
		local after = table.remove(waiting, 1) :: { any }
		Toasts.notice(after[1], after[2] or nil, after[3] or nil)
	end
end

function Toasts.notice(title: string, body: string?, tone: string?)
	if showing >= MOST or reading > 0 then
		if #waiting < 8 then
			table.insert(waiting, { title, body or false, tone or false })
		end
		return
	end
	showing += 1
	order += 1
	local color = if tone == "good" then C.accent elseif tone == "warn" then C.amber elseif tone == "bad" then C.red else C.blue
	local toast = Kit.new("Frame", {
		Name = "Toast",
		LayoutOrder = order,
		Size = UDim2.fromOffset(330, if body then 54 else 38),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = 0.05,
		Parent = stack,
	}, {
		Kit.corner(12),
		Kit.stroke(color, 1.5, 0.25),
		Kit.new("Frame", { Size = UDim2.new(0, 4, 1, -18), Position = UDim2.fromOffset(9, 9), BackgroundColor3 = color }, { Kit.corner(2) }),
		Kit.label({
			Text = title,
			Position = UDim2.fromOffset(23, if body then 8 else 10),
			Size = UDim2.new(1, -34, 0, 18),
			TextSize = 15,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
	})
	if body then
		Kit.label({
			Text = body,
			Parent = toast,
			Position = UDim2.fromOffset(23, 28),
			Size = UDim2.new(1, -34, 0, 16),
			TextSize = 13,
			Font = Kit.Medium,
			TextColor3 = C.muted,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	live[toast] = { title, body or false, tone or false, os.clock() }
	local scale = Kit.new("UIScale", { Scale = 0.7, Parent = toast })
	Kit.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(if #waiting > 0 then 2 else 3.4, function()
		if not live[toast] then
			return -- put back in the queue by a receipt
		end
		Kit.tween(scale, 0.2, { Scale = 0 })
		task.wait(0.2)
		if live[toast] then
			live[toast] = nil
			toast:Destroy()
			showing -= 1
			nextWaiting()
		end
	end)
end

-- Clears the space a receipt needs. Messages nobody has had time to read go back to the front of the queue.
local function makeRoom()
	local unread = {}
	for toast, message in live do
		if os.clock() - message[4] < HOLD then
			table.insert(unread, { message, toast.LayoutOrder } :: { any })
		end
		live[toast] = nil
		toast:Destroy()
		showing -= 1
	end
	table.sort(unread, function(a, b)
		return a[2] > b[2]
	end)
	for _, entry in unread do
		table.insert(waiting, 1, entry[1])
	end
end

local function receipt(result: any)
	Kit.clear(receiptHolder)
	makeRoom()
	reading += 1
	local payout, job = result.payout, result.job
	local t = DeliveryConfig.Types[job.type]
	local good = payout.onTime
	local saver = MonetizationConfig.ByKey.StreakSaver
	local profile = Store.get("Profile")
	local lost = if profile then profile.lostStreak or 0 else 0
	local offerSaver = not good and lost >= 3 and saver.id > 0
	local height = 164 + 21 * #payout.lines + (if offerSaver then 48 else 0)

	local card = Kit.new("Frame", {
		Name = "Receipt",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(340, height),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = 0.03,
		Parent = receiptHolder,
	}, {
		Kit.corner(18),
		Kit.stroke(if good then C.accent else C.amber, 2, 0.1),
		Kit.label({
			Text = if good then "Delivered!" else "Delivered late",
			Position = UDim2.fromOffset(20, 14),
			Size = UDim2.new(1, -40, 0, 24),
			TextSize = 21,
			Font = Kit.Black,
		}),
		Kit.label({
			Text = `{t.icon} {job.item}  +{result.xp} XP`,
			Position = UDim2.fromOffset(20, 39),
			Size = UDim2.new(1, -40, 0, 18),
			TextSize = 13,
			Font = Kit.Medium,
			TextColor3 = C.muted,
		}),
	})
	for i, line in payout.lines do
		local y = 46 + i * 21
		Kit.label({
			Parent = card,
			Text = line.label,
			Position = UDim2.fromOffset(20, y),
			Size = UDim2.new(0.65, 0, 0, 18),
			TextSize = 14,
			Font = Kit.Medium,
			TextColor3 = C.muted,
		})
		Kit.label({
			Parent = card,
			Text = (if line.amount < 0 then "-" else if i == 1 then "" else "+") .. Format.money(math.abs(line.amount)),
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -20, 0, y),
			Size = UDim2.new(0.35, 0, 0, 18),
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = if line.amount < 0 then C.red elseif i > 1 then C.accent else C.text,
		})
	end
	local bottom = 72 + 21 * #payout.lines
	local total = Kit.label({
		Parent = card,
		Text = "£0",
		Position = UDim2.fromOffset(20, bottom),
		Size = UDim2.new(1, -40, 0, 32),
		TextSize = 30,
		Font = Kit.Black,
		TextColor3 = if good then C.accent else C.amber,
	})
	if good and result.streak > 1 then
		Kit.label({
			Parent = card,
			Text = `🔥 {result.streak} on-time streak`,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -20, 0, bottom + 8),
			Size = UDim2.fromOffset(180, 18),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 13,
			TextColor3 = C.amber,
		})
	end
	-- what the customer thought
	local stars, mood = Customers.mood({
		onTime = good,
		timeLeft = result.timeLeft,
		timeLimit = job.timeLimit,
		integrity = result.integrity,
		golden = job.modifier == "Golden",
	})
	local customer = Customers.name(RoadNetwork.LocationById[job.dropoffs[#job.dropoffs]])
	Kit.new("Frame", { Parent = card, Position = UDim2.fromOffset(20, bottom + 38), Size = UDim2.new(1, -40, 0, 1), BackgroundColor3 = C.line })
	Kit.label({
		Parent = card,
		Name = "Customer",
		Text = `{customer}  <font color="#F7BE48">{("★"):rep(stars)}</font>{("☆"):rep(5 - stars)}`,
		RichText = true,
		Position = UDim2.fromOffset(20, bottom + 45),
		Size = UDim2.new(1, -40, 0, 18),
		TextSize = 13,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	Kit.label({
		Parent = card,
		Text = `“{Customers.line(mood, math.random())}”`,
		Position = UDim2.fromOffset(20, bottom + 63),
		Size = UDim2.new(1, -40, 0, 18),
		TextSize = 13,
		Font = Kit.Medium,
		TextColor3 = C.muted,
	})
	if offerSaver then
		Kit.button({
			Parent = card,
			Text = `🧯 Keep your {lost} streak   {Purchases.price(saver)}`,
			Position = UDim2.new(0, 20, 0, bottom + 90),
			Size = UDim2.new(1, -40, 0, 36),
			BackgroundColor3 = C.raised,
			TextSize = 14,
		}, function()
			Purchases.buy(saver)
		end)
	end
	local scale = Kit.new("UIScale", { Scale = 0.6, Parent = card })
	Kit.tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	task.spawn(function()
		for i = 1, 24 do
			total.Text = Format.money(payout.total * (1 - (1 - i / 24) ^ 3))
			if good and i % 6 == 0 then
				Audio.play("Coins", 0.7, 0.9 + i / 80)
			end
			task.wait(1 / 40)
		end
	end)
	task.delay(if offerSaver then 9 else 5.5, function()
		if card.Parent then
			Kit.tween(scale, 0.25, { Scale = 0 })
			task.wait(0.25)
			card:Destroy()
		end
		reading -= 1
		nextWaiting()
	end)
end

function Toasts.start()
	local gui = Kit.screen("Toasts", 30)
	stack = Kit.new("Frame", {
		Name = "Stack",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(330, 200),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { Kit.list(8, false, Enum.HorizontalAlignment.Center), Kit.scale() })
	Kit.onResize(function(f, view)
		stack.Position = UDim2.new(0.5, 0, 0, view.centre + 170 * f + 18) -- under the delivery card and a raid
	end)
	receiptHolder = Kit.new("Frame", {
		Name = "ReceiptHolder",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.2, 40),
		Size = UDim2.fromOffset(340, 300),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { Kit.scale() })

	Store.on("Notice", function(n)
		Audio.play(n.sound or "Notify")
		Toasts.notice(n.title, n.body, n.tone)
	end)
	Store.on("Completed", function(result)
		Audio.play(if result.payout.onTime then "Complete" else "Late")
		receipt(result)
	end)
	Store.on("LevelUp", function(result)
		Audio.play("LevelUp")
		Toasts.notice(`Level {result.level}!`, `Level-up bonus {Format.money(result.cash)}`, "good")
		for _, id in DeliveryConfig.Order do
			local t = DeliveryConfig.Types[id]
			if t.minLevel == result.level then
				Toasts.notice(`{t.icon} {t.name} unlocked`, t.blurb, "good")
			end
		end
		if result.level == RewardConfig.Shift.MinLevel then
			Toasts.notice("⏱️ Rush Shift unlocked", "Start one from the Jobs page", "good")
		end
		if result.level == SprintConfig.MinLevel then
			Toasts.notice("🏁 City Sprint unlocked", "This week's race is on the Jobs page", "good")
		end
		if result.level == DepotConfig.MinLevel then
			Toasts.notice("🏢 Your depot is open", "Hire couriers who earn while you drive", "good")
		end
	end)
	Store.on("SprintResult", function(result)
		Audio.play(if result.medal > 0 then "Complete" else "Late")
		local medal = SprintConfig.Medals[result.medal]
		local body = string.format("%.2f seconds", result.seconds) .. (if result.best then ", your best this week" else "")
		Toasts.notice(
			if medal then `{medal.icon} City Sprint: {medal.name}!` else "🏁 City Sprint finished",
			if result.cash > 0 then `{body}  ·  +{Format.money(result.cash)}` else body,
			if medal then "good" else nil
		)
	end)
	local passed = 1
	Store.on("Sprint", function(sprint)
		if sprint.active and sprint.next > passed then
			Audio.play("NearMiss", 1, 1 + sprint.next * 0.04)
		end
		passed = sprint.next
	end)
	Store.on("ShiftResult", function(result)
		Audio.play(if result.medal > 0 then "Complete" else "Late")
		local medal = RewardConfig.Shift.Medals[result.medal]
		local count = `{result.drops} on-time drop{if result.drops == 1 then "" else "s"}` .. (if result.record then ", a new best" else "")
		Toasts.notice(
			if medal then `{medal.icon} Shift over: {medal.name}!` else "Shift over",
			if medal then `{count}  ·  +{Format.money(result.cash)}` else `{count}. {RewardConfig.Shift.Medals[1].drops} earns bronze`,
			if medal then "good" else nil
		)
	end)
	Store.on("LevelUp", function(result)
		for _, stats in VehicleConfig.List do
			if stats.level == result.level then
				Toasts.notice(`🚗 {stats.name} unlocked`, `Now on sale at Rush Motors for {Format.money(stats.price)}`, "good")
			end
		end
	end)
	Store.on("Purchased", function(item)
		Audio.play("Purchase")
		Toasts.notice(`{item.name} is yours`, item.text, "good")
	end)
end

return Toasts
