--!strict
--[[
	The garage: a full-screen menu over the 3D workshop (World/Workshop), with the car turning on its table.

	Home > Change car, Performance, Paint and wraps, Wheels and body, Effects. A car is driven from the moment it is bought. Everything can be tried on the car first: picking a car, a part or
	a colour only changes what is on show, and the price is always on the button that buys it. The server checks
	every purchase again (EconomyService).
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local GoalConfig = require(Shared.GoalConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)
local PaintConfig = require(Shared.PaintConfig)
local StyleConfig = require(Shared.StyleConfig)
local UnlockConfig = require(Shared.UnlockConfig)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleStats = require(Shared.VehicleStats)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Settings = require(script.Parent.Parent.Settings)
local Store = require(script.Parent.Parent.Store)
local Workshop = require(script.Parent.Parent.World.Workshop)
local Kit = require(script.Parent.Kit)
local Preview = require(script.Parent.Preview)
local Prompts = require(script.Parent.Prompts)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Garage = {}

type Page = "Home" | "Cars" | "Performance" | "Looks" | "Body" | "Effects"
type Card = { button: TextButton, ring: UIStroke, line: TextLabel, picture: Frame, draw: (() -> ())?, update: (Card) -> (), pick: () -> () }

local GOLD = C.amber
local RARITY = {
	{ name = "Common", color = Color3.fromRGB(150, 160, 178) },
	{ name = "Uncommon", color = Color3.fromRGB(72, 184, 92) },
	{ name = "Rare", color = Color3.fromRGB(58, 142, 246) },
	{ name = "Epic", color = Color3.fromRGB(162, 88, 246) },
	{ name = "Legendary", color = Color3.fromRGB(250, 170, 40) },
}
local PAGES: { [string]: { title: string, slots: { string }? } } = {
	Home = { title = "Garage" },
	Cars = { title = "Change car" },
	Performance = { title = "Performance" },
	Looks = { title = "Paint and wraps", slots = { "paint", "wrap", "wrapTone", "accent", "tint" } },
	Body = { title = "Wheels and body", slots = { "wheels", "rim", "spoiler", "bumper", "skirts", "topper" } },
	Effects = { title = "Effects", slots = { "glow", "glowStyle", "smoke", "flame", "marks" } },
}
-- which side of the car to show for each slot (radians, 0 is nose on), and whether to move in on the wheels
local SIDE = {
	wrap = -0.85,
	wrapTone = -0.85,
	glow = -0.7,
	glowStyle = -0.7,
	smoke = 2.2,
	flame = 2.5,
	marks = 2.6,
	spoiler = 2.5,
	bumper = -0.45,
	skirts = 1.2,
	wheels = 1.25,
	rim = 1.25,
	tint = -0.8,
	topper = -0.6,
}
local GLOW_NAMES = { "Ice", "Ocean", "Violet", "Hot pink", "Red alert", "Ember", "Sunbeam", "Slime", "Mint", "White out" }

local gui: ScreenGui
local open = false
local page: Page = "Home"
local tab = "" -- a part on the Performance page, a slot on Looks and Body
local car = GameConfig.StarterVehicle -- on show
local stage = 0 -- part stage on show
local mixing = false
local draft: StyleConfig.Style = {}
local cards: { Card } = {}
local chosen = 1 -- index of the highlighted card, for keys and controllers
local restore: (() -> ())? = nil
local leave: (() -> ())? = nil -- where Back goes when a look was opened from another screen
local busy = false
local slide: ((number) -> ())? = nil -- the colour slider or scroll bar being held

local scales: { UIScale } = {}
local top: Frame
local title: TextLabel
local wallet: TextLabel
local tabs: Frame
local row: ScrollingFrame
local scroll: Frame -- the bar under the cards
local groove: TextButton
local thumb: Frame
local info: Frame
local stats: Frame
local barBox: Frame
local buttons: Frame
local mixer: Frame
local hints: TextLabel
local width, factor = 1180, 1
local rowTotal, rowShown = 0, 0 -- length of all the cards, and how much of it fits

local render: () -> ()

local function profile(): any
	return Store.get("Profile")
end

local function saved(): StyleConfig.Style
	local p = profile()
	return p and p.styles[car] or {}
end

local function owned(): boolean
	local p = profile()
	return p ~= nil and p.owned[car] == true
end

local function levels(): { [string]: number }
	local p = profile()
	return p and p.upgrades[car] or {}
end

local function rarity(cost: number): number
	return if cost <= 700 then 1 elseif cost <= 2000 then 2 elseif cost <= 6000 then 3 elseif cost <= 18000 then 4 else 5
end

local function panel(props: { [string]: any }, radius: number?): Frame
	props.BackgroundColor3 = props.BackgroundColor3 or C.night
	props.BackgroundTransparency = props.BackgroundTransparency or 0.12
	return Kit.new("Frame", props, { Kit.corner(radius or 12), Kit.edge() })
end

-- Cards ------------------------------------------------------------------------------------------------
type CardLook = { name: string, width: number, title: string, color: Color3, tag: string?, draw: ((Frame) -> ())?, badge: string? }

local function addCard(look: CardLook, update: (Card) -> (), pick: () -> ()): Card
	local index = #cards + 1
	local ring = Kit.stroke(look.color, 1, 0.5)
	local button = Kit.new("TextButton", {
		Name = look.name,
		Parent = row,
		LayoutOrder = index,
		Size = UDim2.fromOffset(look.width, 142),
		BackgroundColor3 = C.night,
	}, { Kit.corner(12), ring }) :: TextButton
	Kit.new(
		"Frame",
		{ Parent = button, Name = "Tint", Size = UDim2.fromScale(1, 1), BackgroundColor3 = look.color, BackgroundTransparency = 0 },
		{ Kit.corner(12), Kit.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.96, 0.8) }) }
	)
	local picture = Kit.new("Frame", {
		Parent = button,
		Name = "Picture",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 8),
		Size = UDim2.new(1, -12, 0, 84),
		ZIndex = 2,
	})
	Kit.label({
		Parent = button,
		Name = "Title",
		Text = look.title,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 92),
		Size = UDim2.new(1, -12, 0, 22),
		TextSize = 17,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	local line = Kit.label({
		Parent = button,
		Name = "Line",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 114),
		Size = UDim2.new(1, -12, 0, 19),
		TextSize = 14,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	if look.tag then
		Kit.label({
			Parent = button,
			Text = look.tag,
			Position = UDim2.fromOffset(10, 6),
			Size = UDim2.new(1, -20, 0, 14),
			TextSize = 12,
			TextColor3 = look.color,
			ZIndex = 4,
		})
	end
	if look.badge then
		Kit.prompt(button, look.badge, 24, { Position = UDim2.fromOffset(8, 8), ZIndex = 4 })
	end
	local drawIn = look.draw
	local card: Card = {
		button = button,
		ring = ring,
		line = line,
		picture = picture,
		update = update,
		pick = pick,
		draw = if drawIn
			then function()
				drawIn(picture)
			end
			else nil,
	}
	cards[index] = card
	button.MouseEnter:Connect(function()
		if not Kit.touch then
			Kit.pop(button, nil, 1.03, 0.15)
		end
	end)
	button.MouseLeave:Connect(function()
		Kit.pop(button, nil, 1, 0.15)
	end)
	button.Activated:Connect(function()
		chosen = index
		Audio.play("Click")
		if page ~= "Home" then
			Net.track("Tried")
		end
		pick()
	end)
	return card
end

-- Marks a card as the one on show and writes its bottom line
local function mark(card: Card, active: boolean, color: Color3, text: string, tone: Color3)
	card.ring.Color, card.ring.Thickness, card.ring.Transparency = if active then C.amber else color, if active then 2.5 else 1, if active then 0 else 0.5
	card.line.Text, card.line.TextColor3 = text, tone
end

local function lock(card: Card, on: boolean)
	local icon = card.button:FindFirstChild("Lock") :: GuiObject?
	if on and not icon then
		Kit.icon(
			card.button,
			"@lock",
			0,
			0,
			24,
			{ Name = "Lock", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), ImageTransparency = 0.15, ZIndex = 5 }
		)
	elseif icon then
		icon.Visible = on
	end
end

-- Pictures are only drawn once their card scrolls into view: thirty cars at once is a lot for a phone
local function drawVisible()
	local from = row.CanvasPosition.X / factor
	local x = 0
	for _, card in cards do
		local w = card.button.Size.X.Offset
		if card.draw and x + w > from - 160 and x < from + width + 160 then
			local draw = card.draw
			card.draw = nil
			draw()
		end
		x += w + 10
	end
end

local function scrollRoom(): number
	return math.max(0, rowTotal - rowShown) * factor
end

local function drawThumb()
	local room = scrollRoom()
	scroll.Visible = room > 0
	if room > 0 then
		local size = math.max(rowShown / rowTotal, 0.08)
		thumb.Size = UDim2.fromScale(size, 1)
		thumb.Position = UDim2.fromScale(math.clamp(row.CanvasPosition.X / room, 0, 1) * (1 - size), 0)
	end
end

-- Most of a screenful of cards at a time
local function pageCards(by: number)
	local x = math.clamp(row.CanvasPosition.X + by * rowShown * 0.75 * factor, 0, scrollRoom())
	Kit.tween(row, 0.35, { CanvasPosition = Vector2.new(x, 0) })
end

-- A model from the parts catalogue (or a wheel) as a still picture
local modelPicture = Preview.part

local function partSource(name: string): Instance?
	local parts = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Parts")
	return parts and parts:FindFirstChild(name)
end

-- Numbers on the right ---------------------------------------------------------------------------------
local BEST: { [string]: number } = { topSpeed = 0, accel = 0, grip = 0, brake = 0, steerHigh = 0, nitroSize = 0 }
do
	local all = {}
	for _, part in VehicleStats.UpgradeOrder do
		all[part] = VehicleStats.MaxUpgrade
	end
	for _, entry in VehicleConfig.List do
		local s = VehicleStats.effective(entry.id, all)
		for key, value in BEST do
			BEST[key] = math.max(value, s[key])
		end
	end
end
local ROWS = {
	{ key = "topSpeed", name = "Top speed" },
	{ key = "accel", name = "Launch" },
	{ key = "grip", name = "Grip" },
	{ key = "brake", name = "Brakes" },
	{ key = "steerHigh", name = "Handling" },
	{ key = "nitroSize", name = "Nitro" },
}
local LETTERS = { "D", "C", "B", "A", "S" }

local function rating(s: any): number
	local sum = 0
	for _, key in { "topSpeed", "accel", "grip", "brake" } do
		sum += s[key] / BEST[key]
	end
	return math.floor(sum / 4 * 999)
end

-- Seconds from a standstill to 60 on the speedometer
local function sprint(s: any): number
	local v, t, goal = 0, 0, math.min(60 / GameConfig.SpeedDisplayFactor, s.topSpeed * 0.95)
	while v < goal and t < 15 do
		v += s.accel * (1 - (v / s.topSpeed) ^ 2.2) * 0.05
		t += 0.05
	end
	return t
end

local bars: { [string]: { now: Frame, more: Frame, value: TextLabel } } = {}
local grade: TextLabel
local quick: TextLabel
local payLine: TextLabel

-- `after` is what the car would be with the part on show; the difference is drawn in green
local function showStats(now: any, after: any)
	local before, later = rating(now), rating(after)
	local letter = LETTERS[math.clamp(math.floor((later - 380) / 125) + 1, 1, #LETTERS)]
	grade.Text = if later > before then `{letter}  {before} > {later}` else `{letter}  {later}`
	grade.TextColor3 = if later > before then C.cash else GOLD
	quick.Text = string.format("0-60 in %.1f s", sprint(after))
	local p, bonus = profile(), after.payBonus
	if p and VehicleConfig.ById[car].pass then -- these keep up with the best car bought
		bonus = math.max(bonus, p.bestPay)
	end
	payLine.Text = `+{math.floor((bonus - 1) * 100 + 0.5)}% pay`
	for _, entry in ROWS do
		local bar = bars[entry.key]
		local a, b = now[entry.key] / BEST[entry.key], after[entry.key] / BEST[entry.key]
		Kit.tween(bar.now, 0.3, { Size = UDim2.fromScale(math.clamp(math.min(a, b), 0.03, 1), 1) })
		Kit.tween(bar.more, 0.3, { Size = UDim2.fromScale(math.clamp(b, 0.03, 1), 1) })
		bar.value.Text = if entry.key == "topSpeed"
			then table.concat({ Settings.speed(after.topSpeed) } :: { any }, " "):lower()
			else `{math.floor(b * 100 + 0.5)}`
		bar.value.TextColor3 = if b > a + 0.002 then C.cash else C.text
	end
end

local function currentStats()
	local now = VehicleStats.effective(car, levels())
	if page == "Performance" and stage > (levels()[tab] or 0) then
		local after = table.clone(levels())
		after[tab] = stage
		showStats(now, VehicleStats.effective(car, after))
	else
		showStats(now, now)
	end
end

-- Words and buttons ------------------------------------------------------------------------------------
local function describe(name: string, line: string, tone: Color3?, tag: number?)
	Kit.clear(info)
	Kit.new("Frame", {
		Parent = info,
		BackgroundColor3 = C.bg,
		BackgroundTransparency = Kit.Glass,
		Position = UDim2.fromOffset(-14, if tag then -8 else 8),
		Size = UDim2.new(1, 0, 0, if tag then 108 else 92),
	}, { Kit.corner(12), Kit.edge() })
	if tag then
		Kit.label({ Parent = info, Text = RARITY[tag].name, Size = UDim2.new(1, 0, 0, 18), TextSize = 15, TextColor3 = RARITY[tag].color })
	end
	Kit.label({ Parent = info, Text = name, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, -28, 0, 36), TextSize = 29 })
	Kit.label({
		Parent = info,
		Text = line,
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, -28, 0, 40),
		TextSize = 16,
		TextColor3 = tone or GOLD,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
end

local confirm: (() -> ())? = nil -- what Enter does
-- The button that matters, bottom right
local function action(text: string, color: Color3, onClick: (() -> ())?, name: string?)
	confirm = onClick
	Kit.button({
		Name = name or "Main",
		Parent = buttons,
		Position = UDim2.fromOffset(0, 58),
		Size = UDim2.new(1, 0, 0, 58),
		Text = text,
		TextSize = 25,
		Radius = 16,
		BackgroundColor3 = color,
	}, function()
		if onClick then
			onClick()
		end
	end)
end
local function second(text: string, color: Color3, onClick: () -> ())
	stats.Visible = barBox.Visible -- on a short screen this button needs the space
	Kit.button({
		Name = "Second",
		Parent = buttons,
		Size = UDim2.new(1, 0, 0, 48),
		Text = text,
		TextSize = 19,
		Radius = 14,
		BackgroundColor3 = color,
	}, onClick)
end

local function call(name: string, ...: any): (boolean, any)
	if busy then
		return false, nil
	end
	busy = true
	local ok, message = Net.call(name, ...)
	busy = false
	if not ok and message then
		Toasts.notice(tostring(message), nil, "warn")
	end
	return ok, message
end

local function celebrate()
	Audio.play("Purchase")
	Kit.burst(buttons)
end

-- Too little cash: say how much is missing, and what to do about it
local function short(missing: number)
	local p = profile()
	local average = if p.deliveries > 2 then math.max(120, p.earned / p.deliveries) else 200
	local pack = MonetizationConfig.packFor(missing)
	if pack then
		second(`{pack.text} pack  {Purchases.price(pack)}`, C.accent, function()
			Purchases.buy(pack)
		end)
	end
	local jobs = math.ceil(missing / average)
	action(`{Format.money(missing)} to go, {jobs} job{if jobs == 1 then "" else "s"}`, C.slate)
end

local function carButtons()
	local p, entry = profile(), VehicleConfig.ById[car]
	local pass = entry.pass and MonetizationConfig.ByKey[entry.pass]
	if owned() then
		if p.equipped == car then
			action("Back to the car", C.amber, Garage.close, "Leave")
		else
			action("Switch to this car", C.accent, function()
				if call("SpawnVehicle", car) then
					Garage.close()
				end
			end)
		end
	elseif pass then
		action(`Get the pass  {Purchases.price(pass)}`, C.accent, function()
			Purchases.buy(pass)
		end)
	elseif p.cash >= entry.price then
		action(`Buy  {Format.money(entry.price)}`, C.amber, function()
			local ok, name = call("BuyVehicle", car)
			if ok then
				celebrate()
				Toasts.notice(`{name} is yours!`, "You are driving it now", "good")
			end
		end)
	else
		short(entry.price - p.cash)
	end
end

local function partButtons()
	local p, level = profile(), levels()[tab] or 0
	if not owned() then
		action("Buy the car first", C.slate)
	elseif stage == level then
		action("Fitted", C.slate)
	elseif stage < level then
		action("Yours has better", C.slate)
	elseif stage > level + 1 then
		action(`Fit stage {level + 1} first`, C.slate, function()
			stage = level + 1
			chosen = stage + 1
			render()
		end)
	else
		local cost = VehicleStats.upgradeCost(car, stage)
		if p.cash < cost then
			short(cost - p.cash)
			return
		end
		action(`Buy stage {stage}  {Format.money(cost)}`, C.amber, function()
			if call("BuyUpgrade", car, tab) then
				celebrate()
			end
		end)
	end
end

-- Something tried on that cash can not buy: true, and the button that says how to get it
local function lookLocked(key: string): (boolean, (() -> ())?)
	local p = profile()
	local needs = UnlockConfig.needed(key, draft[key])
	if needs and not p.unlocks[needs.id] then -- free to try on, but it has to be won
		return true, function()
			action(if needs.pass then "In the Season Pass" else "Season reward", C.slate)
		end
	end
	local pass = StyleConfig.passFor(key, draft[key])
	if pass and not p.passes[pass] then
		local item = MonetizationConfig.ByKey[pass]
		return true,
			function()
				if item.id > 0 then
					action(`Buy  {Purchases.price(item)}`, C.accent, function()
						Purchases.buy(item)
					end)
				else
					action(`Not on sale yet  {Purchases.price(item)}`, C.slate)
				end
			end
	end
	return false, nil
end

-- What is tried on in other tabs never stands in the way of the look in this one: anything that can not be bought is left out
-- (it stays on the car to look at), and when the lot is too dear, the button is for this look alone.
local function lookButtons()
	local p, now = profile(), saved()
	local _, changed = StyleConfig.price(now, draft, p.looks)
	if not owned() then
		action("Buy the car first", C.slate)
		return
	elseif #changed == 0 then
		action("Fitted", C.slate)
		return
	end
	second("Undo", C.raised, function()
		draft = table.clone(saved())
		render()
	end)
	local ready = {}
	for _, key in changed do
		local locked, show = lookLocked(key)
		if locked and show and key == tab then
			show()
			return
		elseif not locked then
			table.insert(ready, key)
		end
	end
	if #ready == 0 then -- only things from other tabs are left
		action("Fitted", C.slate)
		return
	end
	local function total(keys: { string }): number
		local wanted = table.clone(now)
		for _, key in keys do
			wanted[key] = draft[key]
		end
		return (StyleConfig.price(now, wanted, p.looks))
	end
	local cost = total(ready)
	if cost > p.cash and table.find(ready, tab) then
		ready = { tab }
		cost = total(ready)
	end
	if p.cash < cost then
		action(`{Format.money(cost - p.cash)} to go`, C.slate)
		return
	end
	local fitting, paid = false, 0
	for _, key in ready do
		fitting = fitting or draft[key] ~= nil
		paid += if total({ key }) > 0 then 1 else 0
	end
	local text = if cost > 0 then `Buy {if paid > 1 then `all {paid}` else ""}  {Format.money(cost)}` elseif fitting then "Fit it" else "Take it off"
	action(text, C.amber, function()
		local changes = {}
		for _, key in ready do
			changes[key] = draft[key] or ""
		end
		if call("Restyle", car, changes) then
			celebrate()
			render() -- whatever was left out is still tried on
		end
	end)
end

-- Rows of cards ----------------------------------------------------------------------------------------
local function go(to: Page)
	if to ~= "Home" and to ~= "Cars" and not owned() then
		local p = profile()
		car = p.equipped
	end
	draft = table.clone(saved())
	page, mixing, chosen = to, false, 1
	local slots = PAGES[to].slots
	tab = if to == "Performance" then VehicleStats.UpgradeOrder[1] elseif to == "Cars" then "all" elseif slots then slots[1] else ""
	if to == "Performance" then
		stage = math.min((levels()[tab] or 0) + 1, VehicleStats.MaxUpgrade)
	end
	row.CanvasPosition = Vector2.zero
	render()
end

local function homeCards()
	local count, total = 0, 0
	local p = profile()
	for _, entry in VehicleConfig.List do
		count += if p.owned[entry.id] then 1 else 0
		total += if not entry.pass or p.owned[entry.id] then 1 else 0
	end
	local fitted = 0
	for _, part in VehicleStats.UpgradeOrder do
		fitted += levels()[part] or 0
	end
	local entries = {
		{ "Cars", "Change car", `{count} of {total} cars`, "@car" },
		{ "Performance", "Performance", `{fitted} of {#VehicleStats.UpgradeOrder * VehicleStats.MaxUpgrade} stages`, "@wrench" },
		{ "Looks", "Paint and wraps", "Colours, wraps, windows", "@spray" },
		{ "Body", "Wheels and body", "Rims, spoilers, hats", "@wing" },
		{ "Effects", "Effects", "Glow, smoke, flames", "@flame" },
	}
	for i, entry in entries do
		local name, line = entry[1], entry[3]
		addCard({
			name = `Home{name}`,
			width = 196,
			title = entry[2],
			color = C.steel,
			badge = tostring(i),
			draw = function(frame)
				Kit.icon(frame, entry[4], 0, 0, 62, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), ZIndex = 3 })
			end,
		}, function(card)
			mark(card, false, C.steel, line, C.muted)
		end, function()
			go(name :: Page)
		end)
	end
end

local function carCards()
	local p = profile()
	for _, entry in VehicleConfig.List do
		local pass = entry.pass and MonetizationConfig.ByKey[entry.pass]
		if (tab ~= "mine" or p.owned[entry.id]) and (not pass or pass.id > 0 or p.owned[entry.id]) then
			local look = if pass then { name = "Exclusive", color = C.pink } else RARITY[math.clamp(entry.tier, 1, 5)]
			if entry.id == car then
				chosen = #cards + 1
			end
			addCard({
				name = entry.id,
				width = 178,
				title = entry.name,
				color = look.color,
				tag = look.name,
				draw = function(frame)
					Preview.create(frame, entry.id, profile().styles[entry.id], { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
				end,
			}, function(card)
				local now = profile()
				local mine = now.owned[entry.id]
				lock(card, not mine and (pass ~= nil or now.cash < entry.price))
				mark(
					card,
					entry.id == car,
					look.color,
					if now.equipped == entry.id then "Driving" elseif mine then "Owned" elseif pass then Purchases.price(pass) else Format.money(entry.price),
					if now.equipped == entry.id then GOLD elseif mine then C.muted elseif pass or now.cash >= entry.price then C.cash else C.text
				)
			end, function()
				car = entry.id
				draft = table.clone(saved())
				render()
			end)
		end
	end
end

local function stageCards()
	local part = VehicleStats.Upgrades[tab]
	for i, entry in part.stages do
		local level = i - 1
		local look = RARITY[i + (if i > 1 then 1 else 0)]
		addCard({
			name = `{tab}{level}`,
			width = 190,
			title = entry.name,
			color = look.color,
			tag = if level == 0 then "Stock" else `Stage {level}`,
			draw = function(frame)
				modelPicture(partSource(VehicleStats.model(tab, level)), frame, Vector3.new(-0.7, 0.45, -1))
			end,
		}, function(card)
			local have = levels()[tab] or 0
			lock(card, level > have + 1)
			mark(
				card,
				stage == level,
				look.color,
				if level == have then "Fitted" elseif level < have then "Owned" else Format.money(VehicleStats.upgradeCost(car, level)),
				if level == have then GOLD elseif level < have then C.muted elseif profile().cash >= VehicleStats.upgradeCost(car, level) then C.cash else C.text
			)
		end, function()
			stage = level
			render()
		end)
	end
end

local function try(value: (string | number)?)
	draft[tab] = value :: any
	render()
end

local function lineFor(value: (string | number)?, cost: number): (string, Color3)
	if (saved()[tab] or "") == (value or "") then
		return "Fitted", GOLD
	end
	if cost > 0 and StyleConfig.owns(profile().looks, tab, value) then
		return "Owned", C.bright
	end
	return if cost == 0 then "Free" else Format.money(cost), if profile().cash >= cost then C.cash else C.text
end

local function lookCards()
	local slot = StyleConfig.ByKey[tab]
	addCard({
		name = "Factory",
		width = 128,
		title = if tab == "smoke"
				or tab == "flame"
				or tab == "marks"
			then "Standard"
			elseif tab == "wrapTone" then "Its own"
			elseif tab == "wheels" or tab == "rim" or tab == "paint" or tab == "accent" or tab == "tint" then "Factory"
			else "None",
		color = RARITY[1].color,
		draw = function(frame)
			Kit.icon(
				frame,
				"@none",
				0,
				0,
				52,
				{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), ImageColor3 = C.muted, ZIndex = 3 }
			)
		end,
	}, function(card)
		local text, tone = lineFor(nil, 0)
		mark(card, draft[tab] == nil, RARITY[1].color, text, tone)
	end, function()
		try(nil)
	end)

	if slot.kind == "color" then
		local list: { { name: string, color: Color3 } } = {}
		if tab == "glow" then
			for i, tone in StyleConfig.GlowColors do
				list[i] = { name = GLOW_NAMES[i] or "Glow", color = tone }
			end
		else
			list = PaintConfig :: any
		end
		addCard({
			name = "Mix",
			width = 128,
			title = "Mix your own",
			color = C.steel,
			draw = function(frame)
				Kit.icon(frame, "@sliders", 0, 0, 54, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), ZIndex = 3 })
			end,
		}, function(card)
			mark(card, mixing, C.steel, Format.money(slot.cost), if profile().cash >= slot.cost then C.cash else C.text)
		end, function()
			mixing = not mixing
			render()
		end)
		for _, entry in list do
			local hex = entry.color:ToHex()
			addCard({
				name = hex,
				width = 128,
				title = entry.name,
				color = entry.color,
				draw = function(frame)
					Kit.new("Frame", {
						Parent = frame,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.52),
						Size = UDim2.fromOffset(68, 68),
						BackgroundColor3 = entry.color,
						ZIndex = 3,
					}, { Kit.corner(34), Kit.shade(), Kit.stroke(C.night, 3) })
				end,
			}, function(card)
				local text, tone = lineFor(hex, slot.cost)
				mark(card, draft[tab] == hex, entry.color, text, tone)
			end, function()
				mixing = false
				try(hex)
			end)
		end
		return
	end

	for i, option in slot.choices :: { any } do
		local cost = StyleConfig.cost(tab, i)
		local look = RARITY[rarity(cost)]
		local needs = UnlockConfig.needed(tab, i)
		local pass = if option.pass then MonetizationConfig.ByKey[option.pass] else nil
		if pass and not profile().passes[pass.key] and not Purchases.shown(pass) then
			continue
		end
		if needs and needs.pass then
			if not profile().unlocks[needs.id] and not Purchases.passShown() then
				continue
			end
			look = { name = "Season Pass", color = C.amber }
		elseif needs then
			look = { name = "Season", color = C.bright }
		elseif option.glow then
			look = { name = "Animated", color = C.pink }
		elseif option.pass then
			look = { name = "Exclusive", color = C.pink }
		end
		addCard({
			name = option.name,
			width = if tab == "wrap" then 178 else 140,
			title = option.name,
			color = look.color,
			tag = look.name,
			draw = function(frame)
				if option.model then
					local back = tab == "spoiler"
					modelPicture(partSource(option.model), frame, Vector3.new(-0.7, 0.5, if back then 1 else -1))
				elseif tab == "wrap" then
					local style = table.clone(saved())
					style.wrap, style.wrapTone = i, nil
					Preview.create(frame, car, style, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
				elseif option.colors or option.ramp then
					Preview.effect(frame, tab, option)
				elseif option.moves then
					local tone = draft.glow
					Preview.effect(
						frame,
						tab,
						{ colors = { if type(tone) == "string" then Color3.fromHex(tone) else StyleConfig.GlowColors[1], Color3.fromRGB(24, 26, 34) } }
					)
				elseif tab == "wheels" then
					local rims = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Rims")
					modelPicture(rims and rims:FindFirstChild(option.name), frame, Vector3.new(1, 0.25, -0.45))
				else
					local swatch = Kit.new("Frame", {
						Parent = frame,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.56),
						Size = UDim2.fromOffset(84, 58),
						BackgroundColor3 = option.color,
						ZIndex = 3,
					}, { Kit.corner(14), Kit.stroke(C.night, 3) })
					Kit.new("UIGradient", {
						Parent = swatch,
						Rotation = 35,
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.new(0.72, 0.72, 0.72)),
							ColorSequenceKeypoint.new(0.5, Color3.new(0.78, 0.78, 0.78)),
							ColorSequenceKeypoint.new(1, Color3.new(0.6, 0.6, 0.6)),
						}),
					})
				end
			end,
		}, function(card)
			local locked = needs ~= nil and not profile().unlocks[needs.id]
			lock(card, locked)
			local text, tone = lineFor(i, cost)
			if pass and saved()[tab] ~= i then
				local mine = profile().passes[pass.key]
				text, tone = if mine then "Owned" else Purchases.price(pass), if mine then C.bright else GOLD
			end
			mark(
				card,
				draft[tab] == i,
				look.color,
				if locked then (if needs.pass then "Season Pass" else "Season reward") else text,
				if locked then C.muted else tone
			)
		end, function()
			try(i)
		end)
	end
