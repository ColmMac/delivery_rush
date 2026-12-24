--!strict
-- The menu pages. Each is build(container) and re-renders from Store topics.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BookConfig = require(Shared.BookConfig)
local DepotConfig = require(Shared.DepotConfig)
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local MonetizationConfig = require(Shared.MonetizationConfig)
local RankConfig = require(Shared.RankConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local SeasonConfig = require(Shared.SeasonConfig)
local StyleConfig = require(Shared.StyleConfig)
local UnlockConfig = require(Shared.UnlockConfig)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local DailyRewards = require(script.Parent.DailyRewards)
local Kit = require(script.Parent.Plate)
local Garage = require(script.Parent.Garage)
local Gifts = require(script.Parent.Gifts)
local Goals = require(script.Parent.Goals)
local PackArt = require(script.Parent.PackArt)
local Personal = require(script.Parent.Personal)
local Preview = require(script.Parent.Preview)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Pages = {}
local WIDTH, HALF, GAP = 736, 363, 10

-- Re-render on store changes, but only while the page is actually on screen
local function live(container: Frame, topics: { string }, render: () -> ())
	local dirty = true
	local function update()
		if container.Visible then
			dirty = false
			render()
		else
			dirty = true
		end
	end
	for _, topic in topics do
		Store.on(topic, update)
	end
	container:GetPropertyChangedSignal("Visible"):Connect(function()
		if container.Visible and dirty then
			update()
		end
	end)
end

-- Run a remote and surface its refusal message
local function act(name: string, ...: any): boolean
	local ok, message = Net.call(name, ...)
	if not ok and message then
		Toasts.notice(tostring(message), nil, "warn")
	end
	return ok
end

local function text(parent: Instance, content: string, x: number, y: number, w: number, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = {
		Parent = parent,
		Text = content,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, size + 5),
		TextSize = size,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for k, v in props or {} do
		p[k] = v
	end
	return Kit.label(p)
end

local function card(parent: Instance, width: number, height: number, order: number, color: Color3?): Frame
	return Kit.block({ Parent = parent, LayoutOrder = order, Size = UDim2.fromOffset(width, height), BackgroundColor3 = color or C.card })
end

-- Hands out cards two to a row, all the same height
local function pairsOf(list: Instance, height: number, order: number): (color: Color3?) -> Frame
	local count = 0
	local row: Frame
	return function(color)
		if count % 2 == 0 then
			row = Kit.new("Frame", { Parent = list, LayoutOrder = order + count // 2, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, height) })
		end
		local f = card(row, HALF, height, 0, color)
		f.Position = UDim2.fromOffset(count % 2 * (HALF + GAP), 0)
		count += 1
		return f
	end
end

-- A picture in a dark square with a rim of the colour given
local function tile(parent: Instance, icon: string, color: Color3, x: number, y: number, size: number)
	local back = Kit.new(
		"Frame",
		{ Parent = parent, BackgroundColor3 = C.line, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size) },
		{ Kit.corner(9), Kit.stroke(color, 2, 0.2) }
	)
	Kit.icon(back, icon, 0, 0, size * 0.86, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
end

local function header(parent: Instance, content: string, order: number)
	Kit.label({
		Parent = parent,
		LayoutOrder = order,
		Text = content:upper(),
		Font = Kit.Black,
		Size = UDim2.fromOffset(WIDTH, 24),
		TextSize = 20,
		TextColor3 = C.orange,
	})
end

local function rewardText(cash: number, boost: number): string
	local parts = {}
	if cash > 0 then
		table.insert(parts, Format.money(cash))
	end
	if boost > 0 then
		table.insert(parts, `2x {boost}m`)
	end
	return table.concat(parts, " + ")
end

-- Jobs --------------------------------------------------------------------------------------------
local JOB_WIDE, JOB_TALL, PHOTO = 238, 320, 112

local function stop(f: Frame, name: string, color: Color3, y: number)
	Kit.new("Frame", { Parent = f, Position = UDim2.fromOffset(15, y + 5), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = color }, { Kit.corner(5) })
	text(f, name, 32, y, JOB_WIDE - 44, 14, { TextColor3 = C.muted })
end

-- A tall card: the parcel in a picture at the top, then what, where, how far and how much
local function jobCard(parent: Instance, job: any, order: number, onAccept: (() -> ())?): Frame
	local t = DeliveryConfig.Types[job.type]
	local last = RoadNetwork.LocationById[job.dropoffs[#job.dropoffs]]
	local f = card(parent, JOB_WIDE, JOB_TALL, order)
	-- the kind of delivery, big enough to tell apart at a glance
	local photo = Kit.new(
		"Frame",
		{ Name = "Photo", Parent = f, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, PHOTO - 10), BackgroundColor3 = t.color },
		{ Kit.corner(10), Kit.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.25, 1) }) }
	)
	Kit.icon(photo, DeliveryConfig.icon(job), 0, 0, 104, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 3), ZIndex = 3 })
	local name = if job.regularDay then `Regular  +{math.floor((BookConfig.RegularTip - 1) * 100 + 0.5)}%` else t.name
	Kit.new("Frame", {
		Name = "Kind",
		Parent = f,
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(18 + #name * 7, 22),
		BackgroundColor3 = C.line,
		BackgroundTransparency = 0.15,
		ZIndex = 4,
	}, {
		Kit.corner(11),
		Kit.stroke(if job.regularDay then C.pink else t.color, 1.2, 0.2),
		Kit.label({ Text = name, TextSize = 13, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 }),
	})
	for i = 1, job.difficulty do
		Kit.icon(f, "@star", JOB_WIDE - 9 - i * 15, 14, 14, { ImageColor3 = C.amber, ZIndex = 4 })
	end
	text(f, job.item, 15, 118, JOB_WIDE - 30, 20)
	stop(f, RoadNetwork.LocationById[job.pickup].name, C.blue, 147)
	stop(f, if #job.dropoffs > 1 then `{#job.dropoffs} stops, to {last.name}` else last.name, C.bright, 168)
	Kit.icon(f, "@pin", 13, 196, 14, { ImageColor3 = C.muted })
	text(f, Format.distance(job.distance), 32, 193, 80, 14)
	Kit.icon(f, "@clock", 116, 196, 14, { ImageColor3 = C.muted })
	text(f, Format.time(job.timeLimit), 135, 193, 80, 14)
	text(f, Format.money(job.payment * job.mapPay), 15, 219, 150, 30, { TextColor3 = C.cash, Font = Kit.Black })
	if job.mapPay > 1 then
		text(f, `{job.mapPay}x city pay`, 116, 227, 100, 15, { TextColor3 = C.amber })
	end
	local book = Store.get("Book")
	for i = 1, if book then BookConfig.hearts(book.visits[last.id] or 0) else 0 do
		Kit.icon(f, "@heart", JOB_WIDE - 10 - i * 19, 230, 16, { ImageColor3 = C.pink })
	end
	if onAccept then
		Kit.button({
			Name = "Accept",
			Parent = f,
			Text = "Accept",
			Position = UDim2.fromOffset(13, JOB_TALL - 57),
			Size = UDim2.fromOffset(JOB_WIDE - 26, 44),
			TextSize = 24,
		}, onAccept)
	else
		text(f, "On the road", 15, JOB_TALL - 48, JOB_WIDE - 30, 18, { TextColor3 = C.amber })
	end
	return f
end

function Pages.Jobs(container: Frame, phone: any)
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 10)
	local refresh: TextButton? = nil
	local refreshAt = 0
	local function line(order: number, height: number): Frame
		return Kit.new("Frame", { Parent = list, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, height) })
	end
	local function render()
		Kit.clear(list)
		refresh = nil
		local delivery, offers, event = Store.get("Delivery"), Store.get("Offers"), Store.get("TownEvent")
		if delivery then
			local both = line(1, JOB_TALL)
			jobCard(both, delivery.job, 1)
			local wide = WIDTH - JOB_WIDE - GAP
			local side = card(both, wide, JOB_TALL, 2)
			side.Position = UDim2.fromOffset(JOB_WIDE + GAP, 0)
			Kit.marker(side, 20, 22, 24)
			text(side, "Your delivery", 34, 20, wide - 54, 23)
			text(side, "Follow the arrows on the road and slow down in the ring.", 20, 60, wide - 40, 16, { TextColor3 = C.muted })
			for i, id in delivery.job.dropoffs do
				local done = delivery.stage == "ToDropoff" and i < delivery.stop
				Kit.icon(side, if done then "@check" else "@pin", 20, 72 + i * 28, 18, { ImageColor3 = if done then C.bright else C.amber })
				text(side, RoadNetwork.LocationById[id].name, 48, 69 + i * 28, wide - 70, 16)
			end
			local confirm = false
			local button: TextButton
			button = Kit.button({
				Parent = side,
				Text = "Cancel delivery",
				Position = UDim2.fromOffset(20, JOB_TALL - 57),
				Size = UDim2.fromOffset(260, 44),
				BackgroundColor3 = C.raised,
				TextSize = 17,
			}, function()
				if confirm then
					act("CancelJob")
				else
					confirm = true
					button.Text, button.BackgroundColor3 = "Tap again (ends your streak)", C.red
				end
			end)
			return
		end
		-- a streak lost to raiders, a smashed parcel or a late one can be bought back until the next delivery
		local p, saver = Store.get("Profile"), MonetizationConfig.ByKey.StreakSaver
		if p and p.lostStreak >= 3 and saver.id > 0 then
			local f = Kit.block(
				{ Name = "StreakSaver", Parent = list, LayoutOrder = 0, Size = UDim2.fromOffset(WIDTH, 60), BackgroundColor3 = C.card },
				{ rim = C.amber }
			)
			Kit.icon(f, "saver", 14, 10, 40)
			text(f, `You lost a streak of {p.lostStreak}`, 68, 9, 420, 19)
			text(f, "The Streak Saver brings it back, until your next delivery", 68, 34, 420, 14, { TextColor3 = C.muted })
			Kit.button({
				Name = "Save",
				Parent = f,
				Text = Purchases.price(saver),
				Position = UDim2.fromOffset(WIDTH - 142, 9),
				Size = UDim2.fromOffset(128, 42),
				TextSize = 19,
			}, function()
				Purchases.buy(saver)
			end)
		end
		local jobs = if offers then offers.jobs else {}
		local row: Frame
		for i, job in jobs do
			local column = (i - 1) % 3
			if column == 0 then
				row = line(i, JOB_TALL)
			end
			jobCard(row, job, i, function()
				if act("AcceptJob", job.id) then
					phone.close()
				end
			end).Position =
				UDim2.fromOffset(column * (JOB_WIDE + 11), 0)
		end
		refreshAt = if offers then offers.refreshAt else 0
		local foot = line(100, 42)
		if event then
			Kit.icon(foot, event.icon, 2, 5, 32)
			text(foot, event.title, 42, 2, 460, 16, { TextColor3 = C.amber })
			text(foot, if event.goal then `{event.done} of {event.goal} delivered` else event.body, 42, 21, 460, 14, { TextColor3 = C.muted })
		else
			text(foot, "Don't fancy these? Swap them for new ones.", 6, 11, 460, 15, { TextColor3 = C.muted })
		end
		refresh = Kit.button({
			Name = "Refresh",
			Parent = foot,
			Icon = "@refresh",
			Text = "New jobs",
			Position = UDim2.fromOffset(WIDTH - 200, 0),
			Size = UDim2.fromOffset(200, 40),
			BackgroundColor3 = C.raised,
			TextSize = 16,
		}, function()
			act("RefreshJobs")
		end)
	end
	live(container, { "Offers", "Delivery", "TownEvent" }, render)
	local lost = 0
	Store.on("Profile", function(p)
		if p.lostStreak ~= lost then
			lost = p.lostStreak
			if container.Visible then
				render()
			end
		end
	end)
	RunService.Heartbeat:Connect(function()
		if refresh and container.Visible then
			local wait = refreshAt - Workspace:GetServerTimeNow()
			refresh.Text = if wait > 0 then `New jobs in {math.ceil(wait)}s` else "New jobs"
		end
	end)
