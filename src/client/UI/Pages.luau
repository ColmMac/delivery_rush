--!strict
-- The four phone pages. Each is build(container) and re-renders from Store topics.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DepotConfig = require(Shared.DepotConfig)
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)
local CosmeticConfig = require(Shared.CosmeticConfig)
local MilestoneConfig = require(Shared.MilestoneConfig)
local PaintConfig = require(Shared.PaintConfig)
local RewardConfig = require(Shared.RewardConfig)
local SprintConfig = require(Shared.SprintConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local VehicleConfig = require(Shared.VehicleConfig)
local VehicleStats = require(Shared.VehicleStats)

local Audio = require(script.Parent.Parent.Audio)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local Preview = require(script.Parent.Preview)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Pages = {}
local WIDTH = 296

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

local function card(parent: Instance, height: number, order: number): Frame
	return Kit.new("Frame", { Parent = parent, LayoutOrder = order, Size = UDim2.fromOffset(WIDTH, height), BackgroundColor3 = C.card }, { Kit.corner(14) })
end

local function header(parent: Instance, content: string, order: number)
	Kit.label({ Parent = parent, LayoutOrder = order, Text = content, Size = UDim2.fromOffset(WIDTH, 20), TextSize = 13, TextColor3 = C.muted })
end

local function stars(n: number): string
	return string.rep("★", n) .. string.rep("☆", 5 - n)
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
local function jobCard(parent: Instance, job: any, order: number, onAccept: (() -> ())?): Frame
	local t = DeliveryConfig.Types[job.type]
	local from = RoadNetwork.LocationById[job.pickup]
	local last = RoadNetwork.LocationById[job.dropoffs[#job.dropoffs]]
	local to = if #job.dropoffs > 1 then `{#job.dropoffs} stops, ending {last.name}` else last.name
	local f = card(parent, if onAccept then 148 else 104, order)
	Kit.new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 0,
		BackgroundColor3 = t.color,
		Text = `{t.icon} {t.name}`,
		Position = UDim2.fromOffset(12, 11),
		Size = UDim2.fromOffset(118, 22),
		TextSize = 12,
	}, { Kit.corner(7) })
	text(
		f,
		Format.money(job.payment + job.bonus),
		WIDTH - 122,
		7,
		110,
		22,
		{ TextXAlignment = Enum.TextXAlignment.Right, Font = Kit.Black, TextColor3 = C.accent }
	)
	local twist = job.modifier and DeliveryConfig.Modifiers[job.modifier]
	if twist then
		Kit.new("TextLabel", {
			Parent = f,
			BackgroundTransparency = 0,
			BackgroundColor3 = twist.color,
			Text = `{twist.icon} {twist.name}`,
			Position = UDim2.fromOffset(WIDTH - 132, 38),
			Size = UDim2.fromOffset(120, 20),
			TextSize = 11,
		}, { Kit.corner(7) })
		Kit.stroke(twist.color, 1.5, 0.2).Parent = f
	end
	text(f, job.item, 12, 39, if twist then WIDTH - 152 else WIDTH - 24, 15)
	text(f, `<font color="#4A9EF0">●</font> {from.name}`, 12, 60, WIDTH - 24, 12, { Font = Kit.Medium, TextColor3 = C.muted, RichText = true })
	text(f, `<font color="#19C37D">●</font> {to}`, 12, 77, WIDTH - 24, 12, { Font = Kit.Medium, TextColor3 = C.muted, RichText = true })
	if onAccept then
		text(f, `{Format.distance(job.distance)}  ·  {Format.time(job.timeLimit)}`, 12, 99, 156, 12, {})
		local most = math.floor(job.payment * (DeliveryConfig.Types[job.type].tip or DeliveryConfig.PaceBonus) / 5) * 5
		text(f, `{stars(job.difficulty)}  <font color="#F79632">🔥 +{Format.money(most)}</font>`, 12, 118, 156, 12, { TextColor3 = C.amber, RichText = true })
		Kit.button({ Parent = f, Text = "Accept", Position = UDim2.fromOffset(WIDTH - 126, 102), Size = UDim2.fromOffset(114, 36), TextSize = 15 }, onAccept)
	end
	return f
end

function Pages.Jobs(container: Frame, phone: any)
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 9)
	local refresh: TextButton? = nil
	local refreshAt = 0
	local shiftButton: TextButton? = nil
	local function render()
		Kit.clear(list)
		refresh, shiftButton = nil, nil
		local delivery, offers, event = Store.get("Delivery"), Store.get("Offers"), Store.get("TownEvent")
		if event then
			local f = card(list, 44, 0)
			f.BackgroundColor3 = Color3.fromRGB(66, 52, 22)
			text(f, `{event.icon} {event.title}`, 12, 5, WIDTH - 24, 13, { TextColor3 = C.amber })
			text(f, event.body, 12, 22, WIDTH - 24, 12, { Font = Kit.Medium })
		end
		if delivery then
			header(list, "Current delivery", 1)
			jobCard(list, delivery.job, 2)
			local confirm = false
			local button: TextButton
			button = Kit.button({
				Parent = list,
				LayoutOrder = 3,
				Text = "Cancel delivery",
				Size = UDim2.fromOffset(WIDTH, 38),
				BackgroundColor3 = C.raised,
				TextColor3 = C.red,
			}, function()
				if confirm then
					act("CancelJob")
				else
					confirm = true
					button.Text = "Tap again to cancel (ends your streak)"
				end
			end)
			return
		end
		local shift = Store.get("Shift")
		if shift and not shift.active and Store.get("Profile").level >= RewardConfig.Shift.MinLevel then
			local S = RewardConfig.Shift
			local f = card(list, 96, 8)
			text(f, "⏱️ Rush Shift", 12, 9, 170, 15)
			text(f, `Best: {shift.best} drops`, WIDTH - 122, 11, 110, 12, { TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right })
			local goals = {}
			for i, medal in S.Medals do
				goals[i] = `{medal.icon} {medal.drops}: {Format.money(shift.medals[i])}`
			end
			text(f, `{S.Duration // 60} minutes, on-time drops only`, 12, 29, WIDTH - 24, 12, { Font = Kit.Medium, TextColor3 = C.muted })
			text(f, table.concat(goals, "   "), 12, 47, WIDTH - 24, 12)
			shiftButton = Kit.button({
				Parent = f,
				Text = "Start the clock",
				Position = UDim2.fromOffset(12, 66),
				Size = UDim2.fromOffset(WIDTH - 24, 24),
				TextSize = 13,
				BackgroundColor3 = C.amber,
			}, function()
				act("StartShift")
			end)
		end
		local sprint, profile = Store.get("Sprint"), Store.get("Profile")
		if sprint and profile.level >= SprintConfig.MinLevel then
			local f = card(list, 96, 7)
			local top = VehicleConfig.ById[profile.equipped].topSpeed
			local goals = {}
			for i, medal in SprintConfig.Medals do
				goals[i] = `{medal.icon} {Format.time(SprintConfig.goal(sprint.week, i, top))}`
					.. (if sprint.medal >= i then " ✓" else ` {Format.money(sprint.cash[i])}`)
			end
			text(f, "🏁 City Sprint", 12, 9, 150, 15)
			text(
				f,
				if sprint.best > 0 then string.format("Best: %.2fs", sprint.best) else "Not raced yet",
				WIDTH - 122,
				11,
				110,
				12,
				{ TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right }
			)
			text(f, "New route every week. Medals pay once", 12, 29, WIDTH - 24, 12, { Font = Kit.Medium, TextColor3 = C.muted })
			text(f, table.concat(goals, "  "), 12, 47, WIDTH - 24, 11)
			Kit.button({
				Parent = f,
				Text = if sprint.active then "Stop racing" else "Race",
				Position = UDim2.fromOffset(12, 66),
				Size = UDim2.fromOffset(WIDTH - 24, 24),
				TextSize = 13,
				BackgroundColor3 = if sprint.active then C.raised else C.blue,
			}, function()
				local starting = not sprint.active
				if act("Sprint") and starting then
					phone.close()
				end
			end)
		end
		header(list, "Available now", 1)
		for i, job in offers and offers.jobs or {} do
			jobCard(list, job, i + 1, function()
				if act("AcceptJob", job.id) then
					phone.close()
				end
			end)
		end
		refreshAt = if offers then offers.refreshAt else 0
		refresh = Kit.button(
			{ Parent = list, LayoutOrder = 9, Text = "Refresh jobs", Size = UDim2.fromOffset(WIDTH, 36), BackgroundColor3 = C.raised },
			function()
				act("RefreshJobs")
			end
		)
	end
	-- cards here depend on level and car, but not on every change of cash
	local seen = ""
	Store.on("Profile", function(profile)
		local driver = `{profile.level} {profile.equipped}`
		if driver ~= seen then
			seen = driver
			Store.set("Driver", driver)
		end
	end)
	live(container, { "Offers", "Delivery", "TownEvent", "Shift", "Sprint", "Driver" }, render)
	RunService.Heartbeat:Connect(function()
		if refresh and container.Visible then
			local wait = refreshAt - Workspace:GetServerTimeNow()
			refresh.Text = if wait > 0 then `New jobs in {math.ceil(wait)}s` else "Refresh jobs"
		end
		if shiftButton and container.Visible then
			local wait = Store.get("Shift").readyAt - Workspace:GetServerTimeNow()
			shiftButton.Text = if wait > 0 then `Next shift in {Format.time(wait)}` else "Start the clock"
		end
	end)