end

-- Colour mixer -----------------------------------------------------------------------------------------
local function slider(y: number, value: number, gradient: ColorSequence, change: (number) -> ())
	local track = Kit.new("TextButton", {
		Parent = mixer,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromOffset(16, y),
		Size = UDim2.new(1, -32, 0, 22),
	}, { Kit.corner(11), Kit.edge(0.6), Kit.new("UIGradient", { Color = gradient }) }) :: TextButton
	local knob = Kit.new("Frame", {
		Parent = track,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(value, 0.5),
		Size = UDim2.fromOffset(14, 32),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
	}, { Kit.corner(7), Kit.edge(0.6) })
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local function follow(x: number)
				local t = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
				knob.Position = UDim2.fromScale(t, 0.5)
				change(t)
			end
			slide = follow
			follow(input.Position.X)
		end
	end)
end

local function drawMixer()
	Kit.clear(mixer)
	local slot = StyleConfig.ByKey[tab]
	mixer.Visible = mixing and slot ~= nil and slot.kind == "color"
	info.Visible = not mixer.Visible -- they share a corner in a short window
	if not mixer.Visible then
		return
	end
	Kit.label({ Parent = mixer, Text = "Mix your own", Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 24), TextSize = 19 })
	local value = draft[tab]
	local h, s, v = (if type(value) == "string" then Color3.fromHex(value) else C.red):ToHSV()
	local function mixed()
		draft[tab] = Color3.fromHSV(h, s, v):ToHex()
		Workshop.show(car, draft)
	end
	local keys = {}
	for i = 0, 6 do
		keys[i + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 0.85, 1))
	end
	slider(42, h, ColorSequence.new(keys), function(t)
		h = math.min(t, 0.999)
		s, v = math.max(s, 0.3), math.max(v, 0.3) -- otherwise a grey car would ignore the rainbow
		mixed()
	end)
	slider(82, s, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHSV(h, 1, 1)), function(t)
		s = t
		mixed()
	end)
	slider(122, v, ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(h, s, 1)), function(t)
		v = t
		mixed()
	end)
