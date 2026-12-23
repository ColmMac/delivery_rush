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
local UnlockConfig = require(Shared.UnlockConfig)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local DailyRewards = require(script.Parent.DailyRewards)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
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

-- An icon in a dark square; flat ones take the colour given
local function tile(parent: Instance, icon: string, color: Color3, x: number, y: number, size: number)
	local back = Kit.new(
		"Frame",
		{ Parent = parent, BackgroundColor3 = C.line, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size) },
		{ Kit.corner(9), Kit.edge(0.85) }
	)
	local name = Icons.flat(icon)
	local flat = name ~= icon
	local side = size * (if flat then 0.58 else 0.9)
	Kit.icon(back, name, 0, 0, side, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ImageColor3 = if flat then color else C.text,
	})
end

local function header(parent: Instance, content: string, order: number)
	Kit.label({ Parent = parent, LayoutOrder = order, Text = content, Size = UDim2.fromOffset(WIDTH, 22), TextSize = 19 })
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
		{ Name = "Photo", Parent = f, Size = UDim2.new(1, 0, 0, PHOTO), BackgroundColor3 = t.color },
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
			Text = "Accept  ›",
			Position = UDim2.fromOffset(13, JOB_TALL - 57),
			Size = UDim2.fromOffset(JOB_WIDE - 26, 44),
			TextSize = 19,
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
			Kit.icon(foot, Icons.flat(event.icon), 6, 9, 24, { ImageColor3 = C.amber })
			text(foot, event.title, 42, 2, 460, 16, { TextColor3 = C.amber })
			text(foot, event.body, 42, 21, 460, 14, { TextColor3 = C.muted })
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
		return if d then math.floor(DepotConfig.earn(d.couriers, d.banked, math.max(0, Workspace:GetServerTimeNow() - d.stamp) / 60)) else 0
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
		Kit.tag(text(top, "In the safe", 0, 14, HALF, 19, middle), "@safe", 22)
		safe = text(top, Format.money(banked()), 0, 56, HALF, 44, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.cash, Font = Kit.Black })
		text(
			top,
			if d.couriers > 0 then `Holds up to {Format.money(DepotConfig.cap(d.couriers))}` else "Hire a courier to start earning",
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
			Kit.icon(seat, "@courier", 16, 9, 30, { ImageColor3 = if i <= d.couriers then C.amber else C.raised })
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
		Kit.icon(info, "@bulb", 18, 15, 28, { ImageColor3 = C.amber })
		text(
			info,
			`Couriers earn while you play. They also work for up to {DepotConfig.OfflineHours} hours after you leave, at a quarter of the pace.`,
			62,
			9,
			WIDTH - 82,
			15,
			{ TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextColor3 = C.muted, Size = UDim2.fromOffset(WIDTH - 82, 40) }
		)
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

-- Progress ----------------------------------------------------------------------------------------
local RANK_COLORS =
	{ C.muted, Color3.fromRGB(214, 142, 92), Color3.fromRGB(190, 202, 222), C.amber, Color3.fromRGB(96, 208, 214), Color3.fromRGB(186, 156, 250) }

local function seasonPage(list: ScrollingFrame)
	local season = Store.get("Season")
	if not season then
		return
	end
	local top = card(list, WIDTH, 82, 1)
	Kit.marker(top, 16, 14, 24)
	text(top, season.name, 30, 10, 300, 24)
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
	for r = 0, 1 do
		local row = Kit.new("Frame", { Parent = list, LayoutOrder = 2 + r, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, 96) })
		for i = 1, 5 do
			local n = r * 5 + i
			local tier = season.tiers[n]
			local done = n <= season.tier
			local unlock = tier.unlock and UnlockConfig.ById[tier.unlock]
			local t = Kit.block({
				Parent = row,
				Position = UDim2.fromOffset((i - 1) * 148.5, 0),
				Size = UDim2.fromOffset(142, 96),
				BackgroundColor3 = if done then C.accentDark else C.card,
			})
			Kit.icon(
				t,
				if done then "@check" elseif unlock then (if unlock.kind == "title" then "@tag" else "@spray") elseif tier.boost > 0 then "@rocket" else "@cash",
				57,
				11,
				28,
				{ ImageColor3 = if done then C.cash elseif unlock then C.amber else C.text }
			)
			Kit.label({
				Parent = t,
				Text = if unlock then unlock.name else rewardText(tier.cash, tier.boost),
				Position = UDim2.fromOffset(4, 42),
				Size = UDim2.fromOffset(134, 30),
				TextSize = 14,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			text(t, `{tier.points}`, 0, 74, 142, 13, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.muted })
		end
	end
	local how = card(list, WIDTH, 62, 4)
	text(how, `Points: daily quest 10, full shift 15, weekly quest 40, each delivery 1 ({season.deliveriesLeft} left today).`, 14, 8, WIDTH - 28, 15)
	text(how, "Everything here is free, and every set comes back in a later season.", 14, 32, WIDTH - 28, 15, { TextColor3 = C.muted })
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
	Kit.tag(text(count, `{BookConfig.doorsAt(book.visits, 1)} of {#BookConfig.Doors} doors`, 14, 10, HALF - 28, 19), "@book", 21)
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
	local sources = { t_courier = "Reach Master in any rank", t_regular = "Two hearts at every door", t_town = "Three hearts at every door" }
	local cell = pairsOf(list, 74, 1)
	for _, unlock in UnlockConfig.List do
		if unlock.kind == "title" then
			local owned, worn = p.unlocks[unlock.id] == true, p.title == unlock.id
			local f = cell(if worn then C.accentDark else nil)
			text(f, unlock.name, 14, 11, 170, 20, { TextColor3 = if owned then C.amber else C.muted })
			text(f, if owned then "Yours" else sources[unlock.id] or "From a season track", 14, 41, 180, 14, { TextColor3 = C.muted })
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

function Pages.Progress(container: Frame)
	local names = { "Season", "Ranks", "Town book", "Titles" }
	local icons = { "@trophy", "@medal", "@book", "@tag" }
	local shown = 1
	local list = Kit.scroller({ Parent = container, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 1, -46) }, 10)
	local buttons: { TextButton } = {}
	local function render()
		local p = Store.get("Profile")
		if not p then
			return
		end
		local scrollTo = list.CanvasPosition
		Kit.clear(list)
		for i, button in buttons do
			button.BackgroundColor3 = if i == shown then C.amber else C.slate
		end
		if shown == 1 then
			seasonPage(list)
		elseif shown == 2 then
			ranksPage(list, p)
		elseif shown == 3 then
			bookPage(list)
		else
			titlesPage(list, p)
		end
		task.defer(function()
			list.CanvasPosition = scrollTo
		end)
	end
	for i, name in names do
		buttons[i] = Kit.button({
			Parent = container,
			Icon = icons[i],
			Text = name,
			TextSize = 16,
			Position = UDim2.fromOffset(2 + (i - 1) * 142, 2),
			Size = UDim2.fromOffset(136, 36),
		}, function()
			shown = i
			list.CanvasPosition = Vector2.zero
			render()
		end)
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
			if r.shift.today then "Today is stamped. See you tomorrow!" else "Finish all 3 daily quests for a stamp",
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
		Kit.tag(text(crowd, "Better with friends", 12, 8, HALF - 24, 19), "@friends", 21)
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

		header(list, "Quests", 6)
		local cell = pairsOf(list, 86, 7)
		for _, quest in r.quests do
			local done = quest.progress >= quest.goal
			local q = cell()
			text(q, (if quest.weekly then "Weekly: " else "") .. quest.text, 14, 8, HALF - 28, 16, { TextColor3 = if quest.weekly then C.amber else C.text })
			local _, fill =
				Kit.bar({ Parent = q, Position = UDim2.fromOffset(14, 40), Size = UDim2.fromOffset(HALF - 142, 8) }, if done then C.bright else C.amber)
			fill.Size = UDim2.fromScale(math.min(quest.progress / quest.goal, 1), 1)
			text(q, `{Format.commas(quest.progress)} / {Format.commas(quest.goal)}  ·  +{quest.xp} XP`, 14, 56, HALF - 142, 14, { TextColor3 = C.muted })
			Kit.button({
				Parent = q,
				Text = if quest.claimed then "Claimed" else Format.money(quest.cash),
				Position = UDim2.fromOffset(HALF - 112, 36),
				Size = UDim2.fromOffset(100, 39),
				TextSize = 16,
				BackgroundColor3 = if done and not quest.claimed then C.accent else C.raised,
			}, function()
				if done and not quest.claimed and act("ClaimQuest", quest.index) then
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
function Pages.Shop(container: Frame)
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 9)
	local function render()
		local p = Store.get("Profile")
		if not p then
			return
		end
		Kit.clear(list)
		local count = 0
		for g, group in { MonetizationConfig.Passes, MonetizationConfig.Products } do
			local cell = pairsOf(list, 92, g * 20)
			for _, item in group do
				if item.id > 0 and item.key ~= "StreakSaver" then
					if count == 0 then
						header(list, "Optional extras. Never needed to progress", 0)
					end
					count += 1
					local owned = p.passes[item.key] == true
					local f = cell()
					tile(f, item.icon, C.amber, 13, 19, 54)
					text(f, item.name, 81, 9, 270, 18)
					text(f, item.text, 81, 33, 110, 13, {
						TextColor3 = C.muted,
						TextWrapped = true,
						TextTruncate = Enum.TextTruncate.None,
						Size = UDim2.fromOffset(168, 54),
						TextYAlignment = Enum.TextYAlignment.Top,
					})
					Kit.button({
						Parent = f,
						Text = if owned then "Owned" else Purchases.price(item),
						Position = UDim2.fromOffset(HALF - 104, 40),
						Size = UDim2.fromOffset(92, 40),
						TextSize = 17,
						BackgroundColor3 = if owned then C.raised else C.accent,
					}, function()
						if not owned then
							Purchases.buy(item)
						end
					end)
				end
			end
		end
		if count == 0 then
			local f = card(list, WIDTH, 150, 1)
			Kit.icon(f, "@cart", (WIDTH - 44) / 2, 20, 44, { ImageColor3 = C.amber })
			text(f, "The shop opens soon", 0, 76, WIDTH, 24, { TextXAlignment = Enum.TextXAlignment.Center })
			text(f, "Nothing for sale yet. Go and earn it!", 0, 110, WIDTH, 16, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.muted })
		end
	end
	live(container, { "Profile" }, render)
end

return Pages