end

-- Garage ------------------------------------------------------------------------------------------
function Pages.Garage(container: Frame, phone: any)
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 9)
	local selected: string? = nil
	local render: () -> ()

	local function detail(p: any, id: string)
		local stats = VehicleConfig.ById[id]
		Kit.button(
			{ Parent = list, LayoutOrder = 1, Text = "‹  All vehicles", Size = UDim2.fromOffset(130, 30), BackgroundColor3 = C.raised, TextSize = 13 },
			function()
				selected = nil
				render()
			end
		)
		local f = card(list, 176, 2)
		Preview.create(f, id, p.paints[id], { Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(WIDTH - 16, 124) })
		text(f, stats.name, 14, 130, 170, 17)
		text(f, stats.tagline, 14, 151, 260, 12, { Font = Kit.Medium, TextColor3 = C.muted })
		header(list, "Upgrades", 3)
		for i, part in VehicleStats.UpgradeOrder do
			local info = VehicleStats.Upgrades[part]
			local level = p.upgrades[id] and p.upgrades[id][part] or 0
			local u = card(list, 62, 3 + i)
			text(u, `{info.icon} {info.name}`, 12, 8, 150, 14)
			text(u, info.text, 12, 26, 172, 11, { Font = Kit.Medium, TextColor3 = C.muted })
			for k = 1, VehicleStats.MaxUpgrade do
				Kit.new("Frame", {
					Parent = u,
					Position = UDim2.fromOffset(12 + (k - 1) * 30, 49),
					Size = UDim2.fromOffset(26, 4),
					BackgroundColor3 = if k <= level then C.accent else C.line,
				}, { Kit.corner(2) })
			end
			local maxed = level >= VehicleStats.MaxUpgrade
			local cost = if maxed then 0 else VehicleStats.upgradeCost(id, level + 1)
			Kit.button({
				Parent = u,
				Text = if maxed then "Max" else Format.money(cost),
				Position = UDim2.fromOffset(WIDTH - 98, 14),
				Size = UDim2.fromOffset(86, 34),
				TextSize = 14,
				BackgroundColor3 = if not maxed and p.cash >= cost then C.accent else C.raised,
			}, function()
				if not maxed then
					act("BuyUpgrade", id, part)
				end
			end)
		end
		header(list, `Respray  ·  {Format.money(GameConfig.ResprayCost)}`, 20)
		-- "reach tier 2 of On a roll" for anything still locked
		local function locked(item: any): boolean
			if CosmeticConfig.unlocked(item, p.milestones) then
				return false
			end
			local milestone = MilestoneConfig.ById[item.milestone[1]]
			Toasts.notice(`🔒 {item.name}`, `{milestone.name}: ` .. milestone.text:format(Format.commas(milestone.tiers[item.milestone[2]].goal)), "warn")
			return true
		end
		local rows = math.ceil(#PaintConfig / 6)
		local paints = card(list, 18 + rows * 43, 21)
		for i, paint in PaintConfig do
			local swatch = Kit.new("TextButton", {
				Parent = paints,
				BackgroundColor3 = paint.color,
				Position = UDim2.fromOffset(13 + (i - 1) % 6 * 46, 12 + (i - 1) // 6 * 43),
				Size = UDim2.fromOffset(38, 36),
			}, { Kit.corner(10), Kit.stroke(if p.paints[id] == i then C.text else C.line, if p.paints[id] == i then 3 else 1) }) :: TextButton
			swatch.Text = if CosmeticConfig.unlocked(paint, p.milestones) then "" else "🔒"
			swatch.Activated:Connect(function()
				if not locked(paint) then
					act("Respray", id, i)
				end
			end)
		end
		header(list, "Underglow  ·  free with milestones", 22)
		local glows = card(list, 58, 23)
		local worn = p.glows[id] or 0
		for i = 0, #CosmeticConfig.Glows do
			local glow = CosmeticConfig.Glows[i]
			local swatch = Kit.new("TextButton", {
				Parent = glows,
				BackgroundColor3 = if glow then glow.color else C.raised,
				Position = UDim2.fromOffset(13 + i * 39, 11),
				Size = UDim2.fromOffset(33, 36),
				TextSize = 13,
				Text = if not glow then "Off" elseif CosmeticConfig.unlocked(glow, p.milestones) then "" else "🔒",
			}, { Kit.corner(17), Kit.stroke(if worn == i then C.text else C.line, if worn == i then 3 else 1) }) :: TextButton
			swatch.Activated:Connect(function()
				if not glow or not locked(glow) then
					act("SetGlow", id, i)
				end
			end)
		end
	end

	render = function()
		local p = Store.get("Profile")
		if not p then
			return
		end
		local scrollTo = list.CanvasPosition
		Kit.clear(list)
		if selected and p.owned[selected] then
			detail(p, selected)
			list.CanvasPosition = scrollTo
			return
		end
		header(list, "Your vehicles are delivered to the nearest kerb", 0)
		for i, stats in VehicleConfig.List do
			if p.owned[stats.id] then
				local f = card(list, 92, i)
				Preview.create(f, stats.id, p.paints[stats.id], { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(118, 84) })
				text(f, stats.name, 126, 9, 160, 16)
				text(
					f,
					if p.equipped == stats.id then "In use" else stats.tagline,
					126,
					29,
					160,
					11,
					{ Font = Kit.Medium, TextColor3 = if p.equipped == stats.id then C.accent else C.muted }
				)
				Kit.button({ Parent = f, Text = "Drive", Position = UDim2.fromOffset(126, 50), Size = UDim2.fromOffset(74, 32), TextSize = 14 }, function()
					if act("SpawnVehicle", stats.id) then
						phone.close()
					end
				end)
				Kit.button({
					Parent = f,
					Text = "Tune",
					Position = UDim2.fromOffset(208, 50),
					Size = UDim2.fromOffset(74, 32),
					TextSize = 14,
					BackgroundColor3 = C.raised,
				}, function()
					selected = stats.id
					render()
				end)
			end
		end
		local go = card(list, 78, 99)
		text(go, "Want something faster?", 14, 10, 260, 14)
		Kit.button({
			Parent = go,
			Text = "Guide me to Rush Motors",
			Position = UDim2.fromOffset(12, 35),
			Size = UDim2.fromOffset(WIDTH - 24, 32),
			BackgroundColor3 = C.amber,
			TextSize = 14,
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
		local small =
			{ Font = Kit.Medium, TextColor3 = C.muted, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top }
		local rate, full = DepotConfig.rate(d.couriers), d.couriers >= DepotConfig.MaxCouriers

		local top = card(list, 132, 1)
		text(top, "In the safe", 14, 10, 200, 13, { TextColor3 = C.muted })
		safe = text(top, Format.money(banked()), 14, 28, 260, 30, { Font = Kit.Black, TextColor3 = C.accent })
		text(
			top,
			if d.couriers > 0 then `Holds up to {Format.money(DepotConfig.cap(d.couriers))}` else "Hire a courier to start earning",
			14,
			64,
			260,
			12,
			{ Font = Kit.Medium, TextColor3 = C.muted }
		)
		Kit.button({
			Parent = top,
			Text = "Collect",
			Position = UDim2.fromOffset(12, 88),
			Size = UDim2.fromOffset(WIDTH - 24, 34),
			BackgroundColor3 = if d.couriers > 0 then C.accent else C.raised,
		}, function()
			act("CollectDepot")
		end)

		local crew = card(list, 142, 2)
		text(crew, `Couriers  {d.couriers} / {DepotConfig.MaxCouriers}`, 14, 10, 180, 15)
		text(crew, `{Format.money(rate)} / min`, WIDTH - 114, 11, 100, 13, { TextColor3 = C.accent, TextXAlignment = Enum.TextXAlignment.Right })
		for i = 1, DepotConfig.MaxCouriers do
			Kit.new("TextLabel", {
				Parent = crew,
				Text = if i <= d.couriers then "🛵" else "",
				TextSize = 14,
				BackgroundTransparency = 0,
				BackgroundColor3 = C.raised,
				Position = UDim2.fromOffset(14 + (i - 1) % 10 * 27, 40),
				Size = UDim2.fromOffset(24, 30),
			}, { Kit.corner(7) })
		end
		local cost = DepotConfig.cost(d.couriers)
		local locked = p.level < DepotConfig.MinLevel
		Kit.button({
			Parent = crew,
			Position = UDim2.fromOffset(12, 92),
			Size = UDim2.fromOffset(WIDTH - 24, 36),
			TextSize = 14,
			Text = if full then "Depot full" elseif locked then `Opens at level {DepotConfig.MinLevel}` else `Hire a courier  {Format.money(cost)}`,
			BackgroundColor3 = if full or locked or p.cash < cost then C.raised else C.accent,
		}, function()
			if not full and not locked and act("HireCourier") then
				Audio.play("Purchase")
			end
		end)

		local info = card(list, 62, 3)
		small.Size = UDim2.fromOffset(WIDTH - 28, 44)
		text(
			info,
			`Couriers earn while you play. They also work for up to {DepotConfig.OfflineHours} hours after you leave, at a quarter of the pace.`,
			14,
			10,
			WIDTH - 28,
			12,
			small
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

-- Rewards -----------------------------------------------------------------------------------------
function Pages.Rewards(container: Frame)
	local list = Kit.scroller({ Parent = container, Size = UDim2.fromScale(1, 1) }, 9)
	live(container, { "Rewards", "Milestones" }, function()
		local r = Store.get("Rewards")
		if not r then
			return
		end
		local scrollTo = list.CanvasPosition
		Kit.clear(list)
		header(list, "Daily reward", 1)
		local d = card(list, 146, 2)
		for i, reward in r.daily do
			local current = i == r.dailySlot
			local x, y = 10 + (i - 1) % 4 * 70, 10 + (i - 1) // 4 * 44
			Kit.new("TextLabel", {
				Parent = d,
				BackgroundTransparency = 0,
				BackgroundColor3 = if current and r.dailyClaimable then C.accentDark else C.raised,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(if i == 7 then 66 else 64, 38),
				TextSize = 11,
				TextTransparency = if reward.claimed then 0.5 else 0,
				Text = `Day {i}\n` .. (if reward.claimed then "✓" else rewardText(reward.cash, reward.boost)),
			}, { Kit.corner(8), Kit.stroke(if current then C.accent else C.line, if current then 2 else 1) })
		end
		Kit.button({
			Parent = d,
			Text = if r.dailyClaimable then "Claim today's reward" else "Come back tomorrow",
			Position = UDim2.fromOffset(10, 101),
			Size = UDim2.fromOffset(WIDTH - 20, 35),
			BackgroundColor3 = if r.dailyClaimable then C.accent else C.raised,
		}, function()
			act("ClaimDaily")
		end)

		header(list, "Quests", 3)
		for i, quest in r.quests do
			local done = quest.progress >= quest.goal
			local q = card(list, 66, 3 + i)
			text(q, (if quest.weekly then "Weekly: " else "") .. quest.text, 12, 8, WIDTH - 24, 13)
			local _, fill = Kit.bar({ Parent = q, Position = UDim2.fromOffset(12, 32), Size = UDim2.fromOffset(166, 7) }, C.accent)
			fill.Size = UDim2.fromScale(quest.progress / quest.goal, 1)
			text(
				q,
				`{Format.commas(quest.progress)} / {Format.commas(quest.goal)}  ·  +{quest.xp} XP`,
				12,
				43,
				170,
				11,
				{ Font = Kit.Medium, TextColor3 = C.muted }
			)
			Kit.button({
				Parent = q,
				Text = if quest.claimed then "Claimed" else Format.money(quest.cash),
				Position = UDim2.fromOffset(WIDTH - 98, 28),
				Size = UDim2.fromOffset(86, 30),
				TextSize = 13,
				BackgroundColor3 = if done and not quest.claimed then C.accent else C.raised,
				TextTransparency = if quest.claimed then 0.5 else 0,
			}, function()
				if done and not quest.claimed then
					act("ClaimQuest", quest.index)
				end
			end)
		end

		header(list, "Milestones", 10)
		for i, m in Store.get("Milestones") or {} do
			local def = MilestoneConfig.ById[m.id]
			local tier = def.tiers[m.claimed + 1]
			local goal = (tier or def.tiers[#def.tiers]).goal
			local ready = tier ~= nil and m.value >= goal
			local f = card(list, 66, 10 + (if ready then 0 else i))
			text(f, `{def.icon} {def.name}  {m.claimed}/{#def.tiers}`, 12, 7, WIDTH - 24, 13)
			text(f, if tier then def.text:format(Format.commas(goal)) else "Complete", 12, 25, 172, 11, { Font = Kit.Medium, TextColor3 = C.muted })
			local _, fill = Kit.bar({ Parent = f, Position = UDim2.fromOffset(12, 48), Size = UDim2.fromOffset(166, 7) }, C.amber)
			fill.Size = UDim2.fromScale(math.clamp(m.value / goal, 0, 1), 1)
			Kit.button({
				Parent = f,
				Text = if tier then Format.money(tier.cash) else "✓",
				Position = UDim2.fromOffset(WIDTH - 98, 26),
				Size = UDim2.fromOffset(86, 30),
				TextSize = 13,
				BackgroundColor3 = if ready then C.accent else C.raised,
			}, function()
				if ready and act("ClaimMilestone", m.id) then
					Audio.play("Purchase")
					for _, set in { PaintConfig :: any, CosmeticConfig.Glows :: any } do
						for _, item in set do
							if item.milestone and item.milestone[1] == m.id and item.milestone[2] == m.claimed + 1 then
								Toasts.notice(`🎨 {item.name} unlocked`, "Fit it from Garage, Tune", "good")
							end
						end
					end
				end
			end)
		end

		header(list, "Playtime today", 20)
		for i, m in r.playtime do
			local ready = r.playSeconds >= m.minutes * 60
			local f = card(list, 42, 20 + i)
			text(f, `{m.minutes} min`, 12, 11, 70, 14)
			text(f, rewardText(m.cash, m.boost), 82, 12, 110, 13, { TextColor3 = C.muted })
			Kit.button({
				Parent = f,
				Text = if m.claimed then "✓" elseif ready then "Claim" else "Locked",
				Position = UDim2.fromOffset(WIDTH - 98, 6),
				Size = UDim2.fromOffset(86, 30),
				TextSize = 13,
				BackgroundColor3 = if ready and not m.claimed then C.accent else C.raised,
			}, function()
				if ready and not m.claimed then
					act("ClaimPlaytime", i)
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
		header(list, "Optional extras. Never needed to progress", 0)
		local count = 0
		for _, group in { MonetizationConfig.Passes, MonetizationConfig.Products } do
			for _, item in group do
				if item.id > 0 and item.key ~= "StreakSaver" then
					count += 1
					local owned = p.passes[item.key] == true
					local f = card(list, 68, count)
					Kit.new("TextLabel", { Parent = f, Text = item.icon, Position = UDim2.fromOffset(6, 12), Size = UDim2.fromOffset(44, 44), TextSize = 28 })
					text(f, item.name, 54, 10, 140, 14)
					text(f, item.text, 54, 28, 140, 11, {
						Font = Kit.Medium,
						TextColor3 = C.muted,
						TextWrapped = true,
						TextTruncate = Enum.TextTruncate.None,
						Size = UDim2.fromOffset(142, 34),
						TextYAlignment = Enum.TextYAlignment.Top,
					})
					Kit.button({
						Parent = f,
						Text = if owned then "Owned" else Purchases.price(item),
						Position = UDim2.fromOffset(WIDTH - 96, 17),
						Size = UDim2.fromOffset(84, 34),
						TextSize = 13,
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
			local f = card(list, 70, 1)
			text(f, "The shop opens soon", 14, 14, 260, 15)
			text(f, "Nothing for sale yet. Go and earn it!", 14, 36, 260, 12, { Font = Kit.Medium, TextColor3 = C.muted })
		end
	end
	live(container, { "Profile" }, render)
end

return Pages