end

-- The whole screen -------------------------------------------------------------------------------------
local function tabNames(): { { key: string, name: string } }
	local out = {}
	if page == "Cars" then
		return { { key = "all", name = "All cars" }, { key = "mine", name = "My cars" } }
	elseif page == "Performance" then
		for _, part in VehicleStats.UpgradeOrder do
			table.insert(out, { key = part, name = VehicleStats.Upgrades[part].name })
		end
	end
	for _, key in PAGES[page].slots or {} do
		if StyleConfig.has(car, key) and (key ~= "wrapTone" or draft.wrap) then
			table.insert(out, { key = key, name = StyleConfig.ByKey[key].name })
		end
	end
	return out
end

local function pickTab(key: string)
	tab, mixing, chosen = key, false, 1
	if page == "Performance" then
		stage = math.min((levels()[tab] or 0) + 1, VehicleStats.MaxUpgrade)
		chosen = stage + 1
	elseif key == "mine" and not owned() then
		car = profile().equipped
		draft = table.clone(saved())
	end
	row.CanvasPosition = Vector2.zero
	render()
end

local function drawTabs()
	Kit.clear(tabs)
	local list = tabNames()
	local w = if #list > 5 then 104 else 112
	tabs.Size = UDim2.fromOffset(#list * (w + 6), 44)
	for i, entry in list do
		Kit.button({
			Name = entry.key,
			Parent = tabs,
			Text = entry.name,
			TextSize = 15,
			Radius = 12,
			Position = UDim2.fromOffset((i - 1) * (w + 6), 0),
			Size = UDim2.fromOffset(w, 42),
			BackgroundColor3 = if entry.key == tab then C.amber else C.slate,
		}, function()
			pickTab(entry.key)
		end)
	end
end

local rowFor = ""
local function drawRow()
	local want = `{page}/{tab}/{if page == "Cars" then "" else car}`
	if want ~= rowFor then
		rowFor = want
		Kit.clear(row)
		table.clear(cards)
		if page == "Home" then
			homeCards()
		elseif page == "Cars" then
			carCards()
		elseif page == "Performance" then
			stageCards()
		else
			lookCards()
		end
		local total = 8
		for _, card in cards do
			total += card.button.Size.X.Offset + 10
		end
		rowTotal, rowShown = total - 10, math.min(total, width - 40)
		row.Size = UDim2.fromOffset(rowShown, 150)
		row.CanvasSize = UDim2.fromOffset(rowTotal, 0)
		scroll.Size = UDim2.fromOffset(math.min(rowShown, 1100), 22)
		if page == "Cars" then -- start with the car on show in view
			row.CanvasPosition = Vector2.new(math.max(0, (chosen - 3) * 162) * factor, 0)
		end
	end
	for _, card in cards do
		card.update(card)
	end
	drawVisible()
	drawThumb()
end

local viewFor = ""
render = function()
	local p = profile()
	if not open or not p then
		return
	end
	if tab == "wrapTone" and not draft.wrap then -- the wrap it was for has gone
		tab = "wrap"
	end
	title.Text = PAGES[page].title
	drawTabs()
	drawRow()
	drawMixer()
	Kit.clear(buttons)
	confirm = nil
	stats.Visible = true

	local entry = VehicleConfig.ById[car]
	local tier = math.clamp(entry.tier, 1, 5)
	if page == "Home" then
		describe(entry.name, entry.tagline, nil, tier)
		action("Back to the car", C.amber, Garage.close)
	elseif page == "Cars" then
		describe(entry.name, entry.tagline, nil, tier)
		carButtons()
	elseif page == "Performance" then
		local part = VehicleStats.Upgrades[tab]
		describe(part.stages[stage + 1].name, `{part.stages[stage + 1].text}.\n{part.text}`, C.muted)
		partButtons()
	else
		local slot = StyleConfig.ByKey[tab]
		local value = draft[tab]
		local name = if slot.choices and type(value) == "number" then slot.choices[value].name else slot.name
		if slot.kind == "color" and value then
			name = "Your own mix"
			for _, paint in PaintConfig do
				name = if paint.color:ToHex() == value then paint.name else name
			end
			for i, tone in if tab == "glow" then StyleConfig.GlowColors else {} do
				name = if tone:ToHex() == value then GLOW_NAMES[i] else name
			end
		end
		local new = (saved()[tab] or "") ~= (value or "")
		local needs = UnlockConfig.needed(tab, value)
		local won = needs ~= nil and p.unlocks[needs.id] == true
		local pass = StyleConfig.passFor(tab, value)
		local pack = if pass and not p.passes[pass] then MonetizationConfig.packWith(pass) else nil
		local bought = value ~= nil and needs == nil and StyleConfig.owns(p.looks, tab, value) and (pass == nil or p.passes[pass] == true)
		describe(
			name,
			if new and won
				then "You have won this one. It is free to fit."
				elseif new and bought then "Yours already, for all your cars. It is free to fit."
				elseif new and value == nil then "Taking it off is free."
				elseif new and pack then `Not yours yet, but free to try. Also in the {pack.name}, in the shop.`
				elseif new then "Not yours yet. Look all you like, it is free to try."
				else `{slot.name}: this is what the car has now.`,
			if new then GOLD else C.muted
		)
		lookButtons()
	end
	currentStats()

	-- the 3D side: turn the car only when something else is being looked at
	local seen = `{page}/{tab}`
	if seen ~= viewFor then
		viewFor = seen
		Workshop.view(if page == "Performance" then "part" elseif tab == "wheels" or tab == "rim" then "wheels" else "car")
		if (SIDE :: any)[tab] then
			Workshop.face((SIDE :: any)[tab])
		end
	end
	Workshop.part(if page == "Performance" then VehicleStats.model(tab, stage) else nil)
	Workshop.show(car, draft)
	Workshop.effect(if tab == "smoke" or tab == "flame" or tab == "marks" then tab else nil)
end

local function back()
	local elsewhere = leave
	if elsewhere then
		Garage.close()
		elsewhere()
	elseif page == "Home" then
		Garage.close()
	else
		car = profile().equipped
		go("Home")
	end
end

local function moveTab(by: number)
	local list = tabNames()
	for i, entry in list do
		if entry.key == tab then
			pickTab(list[(i - 1 + by) % #list + 1].key)
			return
		end
	end
end

-- Scrolls the chosen card to the middle
local function reveal()
	local x = 0
	for i = 1, chosen - 1 do
		x += cards[i].button.Size.X.Offset + 10
	end
	row.CanvasPosition = Vector2.new(math.clamp(x - width / 2 + 90, 0, math.max(0, row.CanvasSize.X.Offset - row.Size.X.Offset)) * factor, 0)
end

local function moveCard(by: number)
	if #cards == 0 then
		return
	end
	chosen = (chosen - 1 + by) % #cards + 1
	reveal()
	if page == "Home" then
		for i, card in cards do
			card.ring.Thickness = if i == chosen then 4 else 2.5
			card.ring.Color = if i == chosen then C.text else card.ring.Color
		end
	else
		cards[chosen].pick()
	end
end

local K = Enum.KeyCode
local KEYS: { [Enum.KeyCode]: () -> () } = {
	[K.Q] = function()
		moveTab(-1)
	end,
	[K.E] = function()
		moveTab(1)
	end,
	[K.Left] = function()
		moveCard(-1)
	end,
	[K.Right] = function()
		moveCard(1)
	end,
	[K.Z] = function()
		Workshop.turn(-0.5)
	end,
	[K.X] = function()
		Workshop.turn(0.5)
	end,
	[K.Return] = function()
		if confirm then
			confirm()
		end
	end,
	[K.Backspace] = back,
}
KEYS[K.ButtonL1], KEYS[K.ButtonR1], KEYS[K.DPadLeft], KEYS[K.DPadRight] = KEYS[K.Q], KEYS[K.E], KEYS[K.Left], KEYS[K.Right]
KEYS[K.ButtonB], KEYS[K.KeypadEnter] = back, KEYS[K.Return]
KEYS[K.ButtonA] = function()
	if page == "Home" and cards[chosen] then
		cards[chosen].pick()
	else
		KEYS[K.Return]()
	end
end

-- Name of the open page, or nil while the garage is shut
function Garage.page(): string?
	return if open then page else nil
end

-- Says whether it opened
function Garage.open(to: string?): boolean
	local p = profile()
	local raid = Store.get("Raid")
	if open or not p or Store.busy() then
		return false
	elseif raid and not raid.over then
		Toasts.notice("Shake off the raiders first", nil, "warn")
		return false
	end
	open = true
	Store.set("GarageOpen", true) -- the car brakes by itself, traffic hides, other keys go quiet
	Kit.panel("Garage", true)
	restore = Kit.hideScreens(gui, { "Toasts", "Coach" })
	gui.Enabled = true
	car, rowFor, viewFor = p.equipped, "", ""
	if to == "Cars" then
		-- the best car they can buy right now, or the next one to save for
		local best = GoalConfig.nextCar(p)
		for _, entry in VehicleConfig.List do
			if not entry.pass and not p.owned[entry.id] and entry.price <= p.cash and (not best or entry.price > best.price) then
				best = entry
			end
		end
		car = if best then best.id else car
	end
	Workshop.open()
	go((to or "Home") :: Page)
	Audio.play("Whoosh")
	return true
end

-- The car a look is shown on: the one being driven, or another of theirs if it does not fit that one (no roof for a hat)
function Garage.carFor(looks: StyleConfig.Style): string
	local p = profile()
	local function fits(id: string): boolean
		for slot in looks :: any do
			if not StyleConfig.has(id, slot) then
				return false
			end
		end
		return true
	end
	if not fits(p.equipped) then
		for _, entry in VehicleConfig.List do
			if p.owned[entry.id] and fits(entry.id) then
				return entry.id
			end
		end
	end
	return p.equipped
end

-- Opens the garage with these looks tried on, at the cards for `slot`. Back runs `done` instead of going to the menu.
function Garage.tryOn(looks: StyleConfig.Style, slot: string, done: () -> ()): boolean
	if not Garage.open() then
		return false
	end
	leave = done
	car = Garage.carFor(looks)
	for _, name in { "Looks", "Body", "Effects" } do
		if table.find(PAGES[name].slots :: { string }, slot) then
			go(name :: Page)
		end
	end
	for key, value in looks :: any do
		draft[key] = value
	end
	pickTab(slot)
	local option = (StyleConfig.ByKey[slot].choices :: { any })[(looks :: any)[slot]]
	for i, card in cards do
		if card.button.Name == option.name then
			chosen = i
			reveal()
		end
	end
	return true
end

function Garage.close()
	if not open then
		return
	end
	open, slide, leave = false, nil, nil
	gui.Enabled = false
	Workshop.close()
	Kit.clear(row)
	table.clear(cards)
	if restore then
		restore()
		restore = nil
	end
	Kit.panel("Garage", false)
	Store.set("GarageOpen", false)
	local camera = Workspace.CurrentCamera
	if camera then
		-- behind the car again if there is one (FollowCamera takes over), else behind the character
		camera.CameraType, camera.FieldOfView = Enum.CameraType.Custom, 70
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

local function build()
	gui = Kit.screen("Garage", 22)
	gui.Enabled = false
	local function scaled(): UIScale
		local s = Kit.new("UIScale", {})
		table.insert(scales, s)
		return s
	end

	-- drags anywhere that is not a button turn the car
	local floor = Kit.new("TextButton", { Name = "Floor", Parent = gui, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0 }) :: TextButton
	local held: InputObject? = nil
	local lastX = 0
	floor.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			held, lastX = input, input.Position.X
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not open or not (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			return
		end
		local x = input.Position.X
		if slide then
			slide(x)
		elseif held and (input.UserInputType == Enum.UserInputType.MouseMovement or input == held) then
			Workshop.turn((x - lastX) * 0.009)
			lastX = x
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			held = nil
			if slide then
				slide = nil
				render()
			end
		end
	end)

	-- the room fades to dark behind the words
	for i, fade in { { 0, 0, 0.22, 90 }, { 0, 1, 0.42, 270 } } do
		Kit.new("Frame", {
			Name = `Fade{i}`,
			Parent = gui,
			AnchorPoint = Vector2.new(0, fade[2]),
			Position = UDim2.new(0, -Kit.Bleed, fade[2], 0),
			Size = UDim2.new(1, Kit.Bleed * 2, fade[3], 0),
			BackgroundColor3 = Color3.fromRGB(10, 11, 16),
			ZIndex = 0,
		}, { Kit.new("UIGradient", { Rotation = fade[4], Transparency = NumberSequence.new(0.15, 1) }) })
	end

	top = Kit.new(
		"Frame",
		{ Name = "Top", Parent = gui, BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 16), Size = UDim2.fromOffset(330, 56) },
		{ scaled() }
	)
	Kit.button({
		Name = "Back",
		Parent = top,
		Text = "‹",
		TextSize = 30,
		Size = UDim2.fromOffset(46, 44),
		BackgroundColor3 = C.slate,
	}, back)
	title = Kit.label({ Name = "Title", Parent = top, Position = UDim2.fromOffset(74, 0), Size = UDim2.new(1, -74, 0, 44), TextSize = 30, Font = Kit.Black })
	Kit.marker(top, 60, 9, 26)

	wallet = Kit.label({
		Name = "Cash",
		Parent = gui,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 18),
		Size = UDim2.fromOffset(230, 46),
		TextSize = 28,
		TextColor3 = C.cash,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	Kit.tag(wallet, "@cash", 30)
	scaled().Parent = wallet

	tabs = Kit.new(
		"Frame",
		{ Name = "Tabs", Parent = gui, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -204) },
		{ scaled() }
	)
	row = Kit.new("ScrollingFrame", {
		Name = "Row",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -54),
		Size = UDim2.fromOffset(600, 150),
		BackgroundTransparency = 1,
		ScrollBarImageTransparency = 1,
		ScrollBarThickness = 0, -- the bar below is easier to see and to grab
		ScrollingDirection = Enum.ScrollingDirection.X,
		CanvasSize = UDim2.new(),
	}, {
		Kit.list(10, true),
		Kit.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 5) }),
		scaled(),
	})
	row:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		drawVisible()
		drawThumb()
	end)

	scroll = Kit.new("Frame", {
		Name = "Scroll",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(600, 22),
		Visible = false,
	}, { scaled() })
	for _, by in { -1, 1 } do
		local arrow = Kit.new("TextButton", {
			Name = if by < 0 then "Earlier" else "Later",
			Parent = scroll,
			AnchorPoint = Vector2.new(if by < 0 then 0 else 1, 0.5),
			Position = UDim2.fromScale(if by < 0 then 0 else 1, 0.5),
			Size = UDim2.fromOffset(44, 22),
			BackgroundColor3 = C.slate,
			Text = if by < 0 then "‹" else "›",
			TextSize = 18,
		}, { Kit.corner(8) }) :: TextButton
		arrow.Activated:Connect(function()
			Audio.play("Click")
			pageCards(by)
		end)
	end
	groove = Kit.new("TextButton", {
		Name = "Track",
		Parent = scroll,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -104, 0, 14),
		BackgroundColor3 = C.night,
	}, { Kit.corner(7), Kit.edge() })
	thumb = Kit.new("Frame", { Name = "Thumb", Parent = groove, BackgroundColor3 = C.amber, Size = UDim2.fromScale(0.3, 1) }, { Kit.corner(7) })
	groove.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			-- keep hold of the same place on the thumb; a press beside it brings its middle there
			local long = thumb.AbsoluteSize.X
			local grip = input.Position.X - thumb.AbsolutePosition.X
			grip = if grip >= 0 and grip <= long then grip else long / 2
			local function follow(x: number)
				local free = math.max(groove.AbsoluteSize.X - long, 1)
				row.CanvasPosition = Vector2.new(math.clamp((x - grip - groove.AbsolutePosition.X) / free, 0, 1) * scrollRoom(), 0)
			end
			slide = follow
			follow(input.Position.X)
		end
	end)

	info = Kit.new("Frame", {
		Name = "Info",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 28, 1, -262),
		Size = UDim2.fromOffset(360, 100),
	}, { scaled() })
	hints = Kit.label({
		Name = "Hints",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(900, 20),
		TextSize = 14,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = not Kit.touch,
	})
	scaled().Parent = hints

	stats = panel({ Name = "Stats", Parent = gui, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 76), Size = UDim2.fromOffset(280, 262) })
	scaled().Parent = stats
	grade = Kit.label({ Name = "Grade", Parent = stats, Position = UDim2.fromOffset(18, 8), Size = UDim2.new(1, -36, 0, 34), TextSize = 27, TextColor3 = GOLD })
	quick = Kit.label({ Parent = stats, Position = UDim2.fromOffset(18, 42), Size = UDim2.new(0.6, 0, 0, 18), TextSize = 15, TextColor3 = C.muted })
	payLine = Kit.label({
		Parent = stats,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 42),
		Size = UDim2.new(0.5, 0, 0, 18),
		TextSize = 15,
		TextColor3 = C.cash,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	barBox = Kit.new("Frame", { Name = "Bars", Parent = stats, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 68), Size = UDim2.new(1, 0, 1, -68) })
	for i, entry in ROWS do
		local y = (i - 1) * 31
		Kit.label({
			Parent = barBox,
			Text = entry.name,
			Position = UDim2.fromOffset(18, y),
			Size = UDim2.fromOffset(130, 15),
			TextSize = 13,
			TextColor3 = C.muted,
		})
		local value = Kit.label({
			Parent = barBox,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -18, 0, y),
			Size = UDim2.fromOffset(90, 15),
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local track = Kit.new("Frame", {
			Parent = barBox,
			Position = UDim2.fromOffset(18, y + 17),
			Size = UDim2.new(1, -36, 0, 8),
			BackgroundColor3 = C.steel,
			BackgroundTransparency = 0.5,
		}, { Kit.corner(4) })
		local more = Kit.new("Frame", { Parent = track, BackgroundColor3 = C.bright, Size = UDim2.fromScale(0, 1) }, { Kit.corner(4) })
		local now = Kit.new("Frame", { Parent = track, BackgroundColor3 = GOLD, Size = UDim2.fromScale(0, 1), ZIndex = 2 }, { Kit.corner(4) })
		bars[entry.key] = { now = now, more = more, value = value }
	end

	buttons = Kit.new("Frame", {
		Name = "Buttons",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -208),
		Size = UDim2.fromOffset(280, 116),
	}, { scaled() })
	mixer = panel({ Name = "Mixer", Parent = gui, Position = UDim2.new(0, 24, 0, 84), Size = UDim2.fromOffset(320, 162), Visible = false })
	scaled().Parent = mixer

	Kit.onLayout(function(inset, scale)
		local camera = Workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		scale = math.min(scale, size.Y / 560)
		factor, width = scale, size.X / scale
		for _, s in scales do
			Kit.setRest(s, scale)
		end
		-- Roblox's own buttons sit in the top corners
		local y = if Kit.touch then math.max(8, inset * 0.35) else inset + 6
		-- on a phone the way back stands beside them, in the same row: under them, Roblox would take every tap meant for it
		top.Position = UDim2.fromOffset(if Kit.touch then GuiService.TopbarInset.Min.X + 8 else 20, y)
		wallet.Position = UDim2.new(1, -24, 0, y)
		stats.Position = UDim2.new(1, -24, 0, y + 60 * scale)
		mixer.Position = UDim2.new(0, 24, 0, y + 68 * scale)
		scroll.Position = UDim2.new(0.5, 0, 1, -37 * scale)
		row.Position = UDim2.new(0.5, 0, 1, -61 * scale)
		tabs.Position = UDim2.new(0.5, 0, 1, -219 * scale)
		info.Position = UDim2.new(0, 28, 1, -267 * scale)
		buttons.Position = UDim2.new(1, -24, 1, -223 * scale)
		-- a short screen has no room for the bars above the buttons, so only the rating stays
		local compact = size.Y - y < (60 + 262 + 349) * scale
		barBox.Visible = not compact
		stats.Size = UDim2.fromOffset(280, if compact then 66 else 262)
		Workshop.frame((y + 30 * scale) / size.Y, 1 - 267 * scale / size.Y)
		if open then
			rowFor = ""
			render()
		end
	end)
end

function Garage.start()
	build()
	Workshop.start()
	Prompts.on(function(device)
		hints.Visible = device ~= "Touch"
		hints.Text = if device == "Gamepad"
			then `{Prompts.printed("ButtonL1")} {Prompts.printed("ButtonR1")} tabs     D-pad choose     {Prompts.printed("ButtonA")} buy     {Prompts.printed(
				"ButtonB"
			)} back`
			else "1-5 open     Q E tabs     Arrows choose     Drag or Z X turn the car     Enter buy     Backspace back"
	end)
	Store.on("Profile", function(p)
		wallet.Text = Format.money(p.cash)
		if open and not slide then
			render()
		end
	end)
	Store.on("Raid", function(raid)
		if raid and not raid.over then
			Garage.close()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not open or processed then
			return
		end
		local number = input.KeyCode.Value - K.One.Value + 1
		if page == "Home" and number >= 1 and cards[number] then
			cards[number].pick()
		elseif KEYS[input.KeyCode] then
			KEYS[input.KeyCode]()
		end
	end)
end

return Garage