end

-- Depot -------------------------------------------------------------------------------------------
function Pages.Depot(container: Frame)
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 9)
	local safe: TextLabel? = nil
	local function banked(): number
		local d = Store.get("Depot")
		return if d then math.floor(DepotConfig.earn(d.couriers, d.banked, math.max(0, Workspace:GetServerTimeNow() - d.stamp) / 60, d.manager)) else 0
	end
	live(container, { "Depot", "Profile" }, function()
		local d, p = Store.get("Depot"), Store.get("Profile")
		if not d or not p then
			return
		end
		Kit.clear(list)
		local rate, full = DepotConfig.rate(d.couriers), d.couriers >= DepotConfig.MaxCouriers
		local middle = { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.muted }

		local cell = pairsOf(list, 236, 1)
		local top = cell()
		Kit.tag(text(top, "In the safe", 0, 14, HALF, 19, middle), "safe", 28)
		safe = text(top, Format.money(banked()), 0, 56, HALF, 44, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.cash, Font = Kit.Black })
		text(
			top,
			if d.couriers > 0 then `Holds up to {Format.money(DepotConfig.cap(d.couriers, d.manager))}` else "Hire a courier to start earning",
			0,
			118,
			HALF,
			15,
			middle
		)
		Kit.button({
			Parent = top,
			Text = "Collect",
			Position = UDim2.fromOffset(16, 166),
			Size = UDim2.fromOffset(HALF - 32, 54),
			TextSize = 21,
			BackgroundColor3 = if d.couriers > 0 then C.accent else C.raised,
		}, function()
			if act("CollectDepot") then
				Audio.play("Purchase")
			end
		end)

		local crew = cell()
		text(crew, `Couriers {d.couriers} / {DepotConfig.MaxCouriers}`, 16, 12, 170, 19)
		text(crew, `{Format.money(rate)}/min`, HALF - 126, 12, 110, 17, { TextColor3 = C.cash, TextXAlignment = Enum.TextXAlignment.Right })
		for i = 1, DepotConfig.MaxCouriers do
			local seat = Kit.new("Frame", {
				Parent = crew,
				BackgroundColor3 = if i <= d.couriers then C.raised else C.line,
				Position = UDim2.fromOffset(16 + (i - 1) % 5 * 67, 46 + (i - 1) // 5 * 56),
				Size = UDim2.fromOffset(62, 48),
			}, { Kit.corner(8), Kit.edge(0.85) })
			Kit.icon(
				seat,
				if i <= d.couriers then "courier" else "@courier",
				13,
				6,
				36,
				{ ImageColor3 = if i <= d.couriers then Color3.new(1, 1, 1) else C.raised }
			)
		end
		local cost = DepotConfig.cost(d.couriers)
		local locked = p.level < DepotConfig.MinLevel
		Kit.button({
			Parent = crew,
			Position = UDim2.fromOffset(16, 166),
			Size = UDim2.fromOffset(HALF - 32, 54),
			TextSize = 21,
			Text = if full then "Depot full" elseif locked then `Opens at level {DepotConfig.MinLevel}` else `Hire  {Format.money(cost)}`,
			BackgroundColor3 = if full or locked or p.cash < cost then C.raised else C.accent,
		}, function()
			if not full and not locked and act("HireCourier") then
				Audio.play("Purchase")
			end
		end)

		local info = card(list, WIDTH, 58, 3)
		Kit.icon(info, "bulb", 14, 11, 36)
		text(
			info,
			`Couriers earn while you play. They also work for up to {if d.manager then DepotConfig.ManagerHours else DepotConfig.OfflineHours} hours after you leave, at a quarter of the pace.`,
			62,
			9,
			WIDTH - 82,
			15,
			{ TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextColor3 = C.muted, Size = UDim2.fromOffset(WIDTH - 82, 40) }
		)
		local manager = MonetizationConfig.ByKey.DepotManager
		if not d.manager and Purchases.shown(manager) then
			local f = card(list, WIDTH, 62, 4)
			Kit.icon(f, manager.icon, 14, 11, 40)
			text(f, manager.name, 68, 10, 420, 18)
			text(f, manager.text, 68, 34, 480, 14, { TextColor3 = C.muted })
			Kit.button({
				Name = "Manager",
				Parent = f,
				Text = Purchases.price(manager),
				Position = UDim2.fromOffset(WIDTH - 142, 10),
				Size = UDim2.fromOffset(128, 42),
				TextSize = 19,
				BackgroundColor3 = if manager.id > 0 then C.accent else C.raised,
			}, function()
				Purchases.buy(manager)
			end)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if safe and container.Visible then
				safe.Text = Format.money(banked())
			end
		end
	end)
