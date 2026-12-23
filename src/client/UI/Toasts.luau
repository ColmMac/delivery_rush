--!strict
-- Short notices, the delivery receipt and level-up banner. Nothing here ever takes over the controls.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local MonetizationConfig = require(Shared.MonetizationConfig)

local Audio = require(script.Parent.Parent.Audio)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local C = Kit.Color

local Toasts = {}
local stack: Frame
local receiptHolder: Frame
local order = 0
local stackTop = 0 -- resting height of the stack
local receiptCard: Frame? = nil

-- Notices sit under the delivery card, or under the receipt while one is showing
local function placeStack()
	local y = stackTop
	local camera = Workspace.CurrentCamera
	if receiptCard and camera then
		y = math.max(y, camera.ViewportSize.Y * 0.2 + 40 + receiptCard.Size.Y.Offset * receiptHolder.UIScale.Scale + 10)
	end
	stack.Position = UDim2.new(0.5, 0, 0, y)
end

type Notice = { title: string, body: string?, tone: string?, icon: string? }
local waiting: { Notice } = {}
local showing = 0
local show: (Notice) -> ()

-- Notices take turns, so a level-up cannot push a goal reward off the screen before it is read
local function pump()
	-- on a phone the space under a receipt holds one notice before it reaches the driving buttons
	local room = if Kit.touch and receiptCard then 1 else 3
	while #waiting > 0 and showing < room and not Store.get("Cutscene") do
		show(table.remove(waiting, 1) :: Notice)
	end
end

function Toasts.notice(title: string, body: string?, tone: string?, icon: string?)
	local notice = { title = title, body = body, tone = tone, icon = icon }
	if tone == "warn" or tone == "bad" then
		table.insert(waiting, 1, notice) -- answers something the player just did
	else
		table.insert(waiting, notice)
	end
	pump()
end

