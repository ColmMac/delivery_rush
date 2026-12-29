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
local Kit = require(script.Parent.Plate)
local Live = require(script.Parent.Live)
local Goals = require(script.Parent.Goals)
local SeasonPage = require(script.Parent.SeasonPage)
local ShopPage = require(script.Parent.ShopPage)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Pages = {}
local WIDTH, HALF, GAP = 736, 363, 10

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
local PATIENCE = 6 -- seconds the page waits for the server to say yes to a job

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
	-- what it pays, with the city's share of that at the other end of the line
	local pay, city = Format.money(job.payment * job.mapPay), job.mapPay > 1
	text(f, pay, 15, 219, if city then 124 else JOB_WIDE - 30, if city and #pay > 6 then 24 else 30, { TextColor3 = C.cash, Font = Kit.Black })
	if city then
		text(f, `{job.mapPay}x city pay`, JOB_WIDE - 99, 228, 84, 14, { TextColor3 = C.amber, TextXAlignment = Enum.TextXAlignment.Right })
	end
	local book = Store.get("Book")
	for i = 1, if book then BookConfig.hearts(book.visits[last.id] or 0) else 0 do
		Kit.icon(f, "@heart", JOB_WIDE - 10 - i * 19, PHOTO - 20, 16, { ImageColor3 = C.pink, ZIndex = 4 })
	end
	if onAccept then
		Kit.button({
			Name = "Accept",
			Parent = f,
			Text = "Accept",
			Position = UDim2.fromOffset(13, JOB_TALL - 57),
			Size = UDim2.fromOffset(JOB_WIDE - 26, 44),
			TextSize = 24,
		}, onAccept):SetAttribute("Job", job.id)
	else
		text(f, "On the road", 15, JOB_TALL - 48, JOB_WIDE - 30, 18, { TextColor3 = C.amber })
	end
	return f
end

function Pages.Jobs(container: Frame, phone: any)
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 10)
	local refresh: TextButton? = nil
	local refreshAt = 0
	local shown: string? = nil -- what is drawn now: cards are only built again when they would come out different
	local starting: string? = nil -- the job being accepted. The page holds still until the server has answered
	local footer: (() -> ())? = nil
	local function line(order: number, height: number): Frame
		return Kit.new("Frame", { Parent = list, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, height) })
	end
	local render: () -> ()
	local function accept(job: any)
		starting = job.id
		task.delay(PATIENCE, function() -- no answer at all: give the page back
			if starting == job.id then
				starting = nil
				render()
			end
		end)
		for _, item in list:GetDescendants() do
			if item:IsA("TextButton") and item.Name == "Accept" then
				local mine = item:GetAttribute("Job") == job.id
				item.Text, item.BackgroundTransparency = if mine then "Starting..." else item.Text, if mine then 0 else 0.6
			end
		end
		local ok = act("AcceptJob", job.id)
		if starting == job.id then
			starting = nil
		end
		if ok and phone.page() == "Jobs" then
			phone.close()
		end
		render()
	end
	function render()
		if starting then
			return
		end
		local delivery, offers = Store.get("Delivery"), Store.get("Offers")
		local p, book = Store.get("Profile"), Store.get("Book")
		local key = { if p then tostring(p.lostStreak) else "" }
		if delivery then
			table.insert(key, `{delivery.job.id} {delivery.stage} {delivery.stop}`)
		else
			for _, job in if offers then offers.jobs else {} do
				local last = job.dropoffs[#job.dropoffs]
				table.insert(key, `{job.id} {job.payment} {job.mapPay} {if book then book.visits[last] or 0 else 0}`)
			end
			refreshAt = if offers then offers.refreshAt else 0
		end
		local now = table.concat(key, "|")
		if now == shown then
			if footer then
				footer()
			end
			return
		end
		shown = now
		Kit.clear(list)
		refresh, footer = nil, nil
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
		local saver = MonetizationConfig.ByKey.StreakSaver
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
				accept(job)
			end).Position = UDim2.fromOffset(column * (JOB_WIDE + 11), 0)
		end
		-- the event in town changes much more often than the jobs do, so it only changes its own words
		local foot = line(100, 42)
		local picture = Kit.icon(foot, "friends", 2, 5, 32)
		local title = text(foot, "", 42, 2, 460, 16, { Name = "Event", TextColor3 = C.amber })
		local body = text(foot, "", 42, 21, 460, 14, { TextColor3 = C.muted })
		local swap = text(foot, "Don't fancy these? Swap them for new ones.", 6, 11, 460, 15, { TextColor3 = C.muted })
		local function town()
			local event = Store.get("TownEvent")
			picture.Visible, title.Visible, body.Visible, swap.Visible = not not event, not not event, not not event, not event
			if event then
				Icons.set(picture, event.icon)
				title.Text = event.title
				body.Text = if event.goal then `{event.done} of {event.goal} parcels delivered by everyone` else event.body
			end
		end
		footer = town
		town()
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
	Live(container, { "Offers", "Delivery", "TownEvent", "Book" }, render)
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
	Live(container, { "Depot", "Profile" }, function()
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
				Position = UDim2.fromOffset(HALF - 130, 16),
				Size = UDim2.fromOffset(118, 42), -- the padlock and the word both fit on a small phone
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

function Pages.Goals(container: Frame, phone: any)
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
		Kit.clear(list)
		for i, button in buttons do
			button.BackgroundColor3 = if i == shown then C.amber else C.slate
		end
		today.Visible, list.Visible = shown == 1, shown ~= 1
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
			if name == "Season" then -- a page of its own, which the shop opens too
				phone.open("Season")
				return
			end
			shown = i
			list.CanvasPosition = Vector2.zero
			render()
		end)
	end
	Live(container, { "Profile", "Season", "Book" }, render)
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
	Live(container, { "Rewards", "Friends" }, function()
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

-- Pages big enough for a file of their own
Pages.Shop = ShopPage
Pages.Season = SeasonPage

return Pages