end

-- Goals -------------------------------------------------------------------------------------------
local RANK_COLORS =
	{ C.muted, Color3.fromRGB(214, 142, 92), Color3.fromRGB(190, 202, 222), C.amber, Color3.fromRGB(96, 208, 214), Color3.fromRGB(186, 156, 250) }

local SIDE, CELL, STEP = 60, 130, 118 -- the FREE / PASS labels, one prize, and how tall a prize is
local PICTURE = Vector2.new(CELL - 8, 82)

-- Pictures of looks, kept between redraws of the page: each is a whole car, drawn several times over
local pictures: { [string]: Frame } = {}

local function keepPictures()
	for _, picture in pictures do
		picture.Parent = nil
	end
end

local function dropPictures() -- the ones the page no longer shows
	for key, picture in pictures do
		if not picture.Parent then
			picture:Destroy()
			pictures[key] = nil
		end
	end
end

-- What these unlocks look like: a roof item or an effect by itself, anything else on the player's own car
local function lookPicture(parent: Instance, looks: { any }, x: number, y: number, w: number, h: number)
	local p = Store.get("Profile")
	local wanted: any = {}
	for _, unlock in looks do
		wanted[unlock.slot] = unlock.choice
	end
	local id = Garage.carFor(wanted)
	local style = table.clone(p.styles[id] or {})
	local option = if #looks == 1 then StyleConfig.choice(looks[1].slot, looks[1].choice) else nil
	local model = option and option.model
	local effect = option ~= nil and (looks[1].slot == "smoke" or looks[1].slot == "flame")
	local parts = { `{model or (if effect then option.name else id)} {w}` }
	if not model and not effect then
		for slot, choice in wanted do
			style[slot] = choice
		end
		for _, slot in StyleConfig.Slots do
			table.insert(parts, tostring(style[slot.key]))
		end
	end
	local key = table.concat(parts, "/")
	local picture = pictures[key]
	if not picture then
		picture = Kit.new("Frame", { Name = "Look", BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) })
		pictures[key] = picture
		picture.Parent = parent
		if effect then
			Preview.effect(picture, looks[1].slot, option)
		elseif model then
			local catalogue = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Parts")
			Preview.part(catalogue and catalogue:FindFirstChild(model), picture, Vector3.new(-0.7, 0.35, -1))
		else
			Preview.create(picture, id, style, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
		end
	end
	picture.Parent = parent
end

-- Makes a plate open the garage with these looks on the player's car. Back leads here again
local function tryOnClick(plate: Instance, name: string, looks: { any }, size: UDim2, back: string?)
	local button = Kit.new("TextButton", { Name = name, Parent = plate, BackgroundTransparency = 1, Size = size, ZIndex = 6 })
	button.Activated:Connect(function()
		Audio.play("Click")
		local wanted: any = {}
		for _, unlock in looks do
			wanted[unlock.slot] = unlock.choice
		end
		local Phone = require(script.Parent.Phone) :: any
		Phone.close()
		local function again()
			Phone.open(back or "Goals")
		end
		if not Garage.tryOn(wanted, looks[1].slot, again) then
			again()
		end
	end)
end

-- One prize on either track. `state` is "done", "locked" (needs the pass) or nil
local function prize(row: Frame, tier: any, column: number, y: number, rim: Color3?, state: string?)
	local unlock = tier.unlock and UnlockConfig.ById[tier.unlock]
	local f = Kit.block({
		Parent = row,
		Position = UDim2.fromOffset(SIDE + 6 + (column - 1) * (CELL + 5), y),
		Size = UDim2.fromOffset(CELL, STEP),
		BackgroundColor3 = if state == "done" then C.accentDark else C.card,
	}, { rim = rim, cut = 12 })
	local look = unlock and unlock.kind == "style"
	if look then
		lookPicture(f, { unlock }, 4, 4, PICTURE.X, PICTURE.Y)
		tryOnClick(f, unlock.id, { unlock }, UDim2.fromScale(1, 1))
	else
		local icon = if unlock then "tag" elseif tier.boost > 0 then "rocket" else "cash"
		Kit.icon(f, if state == "done" then "check" else icon, CELL / 2 - 26, 18, 52)
	end
	if state == "locked" then
		Kit.icon(f, "@lock", CELL - 26, 8, 16, { ImageColor3 = C.muted, ZIndex = 4 })
	elseif look and state == "done" then
		Kit.icon(f, "check", CELL - 29, 5, 22, { ZIndex = 4 })
	end
	Kit.label({
		Parent = f,
		Text = if unlock then unlock.name else rewardText(tier.cash, tier.boost),
		Position = UDim2.fromOffset(4, 84),
		Size = UDim2.fromOffset(CELL - 8, 32),
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
end

local function passBanner(list: ScrollingFrame, season: any)
	local item = MonetizationConfig.ByKey.SeasonPass
	local theme = SeasonConfig.theme(season.id)
	local f = Kit.block(
		{ Name = "SeasonPass", Parent = list, LayoutOrder = 2, Size = UDim2.fromOffset(WIDTH, 120), BackgroundColor3 = C.card },
		{ rim = C.amber }
	)
	local set, names = {}, {}
	for _, id in { theme.pass.wrap, theme.pass.topper, theme.pass.tint, theme.pass.glow } do
		table.insert(set, UnlockConfig.ById[id])
	end
	for _, id in { theme.pass.wrap, theme.pass.smoke, theme.pass.flame, theme.pass.topper } do
		table.insert(names, UnlockConfig.ById[id].name)
	end
	lookPicture(f, set, 6, 6, 160, 108) -- the whole set on their own car
	tryOnClick(f, "TryPass", set, UDim2.fromOffset(WIDTH - 176, 120))
	text(f, "Season Pass", 176, 14, 330, 24, { Font = Kit.Black, TextColor3 = C.amber })
	text(f, `{table.concat(names, ", ")} and more`, 176, 46, 396, 15, { TextWrapped = true })
	text(
		f,
		if season.pass
			then "Yours for this season. Every step pays on both tracks"
			else `For this season only ({season.daysLeft} day{if season.daysLeft == 1 then "" else "s"} left). Steps you have reached pay at once`,
		176,
		84,
		396,
		14,
		{ TextColor3 = C.muted }
	)
	Kit.button({
		Name = "BuyPass",
		Parent = f,
		Text = if season.pass then "Yours" elseif item.id > 0 then Purchases.price(item) else "Not on sale",
		Icon = if season.pass then "@check" else nil,
		Position = UDim2.fromOffset(WIDTH - 162, 36),
		Size = UDim2.fromOffset(146, 48),
		TextSize = 21,
		BackgroundColor3 = if season.pass or item.id <= 0 then C.raised else C.accent,
	}, function()
		if not season.pass then
			Purchases.buy(item)
		end
	end)
end

local function seasonPage(list: ScrollingFrame)
	local season = Store.get("Season")
	if not season then
		return
	end
	local top = card(list, WIDTH, 82, 1)
	Kit.marker(top, 16, 14, 24)
	text(top, season.name, 30, 10, 300, 24)
	text(top, "Press a look to see it on your car", 30, 35, 380, 14, { TextColor3 = C.muted })
	text(
		top,
		`{season.daysLeft} day{if season.daysLeft == 1 then "" else "s"} left` .. (if season.double then ", points count double!" else ""),
		WIDTH - 316,
		11,
		300,
		15,
		{ TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.muted }
	)
	local last = season.tiers[#season.tiers].points
	local _, fill = Kit.bar({ Parent = top, Position = UDim2.fromOffset(16, 58), Size = UDim2.fromOffset(WIDTH - 32, 10) }, C.amber)
	fill.Size = UDim2.fromScale(math.clamp(season.points / last, 0, 1), 1)
	text(top, `{math.min(season.points, last)} / {last} points`, WIDTH - 316, 33, 300, 16, { TextXAlignment = Enum.TextXAlignment.Right })
	local both = season.pass or Purchases.passShown()
	if both then
		passBanner(list, season)
	end
	local tall = if both then 28 + STEP * 2 + 8 else 28 + STEP
	for r = 0, 1 do
		local row = Kit.new("Frame", { Parent = list, LayoutOrder = 3 + r, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, tall) })
		local side = { TextXAlignment = Enum.TextXAlignment.Center, Font = Kit.Black }
		text(row, "FREE", 0, 28 + STEP / 2 - 11, SIDE, 18, side)
		if both then
			side.TextColor3 = C.amber
			text(row, "PASS", 0, 36 + STEP * 1.5 - 11, SIDE, 18, side)
		end
		for i = 1, 5 do
			local n = r * 5 + i
			local reached = n <= season.tier
			text(
				row,
				`{n}  -  {season.tiers[n].points} pts`,
				SIDE + 6 + (i - 1) * (CELL + 5),
				3,
				CELL,
				14,
				{ TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = if reached then C.bright else C.muted }
			)
			prize(row, season.tiers[n], i, 28, nil, if reached then "done" else nil)
			if both then
				local state = if n <= season.passTier then "done" elseif not season.pass then "locked" else nil
				prize(row, season.paid[n], i, 36 + STEP, C.amber, state)
			end
		end
	end
	local how = card(list, WIDTH, 62, 5)
	local P = SeasonConfig.Points
	text(
		how,
		`Points: daily goal {P.quest}, full shift {P.shift}, weekly goal {P.weekly}, each delivery {P.delivery} ({season.deliveriesLeft} left today).`,
		14,
		8,
		WIDTH - 28,
		15
	)
	text(how, "The free track is for everyone. Every set comes back in a later season.", 14, 32, WIDTH - 28, 15, { TextColor3 = C.muted })
end

local function ranksPage(list: ScrollingFrame, p: any)
	local cell = pairsOf(list, 84, 1)
	for _, track in RankConfig.Tracks do
		local count = RankConfig.count(track, p)
		local rank = RankConfig.rank(track, count)
		local goal = track.goals[rank + 1]
		local f = cell()
		tile(f, track.icon, RANK_COLORS[rank + 1], 13, 15, 54)
		text(f, track.name, 80, 9, 160, 18)
		text(
			f,
			RankConfig.Names[rank] or "No rank yet",
			HALF - 112,
			10,
			100,
			15,
			{ TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = RANK_COLORS[rank + 1] }
		)
		local _, fill = Kit.bar({ Parent = f, Position = UDim2.fromOffset(80, 41), Size = UDim2.fromOffset(HALF - 180, 8) }, RANK_COLORS[math.max(rank + 1, 2)])
		fill.Size = UDim2.fromScale(if goal then math.min(count / goal, 1) else 1, 1)
		text(f, if goal then `{count} / {goal}` else `{count}`, HALF - 92, 35, 80, 14, { TextXAlignment = Enum.TextXAlignment.Right })
		local boost = RankConfig.Boost[rank + 1]
		text(
			f,
			if not goal
				then "Mastered!"
				elseif boost > 0 then `Next: {RankConfig.Names[rank + 1]}, 2x cash {boost}m`
				else `Next: {RankConfig.Names[rank + 1]}, cash prize`,
			80,
			58,
			HALF - 92,
			13,
			{ TextColor3 = C.muted }
		)
	end
	local f = cell()
	tile(f, "star", C.amber, 13, 15, 54)
	text(f, `Courier stars: {p.stars}`, 80, 17, HALF - 92, 18)
	text(f, "One for every 6,000 XP after level 30", 80, 45, HALF - 92, 14, { TextColor3 = C.muted })
end

local function bookPage(list: ScrollingFrame)
	local book = Store.get("Book")
	if not book then
		return
	end
	local cell = pairsOf(list, 78, 1)
	local count = cell()
	Kit.tag(text(count, `{BookConfig.doorsAt(book.visits, 1)} of {#BookConfig.Doors} doors`, 14, 10, HALF - 28, 19), "book", 28)
	text(count, "Hearts at 1, 5 and 15 visits", 14, 44, HALF - 28, 15, { TextColor3 = C.muted })
	local today = cell()
	Kit.tag(text(today, RoadNetwork.LocationById[book.regular.id].name, 14, 10, HALF - 28, 19, { TextColor3 = C.amber }), "@letter", 21)
	text(
		today,
		if book.regular.done then "Today's regular is served. Thank you!" else "Today's regular. Look for them in Jobs",
		14,
		44,
		HALF - 28,
		14,
		{ TextColor3 = C.muted }
	)
	header(list, "Rewards", 3)
	local reward = pairsOf(list, 52, 4)
	for _, m in BookConfig.Milestones do
		local paid, needed = book.paid[m.id] == true, BookConfig.doorsNeeded(m.doors)
		local f = reward(if paid then C.accentDark else nil)
		text(f, `{needed} doors with`, 12, 5, 110, 16)
		for i = 1, m.heart do
			Kit.icon(f, "@heart", 104 + i * 19, 8, 15, { ImageColor3 = C.pink })
		end
		text(
			f,
			`2x cash {m.boost}m` .. (if m.unlock then `, title "{UnlockConfig.ById[m.unlock].name}"` else ""),
			12,
			27,
			HALF - 24,
			14,
			{ TextColor3 = C.cash }
		)
		if paid then
			Kit.icon(f, "@check", HALF - 38, 14, 24, { ImageColor3 = C.cash })
		else
			text(f, `{BookConfig.doorsAt(book.visits, m.heart)} / {needed}`, HALF - 92, 6, 80, 15, { TextXAlignment = Enum.TextXAlignment.Right })
		end
	end
	header(list, "Every front door", 10)
	for i, door in BookConfig.Doors do
		local column = (i - 1) % 3
		local row = list:FindFirstChild(`Doors{(i - 1) // 3}`)
			or Kit.new(
				"Frame",
				{ Parent = list, Name = `Doors{(i - 1) // 3}`, LayoutOrder = 10 + (i + 2) // 3, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, 30) }
			)
		local hearts = BookConfig.hearts(book.visits[door.id] or 0)
		local f = Kit.new("Frame", {
			Parent = row,
			Position = UDim2.fromOffset(column * 248, 0),
			Size = UDim2.fromOffset(240, 30),
			BackgroundColor3 = if hearts > 0 then C.card else C.line,
		}, { Kit.corner(7) })
		text(f, door.name, 11, 5, 165, 14, { TextColor3 = if hearts > 0 then C.text else C.muted })
		for h = 1, hearts do
			Kit.icon(f, "@heart", 235 - h * 18, 8, 14, { ImageColor3 = C.pink })
		end
	end
end

local function titlesPage(list: ScrollingFrame, p: any)
	header(list, "Titles show over your head. Earn them, then pick one to wear", 0)
	local sources = {
		t_courier = "Reach Master in any rank",
		t_regular = "Two hearts at every door",
		t_town = "Three hearts at every door",
		t_vip = "Comes with Courier+ VIP",
		t_club = "For Courier Club members",
	}
	local cell = pairsOf(list, 74, 1)
	for _, unlock in UnlockConfig.List do
		local owned = p.unlocks[unlock.id] == true or (unlock.robux ~= nil and p.passes[unlock.robux] == true)
		local worn = owned and p.title == unlock.id
		local sold = if unlock.robux == "Club"
			then Purchases.clubShown()
			elseif unlock.robux then Purchases.shown(MonetizationConfig.ByKey[unlock.robux])
			elseif unlock.pass then Purchases.passShown()
			else true
		if unlock.kind == "title" and (owned or sold) then
			local f = cell(if worn then C.accentDark else nil)
			text(f, unlock.name, 14, 11, 170, 20, { TextColor3 = if owned then C.amber else C.muted })
			text(
				f,
				if owned then "Yours" else sources[unlock.id] or (if unlock.pass then "From a Season Pass" else "From a season track"),
				14,
				41,
				180,
				14,
				{ TextColor3 = C.muted }
			)
			Kit.button({
				Parent = f,
				Icon = if owned then nil else "@lock",
				Text = if worn then "Take off" elseif owned then "Wear" else "Locked",
				Position = UDim2.fromOffset(HALF - 102, 16),
				Size = UDim2.fromOffset(90, 42),
				TextSize = 17,
				BackgroundColor3 = if owned then C.accent else C.raised,
			}, function()
				if owned then
					act("SetTitle", if worn then "" else unlock.id)
				end
			end)
		end
	end
end

local showGoals: ((number) -> ())? = nil -- picks a tab of the Goals page

function Pages.Goals(container: Frame)
	local names = { "Today", "Season", "Ranks", "Town book", "Titles" }
	local icons = { "@flag", "@trophy", "@medal", "@book", "@tag" }
	local shown = 1
	local list = Kit.scroller({ Parent = container, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 1, -46) }, 10)
	local today =
		Kit.new("Frame", { Name = "Today", Parent = container, BackgroundTransparency = 1, Position = list.Position, Size = list.Size, Visible = false })
	Goals(today)
	local buttons: { TextButton } = {}
	local function render()
		local p = Store.get("Profile")
		if not p then
			return
		end
		local scrollTo = list.CanvasPosition
		keepPictures()
		Kit.clear(list)
		for i, button in buttons do
			button.BackgroundColor3 = if i == shown then C.amber else C.slate
		end
		today.Visible, list.Visible = shown == 1, shown ~= 1
		if shown == 2 then
			seasonPage(list)
		end
		dropPictures()
		if shown == 1 then
			return
		elseif shown == 3 then
			ranksPage(list, p)
		elseif shown == 4 then
			bookPage(list)
		elseif shown == 5 then
			titlesPage(list, p)
		end
		task.defer(function()
			list.CanvasPosition = scrollTo
		end)
	end
	for i, name in names do
		buttons[i] = Kit.button({
			Name = `{name:gsub(" ", "")}Tab`,
			Parent = container,
			Icon = icons[i],
			Text = name,
			TextSize = 16,
			Position = UDim2.fromOffset(4 + (i - 1) * 150, 2),
			Size = UDim2.fromOffset(144, 36),
		}, function()
			shown = i
			list.CanvasPosition = Vector2.zero
			render()
		end)
	end
	showGoals = function(tab)
		shown = tab
		list.CanvasPosition = Vector2.zero
		render()
	end
	live(container, { "Profile", "Season", "Book" }, render)
end

-- Rewards -----------------------------------------------------------------------------------------
-- Roblox's own invite window. There is no prize for inviting, only for playing together.
local function invite()
	local player = Players.LocalPlayer
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if not ok or not can then
		Toasts.notice("Invites aren't available right now", nil, "warn")
		return
	end
	pcall(function()
		SocialService:PromptGameInvite(player)
	end)
end

function Pages.Rewards(container: Frame)
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 9)
	live(container, { "Rewards", "Friends" }, function()
		local r = Store.get("Rewards")
		if not r then
			return
		end
		local scrollTo = list.CanvasPosition
		Kit.clear(list)
		-- the calendar has a screen of its own; this is the way in
		local center = { TextXAlignment = Enum.TextXAlignment.Center }
		local d = card(list, WIDTH, 84, 2)
		tile(d, "gift", C.amber, 14, 14, 56)
		text(d, `Daily rewards: day {r.dailySlot} of {#r.daily}`, 86, 16, 400, 21)
		text(
			d,
			if r.dailyClaimable then "Today's is ready to open!" else `Tomorrow: {r.tomorrow.name or rewardText(r.tomorrow.cash, r.tomorrow.boost)}`,
			86,
			46,
			400,
			15,
			{ TextColor3 = C.muted }
		)
		Kit.button({
			Name = "OpenDaily",
			Parent = d,
			Text = if r.dailyClaimable then "Open" else "Look",
			Position = UDim2.fromOffset(WIDTH - 158, 20),
			Size = UDim2.fromOffset(142, 44),
			TextSize = 19,
			BackgroundColor3 = if r.dailyClaimable then C.amber else C.raised,
		}, function()
			DailyRewards.open()
		end)

		local duo = pairsOf(list, 134, 3)
		local shift = duo()
		text(shift, "Shift card", 12, 8, 150, 19)
		text(
			shift,
			`{math.min(r.shift.stamps, 5)} of 5 this week`,
			HALF - 142,
			9,
			130,
			16,
			{ TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.amber }
		)
		for i = 1, 5 do
			local stamped = i <= r.shift.stamps
			local stamp = Kit.new("Frame", {
				Parent = shift,
				BackgroundColor3 = if stamped then C.accent else C.line,
				Position = UDim2.fromOffset(12 + (i - 1) * 68, 38),
				Size = UDim2.fromOffset(62, 38),
			}, { Kit.corner(8), Kit.edge(0.85) })
			if stamped then
				Kit.icon(stamp, "@check", 20, 8, 22)
			end
		end
		for _, m in r.shift.milestones do
			text(shift, `2x {m.boost}m`, 12 + (m.stamps - 1) * 68, 81, 62, 14, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.cash })
		end
		text(
			shift,
			if r.shift.today then "Today is stamped. See you tomorrow!" else "Finish all 3 daily goals for a stamp",
			12,
			107,
			HALF - 24,
			14,
			{ TextColor3 = C.muted }
		)

		local crowd = duo()
		local friends = Store.get("Friends")
		local names = if friends then friends.names else {}
		local bonus = if friends then math.floor((friends.bonus - 1) * 100 + 0.5) else 10
		Kit.tag(text(crowd, "Better with friends", 12, 8, HALF - 24, 19), "friends", 28)
		text(
			crowd,
			if #names > 0 then `{table.concat(names, ", ")} {if #names == 1 then "is" else "are"} in town` else "Play in the same town as a friend",
			12,
			34,
			HALF - 24,
			15,
			{ TextColor3 = C.muted }
		)
		text(crowd, if #names > 0 then `You both earn +{bonus}%` else `and you both earn +{bonus}%`, 12, 54, HALF - 24, 15, { TextColor3 = C.cash })
		Kit.button({
			Parent = crowd,
			Text = "Invite friends",
			Position = UDim2.fromOffset(12, 82),
			Size = UDim2.fromOffset(HALF - 24, 42),
			TextSize = 17,
			BackgroundColor3 = C.raised,
		}, invite)

		header(list, "Play today, get rewarded", 4)
		local track = card(list, WIDTH, 128, 5)
		for i, m in r.playtime do
			local ready = r.playSeconds >= m.minutes * 60
			local x = 10 + (i - 1) * 120
			text(track, `{m.minutes} min`, x, 7, 114, 15, center)
			text(track, rewardText(m.cash, m.boost), x, 29, 114, 15, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.cash })
			local since = if i == 1 then 0 else r.playtime[i - 1].minutes * 60
			local _, fill = Kit.bar({ Parent = track, Position = UDim2.fromOffset(x + 4, 58), Size = UDim2.fromOffset(106, 7) }, C.amber)
			fill.Size = UDim2.fromScale(math.clamp((r.playSeconds - since) / (m.minutes * 60 - since), 0, 1), 1)
			Kit.button({
				Parent = track,
				Icon = if m.claimed then "@check" elseif ready then nil else "@lock",
				Text = if m.claimed then "Done" elseif ready then "Claim" else "Wait",
				Position = UDim2.fromOffset(x + 4, 79),
				Size = UDim2.fromOffset(106, 37),
				TextSize = 15,
				BackgroundColor3 = if ready and not m.claimed then C.accent else C.raised,
			}, function()
				if ready and not m.claimed and act("ClaimPlaytime", i) then
					Audio.play("Purchase")
				end
			end)
		end

		task.defer(function()
			list.CanvasPosition = scrollTo
		end)
	end)
end

-- Shop --------------------------------------------------------------------------------------------
local PACK_TALL, TILE = 336, Vector2.new(160, 92)
local EFFECTS = { glowStyle = "Glow", smoke = "Tyre smoke", flame = "Nitro flames", marks = "Skid marks" }

-- "Gift" in the corner of something that can be given away
local function giftButton(parent: Instance, item: MonetizationConfig.Item, x: number, y: number, w: number, h: number, z: number?)
	if Gifts.can(item) then
		local button = Kit.button({
			Name = `Gift{item.key}`,
			Parent = parent,
			Text = "",
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = C.slate,
			ZIndex = z or 2,
		}, function()
			Gifts.pick(item)
		end)
		Kit.icon(button, "@gift", 0, 0, h * 0.66, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = (z or 2) + 1 })
	end
