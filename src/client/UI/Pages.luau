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
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleStats = require(Shared.VehicleStats)

local Audio = require(script.Parent.Parent.Audio)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local Preview = require(script.Parent.Preview)
local Stylist = require(script.Parent.Stylist)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Pages = {}
local WIDTH, HALF, GAP = 592, 291, 10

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

local function tile(parent: Instance, icon: string, color: Color3, x: number, y: number, size: number)
	local back = Kit.new(
		"Frame",
		{ Parent = parent, BackgroundColor3 = color, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size) },
		{ Kit.corner(13), Kit.shade(), Kit.stroke(C.ink, 2.5) }
	)
	Kit.icon(back, icon, size * 0.04, size * 0.04, size * 0.92)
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
local function stop(f: Frame, name: string, color: Color3, y: number)
	Kit.new(
		"Frame",
		{ Parent = f, Position = UDim2.fromOffset(118, y + 4), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = color },
		{ Kit.corner(6), Kit.stroke(C.ink, 2) }
	)
	text(f, name, 137, y, HALF - 145, 14)
end

local function jobCard(f: Frame, job: any, onAccept: (() -> ())?)
	local t = DeliveryConfig.Types[job.type]
	local last = RoadNetwork.LocationById[job.dropoffs[#job.dropoffs]]
	-- the kind of delivery, big enough to tell apart at a glance
	local kind = Kit.block({ Parent = f, Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(98, 98), BackgroundColor3 = t.color }, 13)
	Kit.icon(kind, DeliveryConfig.icon(job), 10, 0, 78)
	text(kind, t.name, 2, 76, 94, 14, { TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
	text(f, job.item, 118, 8, HALF - 126, 17)
	if job.regularDay then
		f.BackgroundColor3 = C.pink
		Kit.tag(text(f, `Regular, +{math.floor((BookConfig.RegularTip - 1) * 100 + 0.5)}%`, 118, 33, HALF - 126, 15), "letter", 24)
	else
		for i = 1, job.difficulty do
			Kit.icon(f, "star", 116 + (i - 1) * 20, 32, 21)
		end
		local book = Store.get("Book")
		for i = 1, if book then BookConfig.hearts(book.visits[last.id] or 0) else 0 do
			Kit.icon(f, "heart", HALF - 10 - i * 20, 33, 19)
		end
	end
	stop(f, RoadNetwork.LocationById[job.pickup].name, C.blue, 62)
	stop(f, if #job.dropoffs > 1 then `{#job.dropoffs} stops, to {last.name}` else last.name, C.accent, 84)
	text(f, Format.money(job.payment), 12, 114, 130, 27, { TextColor3 = C.cash })
	text(f, `{Format.distance(job.distance)}  ·  {Format.time(job.timeLimit)}`, 12, 143, 130, 14, { TextColor3 = C.muted })
	if onAccept then
		Kit.button({ Parent = f, Text = "ACCEPT", Position = UDim2.fromOffset(HALF - 142, 116), Size = UDim2.fromOffset(130, 43), TextSize = 22 }, onAccept)
	end
end

function Pages.Jobs(container: Frame, phone: any)
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 10)
	local refresh: TextButton? = nil
	local refreshAt = 0
	local function render()
		Kit.clear(list)
		refresh = nil
		local delivery, offers, event = Store.get("Delivery"), Store.get("Offers"), Store.get("TownEvent")
		if event then
			local f = card(list, WIDTH, 46, 0, C.purple)
			Kit.tag(text(f, `{event.title}  {event.body}`, 14, 11, WIDTH - 28, 18), event.icon, 34)
		end
		if delivery then
			header(list, "Your delivery", 1)
			local cell = pairsOf(list, 168, 2)
			jobCard(cell(), delivery.job)
			local side = cell(C.bg)
			text(side, "On the road!", 14, 12, HALF - 28, 22)
			text(side, "Follow the arrows to the ring.", 14, 42, HALF - 28, 15, { TextColor3 = C.muted })
			local confirm = false
			local button: TextButton
			button = Kit.button({
				Parent = side,
				Text = "Cancel delivery",
				Position = UDim2.fromOffset(12, 108),
				Size = UDim2.fromOffset(HALF - 24, 46),
				BackgroundColor3 = C.red,
				TextSize = 18,
			}, function()
				if confirm then
					act("CancelJob")
				else
					confirm = true
					button.Text = "Tap again (ends your streak)"
				end
			end)
			return
		end
		local cell = pairsOf(list, 168, 2)
		for _, job in offers and offers.jobs or {} do
			jobCard(cell(), job, function()
				if act("AcceptJob", job.id) then
					phone.close()
				end
			end)
		end
		refreshAt = if offers then offers.refreshAt else 0
		local more = cell(C.bg)
		Kit.icon(more, "refresh", (HALF - 70) / 2, 10, 70)
		text(more, "Don't fancy these?", 0, 80, HALF, 17, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.muted })
		refresh = Kit.button({
			Parent = more,
			Text = "Refresh jobs",
			Position = UDim2.fromOffset(40, 113),
			Size = UDim2.fromOffset(HALF - 80, 44),
			BackgroundColor3 = C.blue,
			TextSize = 18,
		}, function()
			act("RefreshJobs")
		end)
	end
	live(container, { "Offers", "Delivery", "TownEvent" }, render)
	RunService.Heartbeat:Connect(function()
		if refresh and container.Visible then
			local wait = refreshAt - Workspace:GetServerTimeNow()
			refresh.Text = if wait > 0 then `New jobs in {math.ceil(wait)}s` else "Refresh jobs"
			refresh.BackgroundColor3 = if wait > 0 then C.raised else C.blue
		end
	end)
end

-- Garage ------------------------------------------------------------------------------------------
function Pages.Garage(container: Frame, phone: any)
	local SIDE = 290
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 10)
	local selected: string? = nil
	local styling = false
	local arrived = false
	-- with a car open, the car and its main button stay in view on the left while the options scroll on the right
	local pinned = Kit.new("Frame", { Parent = container, Name = "Pinned", BackgroundTransparency = 1, Size = UDim2.new(0, SIDE, 1, 0), Visible = false })
	local render: () -> ()
	local function pin(on: boolean)
		pinned.Visible = on
		Kit.clear(pinned)
		list.Position = UDim2.fromOffset(if on then SIDE + 7 else 0, 0)
		list.Size = UDim2.new(1, if on then -SIDE - 7 else 0, 1, 0)
	end

	local function detail(p: any, id: string)
		local stats = VehicleConfig.ById[id]
		pin(true)
		local f = card(pinned, SIDE, 218, 1, C.blue)
		f.Position = UDim2.fromOffset(3, 3)
		f.Size = UDim2.fromOffset(SIDE - 3, 215)
		local preview = Preview.create(f, id, Stylist.draft(id, p.styles[id]), { Position = UDim2.fromOffset(4, 26), Size = UDim2.new(1, -8, 1, -62) })
		text(f, stats.name, 0, 184, SIDE - 3, 22, { TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
		Kit.button({
			Parent = f,
			Text = "< All cars",
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.fromOffset(104, 34),
			BackgroundColor3 = C.orange,
			TextSize = 16,
			ZIndex = 3,
		}, function()
			selected = nil
			list.CanvasPosition = Vector2.zero
			render()
		end)
		for i, name in { "Upgrades", "Style" } do
			local active = styling == (i == 2)
			Kit.button({
				Parent = pinned,
				Icon = if i == 1 then "wrench" else "spray",
				Text = name,
				TextSize = 18,
				Position = UDim2.fromOffset(3 + (i - 1) * 146, 230),
				Size = UDim2.fromOffset(141, 44),
				BackgroundColor3 = if active then C.amber else C.raised,
			}, function()
				styling = name == "Style"
				list.CanvasPosition = Vector2.zero
				render()
			end)
		end
		if styling then
			local buy =
				Kit.new("Frame", { Parent = pinned, BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 288), Size = UDim2.fromOffset(SIDE - 3, 52) })
			Stylist.render(list, buy, preview, p, id, render)
			return
		end
		Kit.tag(
			text(pinned, `{Format.money(p.cash)} to spend`, 3, 288, SIDE - 3, 20, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.cash }),
			"cash",
			34
		)
		text(pinned, stats.tagline, 3, 318, SIDE - 3, 15, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.muted })
		for i, part in VehicleStats.UpgradeOrder do
			local info = VehicleStats.Upgrades[part]
			local level = p.upgrades[id] and p.upgrades[id][part] or 0
			local u = card(list, Stylist.Width, 78, 3 + i)
			tile(u, info.icon, C.bg, 9, 9, 42)
			text(u, info.name, 61, 6, 130, 18)
			text(u, info.text, 61, 28, 136, 13, { TextColor3 = C.muted })
			for k = 1, VehicleStats.MaxUpgrade do
				Kit.new("Frame", {
					Parent = u,
					Position = UDim2.fromOffset(12 + (k - 1) * 37, 59),
					Size = UDim2.fromOffset(32, 10),
					BackgroundColor3 = if k <= level then C.accent else C.line,
				}, { Kit.corner(5), Kit.stroke(C.ink, 2) })
			end
			local maxed = level >= VehicleStats.MaxUpgrade
			local cost = if maxed then 0 else VehicleStats.upgradeCost(id, level + 1)
			Kit.button({
				Name = `Upgrade{part}`,
				Parent = u,
				Text = if maxed then "MAX" else Format.money(cost),
				Position = UDim2.fromOffset(Stylist.Width - 98, 16),
				Size = UDim2.fromOffset(88, 44),
				TextSize = 18,
				BackgroundColor3 = if maxed then C.amber elseif p.cash >= cost then C.accent else C.raised,
			}, function()
				if not maxed and act("BuyUpgrade", id, part) then
					Audio.play("Purchase")
				end
			end)
		end
	end

	render = function()
		local p = Store.get("Profile")
		if not p or Stylist.busy() then
			return
		end
		if not arrived then
			arrived = true
			-- with only one car there is nothing to choose between
			selected = if (p.boughtCars or 1) <= 1 then p.equipped else nil
		end
		local scrollTo = list.CanvasPosition
		Kit.clear(list)
		if selected and p.owned[selected] then
			detail(p, selected)
			list.CanvasPosition = scrollTo
			return
		end
		pin(false)
		local cell = pairsOf(list, 118, 1)
		for _, stats in VehicleConfig.List do
			if p.owned[stats.id] then
				local driving = p.equipped == stats.id
				local f = cell(if driving then C.accentDark else nil)
				Preview.create(f, stats.id, p.styles[stats.id], { Position = UDim2.fromOffset(4, 10), Size = UDim2.fromOffset(134, 98) })
				text(f, stats.name, 138, 8, 146, 18)
				text(f, if driving then "In use" else stats.tagline, 138, 32, 146, 14, { TextColor3 = if driving then C.cash else C.muted })
				Kit.button({ Parent = f, Text = "Drive", Position = UDim2.fromOffset(138, 62), Size = UDim2.fromOffset(70, 42), TextSize = 18 }, function()
					if act("SpawnVehicle", stats.id) then
						phone.close()
					end
				end)
				Kit.button({
					Parent = f,
					Text = "Tune",
					Position = UDim2.fromOffset(214, 62),
					Size = UDim2.fromOffset(68, 42),
					TextSize = 18,
					BackgroundColor3 = C.orange,
				}, function()
					selected, styling = stats.id, false
					list.CanvasPosition = Vector2.zero
					render()
				end)
			end
		end
		local go = cell(C.purple)
		text(go, "Want something faster?", 0, 14, HALF, 19, { TextXAlignment = Enum.TextXAlignment.Center })
		Kit.button({
			Parent = go,
			Icon = "flag",
			Text = "Guide me to Rush Motors",
			Position = UDim2.fromOffset(14, 52),
			Size = UDim2.fromOffset(HALF - 28, 50),
			BackgroundColor3 = C.amber,
			TextSize = 18,
		}, function()
			Navigator.toDealership()
			phone.close()
		end)
	end
	live(container, { "Profile" }, render)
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
		Kit.tag(text(top, "In the safe", 0, 14, HALF, 19, middle), "safe", 40)
		safe = text(top, Format.money(banked()), 0, 56, HALF, 46, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.cash })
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
			Text = "COLLECT",
			Position = UDim2.fromOffset(16, 166),
			Size = UDim2.fromOffset(HALF - 32, 54),
			TextSize = 26,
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
				BackgroundColor3 = if i <= d.couriers then C.blue else C.line,
				Position = UDim2.fromOffset(16 + (i - 1) % 5 * 53, 46 + (i - 1) // 5 * 56),
				Size = UDim2.fromOffset(47, 48),
			}, { Kit.corner(11), Kit.stroke(C.ink, 2.5) })
			if i <= d.couriers then
				Kit.icon(seat, "courier", 2, 2, 43)
			end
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

		local info = card(list, WIDTH, 64, 3, C.purple)
		Kit.icon(info, "bulb", 6, 5, 52)
		text(
			info,
			`Couriers earn while you play. They also work for up to {DepotConfig.OfflineHours} hours after you leave, at a quarter of the pace.`,
			66,
			8,
			WIDTH - 82,
			16,
			{ TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Size = UDim2.fromOffset(WIDTH - 82, 48) }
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
	{ C.card, Color3.fromRGB(176, 106, 58), Color3.fromRGB(132, 146, 172), Color3.fromRGB(222, 160, 20), Color3.fromRGB(38, 168, 176), C.purple }

local function seasonPage(list: ScrollingFrame)
	local season = Store.get("Season")
	if not season then
		return
	end
	local top = card(list, WIDTH, 92, 1, C.purple)
	text(top, season.name, 16, 9, 300, 26)
	text(
		top,
		`{season.daysLeft} day{if season.daysLeft == 1 then "" else "s"} left` .. (if season.double then ", points count double!" else ""),
		WIDTH - 316,
		14,
		300,
		16,
		{ TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.muted }
	)
	local last = season.tiers[#season.tiers].points
	local bar, fill = Kit.bar({ Parent = top, Position = UDim2.fromOffset(16, 50), Size = UDim2.fromOffset(WIDTH - 32, 28) }, C.amber)
	fill.Size = UDim2.fromScale(math.clamp(season.points / last, 0, 1), 1)
	Kit.label({
		Parent = bar,
		Text = `{math.min(season.points, last)} / {last} points`,
		Size = UDim2.fromScale(1, 1),
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	for r = 0, 1 do
		local row = Kit.new("Frame", { Parent = list, LayoutOrder = 2 + r, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, 96) })
		for i = 1, 5 do
			local n = r * 5 + i
			local tier = season.tiers[n]
			local done = n <= season.tier
			local unlock = tier.unlock and UnlockConfig.ById[tier.unlock]
			local t = Kit.block({
				Parent = row,
				Position = UDim2.fromOffset((i - 1) * 119, 0),
				Size = UDim2.fromOffset(113, 96),
				BackgroundColor3 = if done then C.accentDark elseif unlock then C.pink else C.card,
			}, 14)
			Kit.icon(
				t,
				if done then "check" elseif unlock then (if unlock.kind == "title" then "tag" else "spray") elseif tier.boost > 0 then "rocket" else "cash",
				34,
				1,
				45
			)
			Kit.label({
				Parent = t,
				Text = if unlock then unlock.name else rewardText(tier.cash, tier.boost),
				Position = UDim2.fromOffset(4, 42),
				Size = UDim2.fromOffset(105, 30),
				TextSize = 14,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			text(t, `{tier.points}`, 0, 75, 113, 13, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.muted })
		end
	end
	local how = card(list, WIDTH, 62, 4, C.bg)
	text(how, `Points: daily quest 10, full shift 15, weekly quest 40, each delivery 1 ({season.deliveriesLeft} left today).`, 14, 8, WIDTH - 28, 15)
	text(how, "Everything here is free, and every set comes back in a later season.", 14, 32, WIDTH - 28, 15, { TextColor3 = C.muted })
end

local function ranksPage(list: ScrollingFrame, p: any)
	local cell = pairsOf(list, 84, 1)
	for _, track in RankConfig.Tracks do
		local count = RankConfig.count(track, p)
		local rank = RankConfig.rank(track, count)
		local goal = track.goals[rank + 1]
		local f = cell(RANK_COLORS[rank + 1])
		tile(f, track.icon, C.bg, 10, 13, 54)
		text(f, track.name, 76, 8, 130, 19)
		text(f, RankConfig.Names[rank] or "No rank yet", HALF - 112, 10, 100, 15, { TextXAlignment = Enum.TextXAlignment.Right })
		local bar, fill = Kit.bar({ Parent = f, Position = UDim2.fromOffset(76, 38), Size = UDim2.fromOffset(HALF - 90, 20) }, C.accent)
		fill.Size = UDim2.fromScale(if goal then math.min(count / goal, 1) else 1, 1)
		text(bar, if goal then `{count} / {goal}` else `{count}`, 0, 0, HALF - 90, 14, { TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
		local boost = RankConfig.Boost[rank + 1]
		text(
			f,
			if not goal
				then "Mastered!"
				elseif boost > 0 then `Next: {RankConfig.Names[rank + 1]}, 2x cash {boost}m`
				else `Next: {RankConfig.Names[rank + 1]}, cash prize`,
			76,
			61,
			HALF - 88,
			13
		)
	end
	local f = cell(C.amber)
	tile(f, "star", C.bg, 10, 13, 54)
	text(f, `Courier stars: {p.stars}`, 76, 14, HALF - 88, 19)
	text(f, "One for every 6,000 XP after level 30", 76, 44, HALF - 88, 14)
end

local function bookPage(list: ScrollingFrame)
	local book = Store.get("Book")
	if not book then
		return
	end
	local cell = pairsOf(list, 78, 1)
	local count = cell()
	Kit.tag(text(count, `{BookConfig.doorsAt(book.visits, 1)} of {#BookConfig.Doors} doors`, 14, 10, HALF - 28, 21), "book", 36)
	text(count, "Hearts at 1, 5 and 15 visits", 14, 44, HALF - 28, 15, { TextColor3 = C.muted })
	local today = cell(C.pink)
	Kit.tag(text(today, RoadNetwork.LocationById[book.regular.id].name, 14, 10, HALF - 28, 19), "letter", 36)
	text(today, if book.regular.done then "Today's regular is served. Thank you!" else "Today's regular. Look for them in Jobs", 14, 44, HALF - 28, 14)
	header(list, "Rewards", 3)
	local reward = pairsOf(list, 52, 4)
	for _, m in BookConfig.Milestones do
		local paid, needed = book.paid[m.id] == true, BookConfig.doorsNeeded(m.doors)
		local f = reward(if paid then C.accentDark else nil)
		text(f, `{needed} doors with`, 12, 5, 110, 16)
		for i = 1, m.heart do
			Kit.icon(f, "heart", 98 + i * 20, 5, 20)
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
			Kit.icon(f, "check", HALF - 46, 8, 36)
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
			Position = UDim2.fromOffset(column * 199, 0),
			Size = UDim2.fromOffset(193, 30),
			BackgroundColor3 = if hearts > 0 then C.card else C.line,
		}, { Kit.corner(10) })
		text(f, door.name, 9, 5, 130, 14, { TextColor3 = if hearts > 0 then C.text else C.muted })
		for h = 1, hearts do
			Kit.icon(f, "heart", 190 - h * 18, 7, 17)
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
				Icon = if owned then nil else "lock",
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
	local icons = { "trophy", "medal", "book", "tag" }
	local shown = 1
	local list = Kit.scroller({ Parent = container, Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 1, -50) }, 10)
	local buttons: { TextButton } = {}
	local function render()
		local p = Store.get("Profile")
		if not p then
			return
		end
		local scrollTo = list.CanvasPosition
		Kit.clear(list)
		for i, button in buttons do
			button.BackgroundColor3 = if i == shown then C.amber else C.raised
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
			TextSize = 18,
			Position = UDim2.fromOffset(3 + (i - 1) * 149, 3),
			Size = UDim2.fromOffset(143, 40),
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
		header(list, "Daily reward", 1)
		local d = card(list, WIDTH, 160, 2)
		local center = { TextXAlignment = Enum.TextXAlignment.Center }
		for i, reward in r.daily do
			local today = i == r.dailySlot
			local ready = today and r.dailyClaimable
			local t = Kit.block({
				Parent = d,
				BackgroundColor3 = if reward.claimed then C.bg elseif ready then C.amber elseif i == #r.daily then C.purple else C.blue,
				Position = UDim2.fromOffset(9 + (i - 1) * 82, 10),
				Size = UDim2.fromOffset(77, 88),
			}, 12)
			text(t, `Day {i}`, 0, 3, 77, 15, center)
			Kit.icon(t, if reward.claimed then "check" elseif i == #r.daily then "gift" elseif reward.boost > 0 then "rocket" else "cash", 15, 18, 47)
			Kit.label({
				Parent = t,
				Text = rewardText(reward.cash, reward.boost),
				Position = UDim2.fromOffset(2, 64),
				Size = UDim2.fromOffset(73, 19),
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Center,
			})
		end
		Kit.button({
			Name = "ClaimDaily",
			Parent = d,
			Text = if r.dailyClaimable then "CLAIM TODAY'S REWARD" else `Tomorrow: {rewardText(r.tomorrow.cash, r.tomorrow.boost)}`,
			Position = UDim2.fromOffset(130, 109),
			Size = UDim2.fromOffset(WIDTH - 260, 42),
			TextSize = 20,
			BackgroundColor3 = if r.dailyClaimable then C.accent else C.raised,
		}, function()
			if act("ClaimDaily") then
				Audio.play("Purchase")
			end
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
				Position = UDim2.fromOffset(12 + (i - 1) * 54, 38),
				Size = UDim2.fromOffset(48, 40),
			}, { Kit.corner(11), Kit.stroke(C.ink, 2.5) })
			if stamped then
				Kit.icon(stamp, "check", 6, 2, 36)
			end
		end
		for _, m in r.shift.milestones do
			text(shift, `2x {m.boost}m`, 6 + (m.stamps - 1) * 54, 82, 60, 14, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.cash })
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

		local crowd = duo(C.purple)
		local friends = Store.get("Friends")
		local names = if friends then friends.names else {}
		local bonus = if friends then math.floor((friends.bonus - 1) * 100 + 0.5) else 10
		Kit.tag(text(crowd, "Better with friends", 12, 8, HALF - 24, 19), "friends", 32)
		text(
			crowd,
			if #names > 0 then `{table.concat(names, ", ")} {if #names == 1 then "is" else "are"} in town` else "Play in the same town as a friend",
			12,
			34,
			HALF - 24,
			15
		)
		text(crowd, if #names > 0 then `You both earn +{bonus}%` else `and you both earn +{bonus}%`, 12, 54, HALF - 24, 15, { TextColor3 = C.cash })
		Kit.button({
			Parent = crowd,
			Text = "Invite friends",
			Position = UDim2.fromOffset(12, 82),
			Size = UDim2.fromOffset(HALF - 24, 42),
			TextSize = 19,
			BackgroundColor3 = C.blue,
		}, invite)

		header(list, "Play today, get rewarded", 4)
		local track = card(list, WIDTH, 128, 5)
		for i, m in r.playtime do
			local ready = r.playSeconds >= m.minutes * 60
			local x = 10 + (i - 1) * 96
			text(track, `{m.minutes} min`, x, 7, 90, 16, center)
			text(track, rewardText(m.cash, m.boost), x, 30, 90, 15, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.cash })
			local since = if i == 1 then 0 else r.playtime[i - 1].minutes * 60
			local _, fill = Kit.bar({ Parent = track, Position = UDim2.fromOffset(x + 4, 56), Size = UDim2.fromOffset(84, 12) }, C.amber)
			fill.Size = UDim2.fromScale(math.clamp((r.playSeconds - since) / (m.minutes * 60 - since), 0, 1), 1)
			Kit.button({
				Parent = track,
				Icon = if m.claimed then "check" elseif ready then nil else "lock",
				Text = if m.claimed then "Done" elseif ready then "CLAIM" else "Wait",
				Position = UDim2.fromOffset(x + 3, 78),
				Size = UDim2.fromOffset(86, 40),
				TextSize = 17,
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
			local q = cell(if quest.weekly then C.purple else nil)
			text(q, (if quest.weekly then "Weekly: " else "") .. quest.text, 12, 7, HALF - 24, 16)
			local bar, fill = Kit.bar({ Parent = q, Position = UDim2.fromOffset(12, 36), Size = UDim2.fromOffset(164, 20) }, C.accent)
			fill.Size = UDim2.fromScale(math.min(quest.progress / quest.goal, 1), 1)
			text(
				bar,
				`{Format.commas(quest.progress)} / {Format.commas(quest.goal)}`,
				0,
				0,
				164,
				14,
				{ TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 }
			)
			text(q, `+{quest.xp} XP`, 12, 60, 160, 14, { TextColor3 = C.muted })
			Kit.button({
				Parent = q,
				Text = if quest.claimed then "Claimed" else Format.money(quest.cash),
				Position = UDim2.fromOffset(HALF - 102, 34),
				Size = UDim2.fromOffset(91, 42),
				TextSize = 18,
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
					tile(f, item.icon, if g == 1 then C.purple else C.bg, 11, 18, 54)
					text(f, item.name, 77, 8, 202, 18)
					text(f, item.text, 77, 32, 110, 13, {
						TextColor3 = C.muted,
						TextWrapped = true,
						TextTruncate = Enum.TextTruncate.None,
						Size = UDim2.fromOffset(112, 54),
						TextYAlignment = Enum.TextYAlignment.Top,
					})
					Kit.button({
						Parent = f,
						Text = if owned then "Owned" else Purchases.price(item),
						Position = UDim2.fromOffset(HALF - 98, 38),
						Size = UDim2.fromOffset(87, 42),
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
			Kit.icon(f, "cart", (WIDTH - 72) / 2, 4, 72)
			text(f, "The shop opens soon", 0, 76, WIDTH, 24, { TextXAlignment = Enum.TextXAlignment.Center })
			text(f, "Nothing for sale yet. Go and earn it!", 0, 110, WIDTH, 16, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.muted })
		end
	end
	live(container, { "Profile" }, render)
end

return Pages
