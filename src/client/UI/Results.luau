--!strict
--[[
	The pay-off after every delivery. The pay counts up line by line, the total lands with a stamp and confetti, and
	"Next up" sells the best car there is money for, if it is a step up. Until then it sells the cheapest part the car still
	needs, then the one after that, without leaving the screen. A first part is fitted in the garage instead.

	It never takes the controls away: the game stays visible behind it, and driving off puts it away once the money
	has been counted.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local GoalConfig = require(Shared.GoalConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleStats = require(Shared.VehicleStats)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Settings = require(script.Parent.Parent.Settings)
local Store = require(script.Parent.Parent.Store)
local ParcelToss = require(script.Parent.Parent.World.ParcelToss)
local Kit = require(script.Parent.Plate)
local Preview = require(script.Parent.Preview)
local C = Kit.Color

local Results = {}

local WIDE, TALL, HEAD = 940, 664, 70
local LEFT, RIGHT = 446, 422 -- widths of the two columns
local ROWS = 332 -- height of the list of pay
local gui: ScreenGui
local shade: Frame
local stage: Frame
local scale: UIScale
local shop: Frame -- the "Next up" plate
local offer: Frame -- what is in it, thrown out and replaced after each purchase
local open, counted = false, false
local coming: any = nil -- the result that is shown once the parcel has landed
local visit = 0 -- counts showings, so an old animation can tell it is no longer wanted
local combo = 0 -- purchases in a row, each a note higher
local hovering = false
local onClose: { () -> () } = {}

-- What happened on the way, which only this player's device sees -----------------------------------
local trip = { top = 0, misses = 0, drift = 0 }
local function newTrip()
	trip = { top = 0, misses = 0, drift = 0 }
end

-- What the pay lines are about
local PICTURES = { -- first match wins
	{ "[Rr]aider", "raider" },
	{ "Regular", "letter" },
	{ "Rain", "rain" },
	{ "Rush", "chart" },
	{ "Surge", "chart" },
	{ "boost", "double" },
	{ "treat", "heart" },
	{ "Courier", "crown" },
	{ "friends", "friends" },
	{ "Streak", "flame" },
	{ "Speed", "express" },
	{ "Damage", "fragile" },
	{ "Late", "warn" },
	{ "bonus", "car" },
	{ "%dx$", "depot" }, -- the city
}
local function pictureOf(label: string, job: any, first: boolean): string
	if first then
		return DeliveryConfig.icon(job)
	end
	for _, entry in PICTURES do
		if label:find(entry[1]) then
			return entry[2]
		end
	end
	return "cash"
end

-- Notes that fly out of the total
local function shower(parent: GuiObject, at: UDim2, count: number)
	for i = 1, count do
		local side = math.random(26, 44)
		local note = Kit.icon(parent, if i % 4 == 0 then "coin" else "cash", 0, 0, side, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = at,
			Rotation = math.random(-40, 40),
			ZIndex = 20,
		})
		local out = UDim2.fromOffset(math.random(-260, 260), math.random(-220, -60))
		Kit.tween(note, 0.45, { Position = at + out }, Enum.EasingStyle.Quad)
		task.delay(0.4, function()
			Kit.tween(note, 0.6, { Position = at + out + UDim2.fromOffset(0, 260), ImageTransparency = 1, Rotation = math.random(-200, 200) })
			task.wait(0.65)
			note:Destroy()
		end)
	end
end

-- Next up ----------------------------------------------------------------------------------------
type Offer = { kind: "part" | "car", id: string, name: string, line: string, text: string, icon: string, price: number, stage: number }

local function carOffer(p: any, car: any, line: string): Offer
	local now, new = VehicleConfig.ById[p.equipped].payBonus, car.payBonus
	local text = car.tagline
	if new > now then
		text = `+{math.floor((new - 1) * 100 + 0.5)}% pay on every delivery`
		text ..= if now > 1 then `. Yours has +{math.floor((now - 1) * 100 + 0.5)}%` else ""
	end
	return { kind = "car", id = car.id, name = car.name, line = line, text = text, icon = "car", price = car.price, stage = 0 }
end

-- The best car there is money for, else the cheapest part the car in use still needs, else the next car to save for
function Results.next(p: any): Offer?
	local car, better = GoalConfig.nextCar(p)
	if car and better and p.cash >= car.price then
		return carOffer(p, car, "Time for a new car")
	end
	local levels, best = p.upgrades[p.equipped] or {}, nil :: Offer?
	for _, id in VehicleStats.UpgradeOrder do
		local part, level = VehicleStats.Upgrades[id], levels[id] or 0
		if level < VehicleStats.MaxUpgrade then
			local price = VehicleStats.upgradeCost(p.equipped, level + 1)
			if not best or price < best.price then
				best = {
					kind = "part",
					id = id,
					name = part.stages[level + 2].name,
					line = `{part.name} stage {level + 1}`,
					text = part.text:gsub(" a stage$", ""),
					icon = part.icon,
					price = price,
					stage = level + 1,
				}
			end
		end
	end
	return best or if car then carOffer(p, car, "Your car is maxed out. New car") else nil
end

-- The very first part is fitted in the garage, not here, so that everyone finds out it is there and how it works
local function garageFirst(p: any): boolean
	local item = Results.next(p)
	return item ~= nil and item.kind == "part" and p.cash >= item.price and not GoalConfig.upgraded(p)
end

local function toGarage()
	Results.close()
	require(script.Parent.Phone).open("Garage")
end

local buying = false
local renderOffer: (boolean) -> ()

local function buy(item: Offer)
	local p = Store.get("Profile")
	if buying or not p then
		return
	elseif p.cash < item.price then
		Audio.play("Late")
		Kit.pop(shop, 0.97, 1, 0.3)
		return
	end
	buying = true
	local ok, message
	if item.kind == "part" then
		ok, message = Net.call("BuyUpgrade", p.equipped, item.id)
	else
		ok, message = Net.call("BuyVehicle", item.id)
	end
	if not ok then
		buying = false
		require(script.Parent.Toasts).notice(tostring(message or "Try again in a moment"), nil, "warn")
		return
	end
	combo += 1
	Audio.play(if item.kind == "car" then "Fanfare" else "Purchase", nil, math.min(1 + 0.09 * (combo - 1), 1.9))
	-- flash, a tick over the picture, then the old offer slides away and the next one comes in
	local flash = Kit.new(
		"Frame",
		{ Name = "Flash", Parent = shop, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bright, BackgroundTransparency = 0.35, ZIndex = 12 }
	)
	Kit.tween(flash, 0.45, { BackgroundTransparency = 1 })
	task.delay(0.5, flash.Destroy, flash)
	Kit.burst(shop)
	Kit.pop(shop, 1.06, 1, 0.35)
	local old = offer
	local tick = Kit.icon(old, "check", 24, 58, 88, { ZIndex = 14 })
	Kit.pop(tick, 0.2, 1, 0.3)
	for _, child in old:GetChildren() do -- the words go where the stages are
		if child.Name == "Pip" then
			child:Destroy()
		end
	end
	local done = Kit.label({
		Parent = old,
		Text = if item.kind == "car" then "ALL YOURS!" elseif combo > 1 then `FITTED! x{combo}` else "FITTED!",
		Font = Kit.Black,
		TextSize = 34,
		TextColor3 = C.bright,
		Outline = 3,
		Size = UDim2.new(1, -16, 0, 40),
		Position = UDim2.fromOffset(0, 12),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 14,
	})
	Kit.pop(done, 0.4, 1, 0.3)
	task.wait(0.55)
	buying = false
	if open then
		Kit.tween(old, 0.2, { Position = UDim2.fromScale(-1.1, 0) })
		task.wait(0.15)
		renderOffer(true)
	end
end

local function plain(words: string, y: number, size: number, color: Color3, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = {
		Parent = offer,
		Text = words,
		Position = UDim2.fromOffset(142, y),
		Size = UDim2.fromOffset(RIGHT - 156, size + 6),
		TextSize = size,
		TextColor3 = color,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
	}
	for name, value in props or {} do
		p[name] = value
	end
	return Kit.label(p)
end

function renderOffer(slide: boolean)
	local p = Store.get("Profile")
	if not p then
		return
	end
	Kit.clear(shop.Clip)
	offer = Kit.new("Frame", { Name = "Offer", Parent = shop.Clip, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	local item = Results.next(p)
	plain("NEXT UP", 10, 25, C.orange, { Position = UDim2.fromOffset(18, 10), Font = Kit.Black, Outline = 1.5 })
	if not item then
		plain("You own it all. Legend!", 90, 24, C.amber, { Position = UDim2.fromOffset(18, 90) })
		return
	end
	local ready, lesson = p.cash >= item.price, garageFirst(p)
	local box = Kit.new("Frame", {
		Name = "Picture",
		Parent = offer,
		Position = UDim2.fromOffset(18, 48),
		Size = UDim2.fromOffset(108, 104),
		BackgroundColor3 = C.line,
	}, { Kit.corner(12), Kit.stroke(C.edge, 2) })
	if item.kind == "car" then
		Preview.create(box, item.id, nil, { Size = UDim2.fromScale(1, 1) })
	else
		Kit.icon(box, item.icon, 12, 10, 84)
	end
	plain(item.line:upper(), 46, 15, C.muted)
	plain(item.name:upper(), 64, 24, C.text, { Font = Kit.Black })
	plain(item.text, 92, 13, C.muted, {
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		Size = UDim2.fromOffset(RIGHT - 160, 30),
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	plain(Format.money(item.price), 120, 30, C.amber, { Font = Kit.Black, Outline = 2 })
	if item.kind == "part" then
		for i = 1, VehicleStats.MaxUpgrade do
			Kit.new("Frame", {
				Name = "Pip",
				Parent = offer,
				Position = UDim2.fromOffset(RIGHT - 22 - (VehicleStats.MaxUpgrade - i + 1) * 34, 18),
				Size = UDim2.fromOffset(28, 10),
				BackgroundColor3 = if i < item.stage then C.bright elseif i == item.stage then C.amber else C.line,
			}, { Kit.corner(4), Kit.stroke(C.edge, 1) })
		end
	end
	local button = Kit.button({
		Name = if lesson then "OfferGarage" else "QuickBuy",
		Parent = offer,
		Text = if lesson then "Garage" elseif ready then "Buy" else "Saving",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(RIGHT - 16, 110),
		Size = UDim2.fromOffset(122, 50),
		TextSize = if lesson then 24 else 28,
		BackgroundColor3 = if lesson then C.orange elseif ready then C.accent else C.raised,
		ZIndex = 5,
	}, function()
		if lesson then
			toGarage()
		else
			buy(item)
		end
	end)
	local bar, fill =
		Kit.bar({ Parent = offer, Position = UDim2.fromOffset(18, 168), Size = UDim2.fromOffset(RIGHT - 36, 20) }, if ready then C.bright else C.amber)
	bar.Name = "Progress"
	local share = math.clamp(p.cash / item.price, 0, 1)
	Kit.tween(fill, 0.7, { Size = UDim2.fromScale(share, 1) })
	plain(
		if lesson
			then "Fit your first part in the garage!"
			elseif ready then "You can afford this now!"
			else `{Format.money(item.price - p.cash)} to go  ({math.floor(share * 100)}%)`,
		192,
		17,
		if ready then C.bright else C.text,
		{ Position = UDim2.fromOffset(18, 192), Size = UDim2.fromOffset(RIGHT - 36, 22), TextXAlignment = Enum.TextXAlignment.Center }
	)
	if slide then
		offer.Position = UDim2.fromScale(1.1, 0)
		Kit.tween(offer, 0.35, { Position = UDim2.fromScale(0, 0) }, Enum.EasingStyle.Back)
		Audio.play("Whoosh", 0.5)
	end
	if ready then -- the button breathes, so the eye goes to it
		task.spawn(function()
			while button.Parent and open do
				task.wait(1.1)
				if not hovering and button.Parent then
					Kit.pop(button, 1.07, 1, 0.5)
				end
			end
		end)
	end
end

-- The screen -------------------------------------------------------------------------------------
local function fact(parent: Instance, i: number, name: string, value: string, best: boolean?)
	local x, y = 18 + (i - 1) % 2 * 202, 10 + (i - 1) // 2 * 53
	Kit.label({ Parent = parent, Text = name, TextColor3 = C.muted, TextSize = 14, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(196, 17) })
	Kit.label({
		Parent = parent,
		Text = if best then `{value}  (BEST)` else value,
		TextColor3 = if best then C.amber else C.text,
		Font = Kit.Black,
		TextSize = 21,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(x, y + 17),
		Size = UDim2.fromOffset(194, 26),
	})
end

local function build(result: any)
	Kit.clear(stage)
	local payout, job, p = result.payout, result.job, Store.get("Profile")
	local good, mine = payout.onTime, visit
	local function current(): boolean
		return open and visit == mine
	end
	local panel = Kit.block({ Name = "Panel", Parent = stage, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, Active = true }, { rim = C.orange })
	Kit.header(panel, if good then "cash" else "express", if good then "Delivered!" else "Delivered late", HEAD, Results.close)

	-- the pay
	local list = Kit.block({ Name = "Pay", Parent = panel, Position = UDim2.fromOffset(26, HEAD + 24), Size = UDim2.fromOffset(LEFT, ROWS) })
	local lost = p and p.lostStreak or 0
	local saver = MonetizationConfig.ByKey.StreakSaver
	local offerSaver = not good and lost >= 3 and saver.id > 0
	local foot = if offerSaver then 58 elseif good and result.streak > 1 then 42 else 0
	local tall = math.min(54, (ROWS - 14 - foot) / math.max(#payout.lines, 1))
	local rows: { Frame } = {}
	for i, line in payout.lines do
		local row = Kit.new("Frame", {
			Parent = list,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(16, 7 + (i - 1) * tall),
			Size = UDim2.new(1, -32, 0, tall),
			Visible = false,
		})
		local size = math.min(23, tall * 0.62)
		Kit.icon(row, pictureOf(line.label, job, i == 1), 0, tall * 0.08, tall * 0.84)
		Kit.label({
			Parent = row,
			Text = line.label:upper(),
			Position = UDim2.fromOffset(tall + 10, 0),
			Size = UDim2.new(1, -tall - 126, 1, 0),
			TextSize = size,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		Kit.label({
			Parent = row,
			Text = (if line.amount < 0 then "-" else "") .. Format.money(math.abs(line.amount)),
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 116, 1, 0),
			TextSize = size * 1.16,
			Font = Kit.Black,
			TextColor3 = if line.amount < 0 then C.red else C.cash,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		if i < #payout.lines then
			Kit.new(
				"Frame",
				{ Parent = row, Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.edge, BackgroundTransparency = 0.3 }
			)
		end
		rows[i] = row
	end
	local streakLine: TextLabel? = nil
	if offerSaver then
		Kit.button({
			Name = "Saver",
			Parent = list,
			Icon = "safe",
			Text = `Keep your {lost} streak   {Purchases.price(saver)}`,
			Position = UDim2.new(0, 16, 1, -54),
			Size = UDim2.new(1, -32, 0, 42),
			BackgroundColor3 = C.amber,
			TextSize = 18,
		}, function()
			Purchases.buy(saver)
		end)
	elseif foot > 0 then
		streakLine = Kit.label({
			Parent = list,
			Text = `STREAK x{result.streak}`,
			Font = Kit.Black,
			TextSize = 28,
			TextColor3 = C.amber,
			Outline = 2,
			Position = UDim2.new(0, 0, 1, -44),
			Size = UDim2.new(1, 0, 0, 34),
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
		})
		Kit.tag(streakLine :: TextLabel, "flame", 32)
	end

	-- the total
	local sum = Kit.block({ Name = "Total", Parent = panel, Position = UDim2.fromOffset(26, HEAD + 36 + ROWS), Size = UDim2.fromOffset(LEFT, 128) })
	Kit.label({
		Parent = sum,
		Text = "TOTAL",
		Font = Kit.Black,
		TextColor3 = C.muted,
		TextSize = 26,
		Position = UDim2.fromOffset(20, 8),
		Size = UDim2.fromOffset(160, 32),
	})
	local total = Kit.label({
		Parent = sum,
		Name = "Amount",
		Text = "£0",
		Font = Kit.Black,
		TextSize = 60,
		TextColor3 = if good then C.cash else C.amber,
		Outline = 3,
		Position = UDim2.fromOffset(20, 34),
		Size = UDim2.new(1, -40, 0, 56),
	})
	-- levels: the bar fills by what this delivery earned
	local _, xp = Kit.bar({ Parent = sum, Position = UDim2.fromOffset(20, 100), Size = UDim2.fromOffset(LEFT - 210, 14) }, C.blue)
	local levelText = Kit.label({
		Parent = sum,
		Text = if p then `LEVEL {p.level}  +{result.xp} XP` else "",
		TextSize = 17,
		TextColor3 = C.text,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 95),
		Size = UDim2.fromOffset(166, 24),
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- how it went
	local side = 26 + LEFT + 20
	local facts = Kit.block({ Name = "Facts", Parent = panel, Position = UDim2.fromOffset(side, HEAD + 24), Size = UDim2.fromOffset(RIGHT, 228) })
	local left = result.timeLeft or 0
	fact(facts, 1, "DELIVERED TO", RoadNetwork.LocationById[job.dropoffs[#job.dropoffs]].name)
	fact(facts, 2, "DISTANCE", Format.distance(job.distance))
	fact(facts, 3, "TOP SPEED", table.concat({ Settings.speed(trip.top) } :: { any }, " "))
	fact(facts, 4, if left >= 0 then "TIME TO SPARE" else "LATE BY", Format.time(math.abs(left)))
	fact(facts, 5, "NEAR MISSES", tostring(trip.misses))
	fact(facts, 6, "DRIFTING", string.format("%.1fs", trip.drift))
	fact(facts, 7, "STREAK", tostring(result.streak), p ~= nil and result.streak > 1 and result.streak >= p.bestStreak)
	fact(facts, 8, "DELIVERIES", Format.commas(p and p.deliveries or 1))

	shop = Kit.block({ Name = "NextUp", Parent = panel, Position = UDim2.fromOffset(side, HEAD + 268), Size = UDim2.fromOffset(RIGHT, 228) })
	Kit.new(
		"Frame",
		{ Name = "Clip", Parent = shop, BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6) }
	)
	shop.MouseEnter:Connect(function()
		hovering = true
	end)
	shop.MouseLeave:Connect(function()
		hovering = false
	end)
	renderOffer(false)

	local function go(name: string, key: string, icon: string, text: string, color: Color3, x: number, wide: number, page: string)
		Kit.button({
			Name = name,
			Parent = panel,
			Icon = icon,
			Key = key,
			Text = text,
			Position = UDim2.fromOffset(x, TALL - 76),
			Size = UDim2.fromOffset(wide, 56),
			TextSize = if wide > 300 then 32 else 24,
			BackgroundColor3 = color,
			SelectionOrder = if wide > 300 then -1 else 0, -- a controller starts on the big one
		}, function()
			Results.close()
			require(script.Parent.Phone).open(page)
		end)
	end
	if p and garageFirst(p) then
		go("ToGarage", "G", "car", "Go to the garage", C.orange, 26, LEFT + 20 + RIGHT, "Garage")
	else
		go("NextJob", "N", "briefcase", "Next job", C.accent, 26, LEFT, "Jobs")
		go("ToGarage", "G", "car", "Garage", C.orange, side, 204, "Garage")
		go("ToGoals", "J", "clipboard", "Goals", C.blue, side + 218, 204, "Goals")
	end

	-- the show
	task.spawn(function()
		task.wait(0.3)
		local running = 0
		for i, row in rows do
			if not current() then
				return
			end
			row.Visible = true
			Kit.pop(row, 1.12, 1, 0.22)
			Audio.play("Coin", nil, 1 + 0.07 * i)
			local from, line = running, payout.lines[i]
			running += line.amount
			for step = 1, 5 do
				total.Text = Format.money(math.max(0, from + line.amount * step / 5))
				task.wait(1 / 45)
			end
			Kit.pop(total, 1.06, 1, 0.15)
			task.wait(math.max(0.04, 0.16 - 0.012 * i))
		end
		if not current() then
			return
		end
		total.Text = Format.money(payout.total)
		Kit.pop(total, 1.3, 1, 0.45)
		Audio.play(if good then "Complete" else "Late")
		if good then
			Kit.burst(sum)
			shower(panel, UDim2.fromOffset(26 + LEFT / 2, HEAD + 100 + ROWS), if Kit.touch then 7 else 14)
		end
		if streakLine then
			streakLine.Visible = true
			Kit.pop(streakLine, 0.4, 1, 0.35)
			Audio.play("Streak", nil, math.min(1 + result.streak * 0.04, 1.6))
		end
		if result.best then
			local stamp = Kit.badge({
				Name = "Best",
				Parent = sum,
				Text = "NEW BEST DELIVERY!",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -14, 0, 12),
				Size = UDim2.fromOffset(206, 30),
				ZIndex = 5,
			}, C.amber, 17)
			Kit.pop(stamp, 2.2, 1, 0.35)
		end
		if p and p.xpNeeded > 0 then
			local rose = p.xpInto < result.xp
			xp.Size = UDim2.fromScale(math.clamp((p.xpInto - result.xp) / p.xpNeeded, 0, 1), 1)
			if rose then
				Kit.tween(xp, 0.35, { Size = UDim2.fromScale(1, 1) })
				task.wait(0.38)
				if not current() then
					return
				end
				xp.Size = UDim2.fromScale(0, 1)
				levelText.Text, levelText.TextColor3 = `LEVEL {p.level}!`, C.amber
				Kit.pop(levelText, 1.6, 1, 0.4)
				Audio.play("LevelUp")
			end
			Kit.tween(xp, 0.6, { Size = UDim2.fromScale(math.clamp(p.xpInto / p.xpNeeded, 0, 1), 1) })
		end
		task.wait(0.8)
		if visit == mine then
			counted = true -- driving off may close it now
		end
	end)
end

-- Also while it is about to open, so nothing else takes its place meanwhile
function Results.isOpen(): boolean
	return open or coming ~= nil
end

-- Calls back whenever the screen has been put away
function Results.onClose(callback: () -> ())
	table.insert(onClose, callback)
end

function Results.show(result: any)
	coming = nil
	open, counted, combo, hovering = true, false, 0, false
	visit += 1
	build(result)
	gui.Enabled = true
	Kit.panel("Results", true)
	shade.BackgroundTransparency = 1
	Kit.tween(shade, 0.3, { BackgroundTransparency = 0.5 })
	Kit.pop(stage, 0.75, 1, 0.4)
end

function Results.close()
	if not open and not coming then
		return
	end
	open, coming = false, nil
	gui.Enabled = false
	Kit.panel("Results", false)
	for _, callback in onClose do
		callback()
	end
end

function Results.start()
	gui = Kit.screen("Results", 19)
	gui.Enabled = false
	shade = Kit.new("Frame", {
		Name = "Shade",
		Parent = gui,
		Position = UDim2.fromOffset(-Kit.Bleed, 0),
		Size = UDim2.new(1, Kit.Bleed * 2, 1, 0),
		BackgroundColor3 = C.black,
		BackgroundTransparency = 0.5,
		ZIndex = 0,
	})
	scale = Kit.scale()
	stage = Kit.new("Frame", {
		Name = "Stage",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDE, TALL),
	}, { scale })
	Kit.onLayout(function()
		local camera = Workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		Kit.setRest(scale, math.clamp(math.min((size.X - 40) / WIDE, (size.Y - 36) / TALL), 0.4, 1.35))
	end)
	Store.on("Completed", function(result)
		-- the parcel is on its way to the door; the pay is counted once it is there
		local wait = ParcelToss.throw(result.job, #result.job.dropoffs)
		if wait <= 0 then
			Results.show(result)
			return
		end
		coming = result
		task.wait(wait + 0.35)
		if coming == result then
			Results.show(result)
		end
	end)
	Store.on("Profile", function() -- cash that arrives while it is open can make the next part affordable
		if open and not buying then
			renderOffer(false)
		end
	end)

	local job = ""
	Store.on("Delivery", function(d)
		if d and d.job.id ~= job then
			job = d.job.id
			newTrip()
		end
	end)
	Store.on("NearMiss", function()
		trip.misses += 1
	end)
	local away = 0 -- seconds of driving off
	RunService.Heartbeat:Connect(function(dt)
		local speed = if DriveController.ride then math.abs(DriveController.telemetry.forwardSpeed) else 0
		if Store.get("Delivery") then
			trip.top = math.max(trip.top, speed)
			trip.drift += if DriveController.driftCharge > 0 then dt else 0
		end
		away = if open and counted and not hovering and not buying and DriveController.throttle > 0 and speed > 18 then away + dt else 0
		if away > 0.6 then
			Results.close()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if open and not processed and input.KeyCode == Enum.KeyCode.Backspace then
			Results.close()
		end
	end)
end

return Results