function show(notice: Notice)
	local title, body, tone = notice.title, notice.body, notice.tone
	order += 1
	showing += 1
	local color = if tone == "good" then C.accentDark elseif tone == "warn" then C.orange elseif tone == "bad" then C.red else C.blue
	local sign = notice.icon or (if tone == "good" then "check" elseif tone == "warn" then "warn" elseif tone == "bad" then "cross" else "info")
	local toast =
		Kit.block({ Name = "Toast", LayoutOrder = order, Size = UDim2.fromOffset(360, if body then 58 else 42), BackgroundColor3 = color, Parent = stack })
	local side = if body then 50 else 38
	Kit.icon(toast, sign, 27, 0, side, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 29, 0.5, 0) })
	Kit.label({
		Parent = toast,
		Text = title,
		Position = UDim2.fromOffset(52, if body then 6 else 9),
		Size = UDim2.new(1, -62, 0, 24),
		TextSize = 20,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	if body then
		Kit.label({
			Parent = toast,
			Text = body,
			Position = UDim2.fromOffset(52, 31),
			Size = UDim2.new(1, -62, 0, 19),
			TextSize = 15,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	local scale = Kit.new("UIScale", { Scale = 0.7, Parent = toast })
	Kit.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(3.4, function()
		Kit.tween(scale, 0.2, { Scale = 0 })
		task.wait(0.2)
		toast:Destroy()
		showing -= 1
		pump()
	end)
end

local function receipt(result: any)
	Kit.clear(receiptHolder)
	local payout, job = result.payout, result.job
	local good = payout.onTime
	local saver = MonetizationConfig.ByKey.StreakSaver
	local profile = Store.get("Profile")
	local lost = if profile then profile.lostStreak or 0 else 0
	local offerSaver = not good and lost >= 3 and saver.id > 0
	local height = 132 + 23 * #payout.lines + (if offerSaver then 54 else 0)

	local card = Kit.block({
		Name = "Receipt",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(350, height),
		BackgroundColor3 = C.bg,
		Parent = receiptHolder,
	}, 20)
	local banner = Kit.block({
		Parent = card,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -18),
		Size = UDim2.fromOffset(300, 52),
		Rotation = -2,
		BackgroundColor3 = if good then C.accent else C.orange,
		ZIndex = 3,
	}, 16)
	Kit.label({
		Parent = banner,
		Text = if good then "DELIVERED!" else "DELIVERED LATE",
		Size = UDim2.fromScale(1, 1),
		TextSize = 32,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local item = Kit.label({
		Parent = card,
		Text = `{job.item}  +{result.xp} XP`,
		Position = UDim2.fromOffset(12, 39),
		Size = UDim2.new(1, -24, 0, 20),
		TextSize = 16,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	Kit.tag(item, DeliveryConfig.icon(job), 26)
	if good then
		Kit.burst(card)
	end
	receiptCard = card
	placeStack()
	for i, line in payout.lines do
		local y = 41 + i * 23
		Kit.label({ Parent = card, Text = line.label, Position = UDim2.fromOffset(20, y), Size = UDim2.new(0.65, 0, 0, 20), TextSize = 16 })
		Kit.label({
			Parent = card,
			Text = (if line.amount < 0 then "-" else if i == 1 then "" else "+") .. Format.money(math.abs(line.amount)),
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -20, 0, y),
			Size = UDim2.new(0.35, 0, 0, 20),
			TextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = if line.amount < 0 then C.red elseif i > 1 then C.cash else C.text,
		})
	end
	local bottom = 76 + 23 * #payout.lines
	local total = Kit.label({
		Parent = card,
		Text = "£0",
		Position = UDim2.fromOffset(20, bottom),
		Size = UDim2.new(1, -40, 0, 42),
		TextSize = 40,
		TextColor3 = if good then C.cash else C.amber,
	})
	if good and result.streak > 1 then
		local run = Kit.label({
			Parent = card,
			Text = `{result.streak} streak`,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -20, 0, bottom + 9),
			Size = UDim2.fromOffset(150, 24),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 20,
			TextColor3 = C.amber,
		})
		Kit.tag(run, "flame")
	end
	if offerSaver then
		Kit.button({
			Parent = card,
			Icon = "saver",
			Text = `Keep your {lost} streak   {Purchases.price(saver)}`,
			Position = UDim2.new(0, 20, 0, bottom + 48),
			Size = UDim2.new(1, -40, 0, 44),
			BackgroundColor3 = C.orange,
			TextSize = 17,
		}, function()
			Purchases.buy(saver)
		end)
	end
	local scale = Kit.new("UIScale", { Scale = 0.6, Parent = card })
	Kit.tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	task.spawn(function()
		for i = 1, 24 do
			total.Text = Format.money(payout.total * (1 - (1 - i / 24) ^ 3))
			task.wait(1 / 40)
		end
	end)
	task.delay(if offerSaver then 9 else 5.5, function()
		if card.Parent then
			Kit.tween(scale, 0.25, { Scale = 0 })
			task.wait(0.25)
			card:Destroy()
			if receiptCard == card then
				receiptCard = nil
				placeStack()
				pump()
			end
		end
	end)
end

function Toasts.start()
	local gui = Kit.screen("Toasts", 30)
	stack = Kit.new("Frame", {
		Name = "Stack",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(360, 200),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { Kit.list(8, false, Enum.HorizontalAlignment.Center), Kit.scale() })
	Kit.onLayout(function(inset, scale)
		-- below the delivery card and the raid meter, or at the very top while a window is open
		stackTop = if Kit.panelOpen() then 8 else inset + 12 + 138 * scale
		placeStack()
	end)
	receiptHolder = Kit.new("Frame", {
		Name = "ReceiptHolder",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.2, 40),
		Size = UDim2.fromOffset(340, 300),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { Kit.scale() })

	Store.on("Cutscene", pump)
	Store.on("Notice", function(n)
		Audio.play(n.sound or "Notify")
		Toasts.notice(n.title, n.body, n.tone, n.icon)
	end)
	Store.on("Completed", function(result)
		Audio.play(if result.payout.onTime then "Complete" else "Late")
		receipt(result)
	end)
	Store.on("LevelUp", function(result)
		Audio.play("Purchase")
		Toasts.notice(`Level {result.level}!`, `Level-up bonus {Format.money(result.cash)}`, "good")
		for _, id in DeliveryConfig.Order do
			local t = DeliveryConfig.Types[id]
			if t.minLevel == result.level then
				Toasts.notice(`{t.name} unlocked`, t.blurb, "good", t.icon)
			end
		end
	end)
	Store.on("Purchased", function(item)
		Audio.play("Purchase")
		Toasts.notice(`{item.name} is yours`, item.text, "good")
	end)
end

return Toasts