end

-- The press of any button with a price on it
local function buy(item: MonetizationConfig.Item)
	if item.id <= 0 then
		Toasts.notice("Not on sale yet", nil, "warn")
	else
		Purchases.buy(item)
	end
end

local STARTER_TALL = 132
local function starterBlock(list: Instance, item: MonetizationConfig.Item, order: number, p: any)
	local f = Kit.block(
		{ Name = item.key, Parent = list, LayoutOrder = order, Size = UDim2.fromOffset(WIDTH, STARTER_TALL), BackgroundColor3 = Color3.fromRGB(28, 58, 110) },
		{ rim = C.amber }
	)
	text(f, item.name:upper(), 22, 12, 330, 32, { Font = Kit.Black, TextColor3 = C.amber, Outline = 3 })
	for i, line in
		{
			{ "cash", Format.money(item.cash or 0) },
			{ "rocket", `{item.boostMinutes} minutes of 2x cash` },
			{ "spray", "Airmail wrap, only in this pack" },
		}
	do
		Kit.icon(f, line[1], 22, 28 + i * 25, 22)
		text(f, line[2], 52, 29 + i * 25, 290, 16)
	end
	local slot, choice = StyleConfig.lookOf(item.key)
	if slot and choice then
		local plate = Kit.new("Frame", {
			Parent = f,
			Position = UDim2.fromOffset(350, 8),
			Size = UDim2.fromOffset(196, STARTER_TALL - 16),
			BackgroundTransparency = 1,
			ZIndex = 2,
		})
		Preview.create(plate, p.equipped, { [slot] = choice }, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
		tryOnClick(plate, "TryAirmail", { { slot = slot, choice = choice } }, UDim2.fromScale(1, 1), "Shop")
	end
	Kit.button({
		Name = "Buy",
		Parent = f,
		Text = Purchases.price(item),
		Position = UDim2.fromOffset(WIDTH - 178, 62),
		Size = UDim2.fromOffset(160, 54),
		TextSize = 24,
		BackgroundColor3 = if item.id > 0 then C.accent else C.raised,
	}, function()
		buy(item)
	end)
	text(f, "Once per player", WIDTH - 178, 38, 108, 14, { TextColor3 = C.muted })
	giftButton(f, item, WIDTH - 64, 12, 46, 40)
end

local CELL_TALL = 110
-- What a card in the shop does besides being bought
local EXTRAS: { [string]: { words: string, mine: string, open: () -> () } } = {
	NumberPlate = {
		words = "Try it",
		mine = "Change",
		open = function()
			Personal.open("Plates")
		end,
	},
	HornPack = {
		words = "Listen",
		mine = "Change",
		open = function()
			Personal.open("Horns")
		end,
	},
}

local function shopCard(f: Frame, item: MonetizationConfig.Item, p: any)
	local owned, extra = p.passes[item.key] == true, EXTRAS[item.key]
	f.Name = item.key
	tile(f, item.icon, C.amber, 13, 14, 54)
	text(f, item.name, 81, 9, HALF - 81 - 66, 18)
	text(f, item.text, 81, 34, 168, 13, {
		TextColor3 = C.muted,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		Size = UDim2.fromOffset(168, 70),
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	giftButton(f, item, HALF - 58, 9, 46, 36)
	if extra and not owned then
		Kit.button({
			Name = "Try",
			Parent = f,
			Text = extra.words,
			Position = UDim2.fromOffset(9, 75),
			Size = UDim2.fromOffset(66, 26),
			TextSize = 12,
			BackgroundColor3 = C.slate,
		}, extra.open)
	end
	Kit.button({
		Name = "Buy",
		Parent = f,
		Text = if not owned then Purchases.price(item) elseif extra then extra.mine else "Owned",
		Position = UDim2.fromOffset(HALF - 104, 58),
		Size = UDim2.fromOffset(92, 40),
		TextSize = 17,
		BackgroundColor3 = if (owned and not extra) or item.id <= 0 then C.raised else C.accent,
	}, function()
		if owned and extra then
			extra.open()
		elseif not owned then
			buy(item)
		end
	end)
end

-- A full-width row with one button
local function shopRow(
	list: Instance,
	order: number,
	name: string,
	icon: string,
	title: string,
	words: string,
	button: string,
	on: boolean,
	press: () -> ()
): Frame
	local f = Kit.block({ Name = name, Parent = list, LayoutOrder = order, Size = UDim2.fromOffset(WIDTH, 84), BackgroundColor3 = C.card }, { rim = C.amber })
	tile(f, icon, C.amber, 14, 14, 56)
	text(f, title, 86, 10, 440, 20)
	text(f, words, 86, 37, 440, 14, {
		TextColor3 = C.muted,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		Size = UDim2.fromOffset(440, 38),
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	Kit.button({
		Name = "Go",
		Parent = f,
		Text = button,
		Position = UDim2.fromOffset(WIDTH - 178, 20),
		Size = UDim2.fromOffset(162, 44),
		TextSize = 18,
		BackgroundColor3 = if on then C.accent else C.raised,
	}, press)
	return f
end

-- Two loud blocks next to each other, each showing everything that is in it. A press on an effect tries it on.
local function packBlock(row: Frame, item: MonetizationConfig.Item, column: number, p: any)
	local thunder = item.key == "ThunderPack"
	local f = Kit.block({
		Name = item.key,
		Parent = row,
		Position = UDim2.fromOffset(column * (HALF + GAP), 0),
		Size = UDim2.fromOffset(HALF, PACK_TALL),
		BackgroundColor3 = if thunder then Color3.fromRGB(24, 60, 160) else Color3.fromRGB(196, 60, 160),
	}, { rim = if thunder then Color3.fromRGB(255, 232, 92) else Color3.new(1, 1, 1) })
	PackArt.fill(f, if thunder then "Thunder" else "Rainbow")
	text(f, item.name:upper(), 16, 9, HALF - 82, 38, { -- room for the gift button
		Font = Kit.Black,
		TextColor3 = if thunder then Color3.fromRGB(255, 232, 92) else Color3.new(1, 1, 1),
		Outline = 4,
		ZIndex = 5,
	})

	giftButton(f, item, HALF - 58, 10, 46, 40, 7)

	local have, missing, apart = 0, 0, 0
	for i, key in item.gives :: { string } do
		local single = MonetizationConfig.ByKey[key]
		local slot, choice = StyleConfig.lookOf(key)
		if not slot or not choice then
			continue
		end
		local mine = p.passes[key] == true
		apart += Purchases.robux(single)
		have += if mine then 1 else 0
		missing += if mine then 0 else Purchases.robux(single)
		local plate = Kit.new("Frame", {
			Name = slot,
			Parent = f,
			Position = UDim2.fromOffset(17 + (i - 1) % 2 * (TILE.X + 9), 62 + (i - 1) // 2 * (TILE.Y + 9)),
			Size = UDim2.fromOffset(TILE.X, TILE.Y),
			BackgroundColor3 = Color3.fromRGB(20, 22, 34),
			BackgroundTransparency = 0.12,
			ZIndex = 2,
		}, { Kit.corner(14), Kit.stroke(C.black, 3) })
		local picture = Kit.new("Frame", {
			Name = "Look",
			Parent = plate,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, -9),
			Size = UDim2.fromOffset(TILE.X, 80),
			BackgroundTransparency = 1,
			ZIndex = 3,
		}, { Kit.new("UIScale", { Scale = if slot == "glowStyle" or slot == "flame" then 1.05 else 0.98 }) })
		Preview.effect(picture, slot, StyleConfig.choice(slot, choice))
		text(plate, EFFECTS[slot], 0, TILE.Y - 25, TILE.X, 18, { TextXAlignment = Enum.TextXAlignment.Center, Outline = 2.5, ZIndex = 6 })
		if mine then
			Kit.icon(plate, "check", TILE.X - 28, 5, 22, { ZIndex = 6 })
		end
		tryOnClick(plate, `Try{key}`, { { slot = slot, choice = choice } }, UDim2.fromScale(1, 1), "Shop")
	end

	-- every figure here is worked out from the real prices, and nobody is sold a pack that costs more than what they lack
	local price, all = Purchases.robux(item), missing == 0
	local dearer = not all and missing <= price
	local line = if all
		then "All four are yours"
		elseif dearer then `You have {have} of 4`
		elseif apart > price then `Save R$ {apart - price}!`
		else "All four in one"
	local under = if all
		then "Fit them in the garage"
		elseif dearer then "One by one is cheaper"
		elseif item.id <= 0 then "Not on sale yet"
		else `R$ {apart} one by one`
	text(f, line, 18, 268, 180, 23, { Font = Kit.Black, TextColor3 = Color3.fromRGB(255, 236, 110), Outline = 3, ZIndex = 5 })
	text(f, under, 18, 297, 180, 15, { Outline = 2.5, ZIndex = 5 })
	local sells = not all and not dearer
	Kit.button({
		Name = "Buy",
		Parent = f,
		Text = if all then "Yours" elseif dearer then "See them" else Purchases.price(item),
		Icon = if all then "@check" else nil,
		Position = UDim2.fromOffset(HALF - 161, 267),
		Size = UDim2.fromOffset(144, 52),
		TextSize = 25,
		ZIndex = 5,
		BackgroundColor3 = if sells and item.id > 0 then C.accent else C.raised,
	}, function()
		if sells and item.id > 0 then
			Purchases.buy(item)
		elseif sells then
			Toasts.notice("Not on sale yet", nil, "warn")
		else
			local Phone = require(script.Parent.Phone) :: any
			Phone.close()
			Garage.open("Effects")
		end
	end)
end

function Pages.Shop(container: Frame)
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 9)
	local adReady = false
	local function render()
		local p = Store.get("Profile")
		if not p then
			return
		end
		local scrollTo = list.CanvasPosition
		Kit.clear(list)
		local count = 0
		local starter = MonetizationConfig.ByKey.StarterPack
		if Purchases.shown(starter) and not p.passes.StarterPack then
			count += 1
			starterBlock(list, starter, 1, p)
		end
		local club = MonetizationConfig.Club
		if Purchases.clubShown() then
			count += 1
			local member = p.passes[club.key] == true
			local words = if member then "Member" elseif club.subscription == "" then "Not open yet" else `{Purchases.clubPrice()} a month`
			shopRow(list, 2, club.key, club.icon, club.name, club.text, words, not member and club.subscription ~= "", function()
				if not member then
					Purchases.joinClub()
				end
			end)
		end
		local pass, season = MonetizationConfig.ByKey.SeasonPass, Store.get("Season")
		if pass.id > 0 and season then
			count += 1
			local f = shopRow(
				list,
				3,
				pass.key,
				pass.icon,
				`{pass.name}: {season.name}`,
				pass.text,
				if season.pass then "Yours" else "See prizes",
				not season.pass,
				function()
					require(script.Parent.Phone).show("Goals")
					if showGoals then
						showGoals(2)
					end
				end
			)
			giftButton(f, pass, WIDTH - 232, 20, 46, 44)
		end
		if adReady then
			count += 1
			local reward = MonetizationConfig.ByKey.AdBoost
			shopRow(list, 4, "Ad", reward.icon, "Watch an ad", `{reward.text}. Up to {MonetizationConfig.Ads.perDay} a day`, "Watch", true, function()
				adReady = false
				if act("WatchAd") then
					adReady = Purchases.adReady()
				end
				render()
			end)
		end

		local groups: { { any } } = { {}, {}, {}, {}, {}, {} }
		for i, group in { MonetizationConfig.Passes, MonetizationConfig.Products } do
			for _, item in group do
				if Purchases.shown(item) and item.key ~= "StreakSaver" and not item.season and not item.starter and not item.ad then
					local at = if item.gives
						then 1
						elseif item.cash then 2
						elseif i == 2 then 3
						elseif item.vehicle then 5
						elseif StyleConfig.lookOf(item.key) and item.key ~= "CourierPlus" then 6
						else 4
					table.insert(groups[at], item)
				end
			end
		end
		for g, group in groups do
			if #group == 0 then
				continue
			end
			count += #group
			if g == 1 then
				local row = Kit.new("Frame", {
					Name = "Packs",
					Parent = list,
					LayoutOrder = 10,
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(WIDTH, PACK_TALL),
				})
				for i, item in group do
					packBlock(row, item, i - 1, p)
				end
				continue
			end
			header(list, ({ "", "Cash", "Boosts and treats", "For good", "Cars", "Looks" })[g], g * 20 - 1)
			local cell = pairsOf(list, CELL_TALL, g * 20)
			for _, item in group do
				shopCard(cell(), item, p)
			end
		end
		if MonetizationConfig.PrivateServers then
			count += 1
			shopRow(list, 200, "Private", "lock", "Private server", "A town of your own for you and your friends", "Get one", true, Purchases.privateServer)
		end
		if count == 0 then
			local f = card(list, WIDTH, 150, 1)
			Kit.icon(f, "cart", (WIDTH - 60) / 2, 10, 60)
			text(f, "The shop opens soon", 0, 76, WIDTH, 24, { TextXAlignment = Enum.TextXAlignment.Center })
			text(f, "Nothing for sale yet. Go and earn it!", 0, 110, WIDTH, 16, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.muted })
		else
			header(list, "Optional extras. Never needed to progress", 0)
		end
		task.defer(function()
			list.CanvasPosition = scrollTo
		end)
	end
	live(container, { "Profile", "Season" }, render)
	container:GetPropertyChangedSignal("Visible"):Connect(function()
		if container.Visible then
			local ready = Purchases.adReady()
			if ready ~= adReady then
				adReady = ready
				render()
			end
		end
	end)
end

return Pages
