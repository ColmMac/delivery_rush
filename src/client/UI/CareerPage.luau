--!strict
-- Phone tab for long-term progress: next goal and rank, badges, regular customers, and the weekly table.
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CareerConfig = require(Shared.CareerConfig)
local Format = require(Shared.Format)
local Goals = require(Shared.Goals)
local RoadNetwork = require(Shared.RoadNetwork)
local VehicleConfig = require(Shared.VehicleConfig)

local Audio = require(script.Parent.Parent.Audio)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local PageKit = require(script.Parent.PageKit)
local C = Kit.Color
local WIDTH = PageKit.WIDTH
local text, card, header, act = PageKit.text, PageKit.card, PageKit.header, PageKit.act

local SMALL = { Font = Kit.Medium, TextColor3 = C.muted }

local function progress(parent: Instance, y: number, share: number, color: Color3, width: number?)
	local _, fill = Kit.bar({ Parent = parent, Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(width or WIDTH - 24, 7) }, color)
	fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
end

local views: { [string]: (ScrollingFrame, any, any, any) -> () } = {}

function views.Goals(list, p, career, phone)
	local goal = Goals.next(p)
	header(list, "Next goal", 1)
	local g = card(list, if goal.ready then 104 else 66, 2)
	text(g, `{goal.icon} {goal.text}`, 12, 10, WIDTH - 130, 16)
	text(
		g,
		if goal.money then `{Format.money(goal.have)} / {Format.money(goal.need)}` else `{goal.have} / {goal.need}`,
		WIDTH - 132,
		12,
		120,
		12,
		{ Font = Kit.Medium, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right }
	)
	progress(g, 42, goal.have / goal.need, C.amber)
	if goal.ready then
		Kit.button(
			{
				Parent = g,
				Name = "GoBuy",
				Text = "Guide me to Rush Motors",
				Position = UDim2.fromOffset(12, 60),
				Size = UDim2.fromOffset(WIDTH - 24, 34),
				BackgroundColor3 = C.amber,
				TextSize = 14,
			},
			function()
				Navigator.toDealership()
				phone.close()
			end
		)
	end

	local rank, following = CareerConfig.rank(p.level)
	header(list, "Rank", 3)
	local r = card(list, 92, 4)
	Kit.new("TextLabel", { Parent = r, Text = rank.icon, TextSize = 32, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(46, 46) })
	text(r, rank.name, 64, 11, 210, 19, { Font = Kit.Black })
	text(r, `Level {p.level}` .. (if following then `  ·  {following.name} at level {following.level}` else ""), 64, 35, 220, 12, SMALL)
	progress(r, 66, p.xpInto / p.xpNeeded, C.accent)
	text(r, `{Format.commas(p.xpInto)} / {Format.commas(p.xpNeeded)} XP`, 12, 74, 200, 10, SMALL)

	header(list, "Car mastery  ·  each star pays 2% more", 5)
	for i, stats in VehicleConfig.List do
		if p.owned[stats.id] then
			local count = career.mastery[stats.id] or 0
			local stars, need = CareerConfig.steps(CareerConfig.Mastery.Stars, count)
			local f = card(list, 52, 5 + i)
			text(f, stats.name, 12, 9, 150, 14)
			text(
				f,
				string.rep("★", stars) .. string.rep("☆", #CareerConfig.Mastery.Stars - stars),
				WIDTH - 112,
				8,
				100,
				15,
				{ TextColor3 = C.amber, TextXAlignment = Enum.TextXAlignment.Right }
			)
			progress(f, 34, if need then count / need else 1, C.amber, 180)
			text(
				f,
				if need then `{count} / {need}` else "Mastered",
				WIDTH - 92,
				30,
				80,
				11,
				{ Font = Kit.Medium, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right }
			)
		end
	end
end

function views.Badges(list, _, career)
	local earned = 0
	for _, tier in career.badges do
		earned += tier
	end
	header(list, `{earned} of {#CareerConfig.Badges * 3} earned  ·  tap one to wear it as your title`, 1)
	for i, badge in CareerConfig.Badges do
		local tier = career.badges[badge.id] or 0
		local have = math.floor(career.stats[badge.stat] or 0)
		local _, need = CareerConfig.steps(badge.goals, have)
		local worn = career.title == badge.id
		local f = Kit.new(
			"TextButton",
			{ Name = badge.id, Parent = list, LayoutOrder = i + 1, Text = "", Size = UDim2.fromOffset(WIDTH, 62), BackgroundColor3 = C.card },
			{
				Kit.corner(14),
				Kit.stroke(if worn then C.accent else C.line, if worn then 2 else 1),
			}
		) :: TextButton
		Kit.new("TextLabel", {
			Parent = f,
			Text = badge.icon,
			TextSize = 23,
			TextTransparency = if tier > 0 then 0 else 0.55,
			BackgroundTransparency = 0,
			BackgroundColor3 = if tier > 0 then CareerConfig.TierColors[tier] else C.raised,
			Position = UDim2.fromOffset(10, 10),
			Size = UDim2.fromOffset(42, 42),
		}, { Kit.corner(21) })
		text(f, badge.name, 62, 7, 150, 14)
		text(f, badge.text, 62, 24, 222, 11, SMALL)
		local _, fill = Kit.bar(
			{ Parent = f, Position = UDim2.fromOffset(62, 45), Size = UDim2.fromOffset(130, 6) },
			if tier > 0 then CareerConfig.TierColors[math.min(3, tier + 1)] else CareerConfig.TierColors[1]
		)
		fill.Size = UDim2.fromScale(if need then have / need else 1, 1)
		text(
			f,
			if need then `{Format.commas(have)} / {Format.commas(need)}` else "Complete",
			198,
			39,
			88,
			11,
			{ Font = Kit.Medium, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right }
		)
		text(
			f,
			if worn then "Wearing" elseif tier > 0 then CareerConfig.TierNames[tier] else "",
			206,
			8,
			80,
			11,
			{ TextColor3 = if worn then C.accent else C.amber, TextXAlignment = Enum.TextXAlignment.Right }
		)
		f.Activated:Connect(function()
			Audio.play("Click")
			act("SetTitle", if worn then "" else badge.id)
		end)
	end
end

function views.Regulars(list, _, career)
	header(list, "Collect from a place often and they tip you more", 1)
	local rows = {}
	for id, count in career.regulars do
		local place = RoadNetwork.LocationById[id]
		if place then
			table.insert(rows, { name = place.name, count = count })
		end
	end
	table.sort(rows, function(a, b)
		return if a.count == b.count then a.name < b.name else a.count > b.count
	end)
	if #rows == 0 then
		header(list, "Nobody knows you yet. Go and make some friends!", 2)
	end
	for i, row in rows do
		if i > 40 then
			break
		end
		local hearts, need = CareerConfig.steps(CareerConfig.Regulars.Hearts, row.count)
		local f = card(list, 46, i + 1)
		text(f, row.name, 12, 6, 170, 14)
		text(
			f,
			string.rep("♥", hearts) .. string.rep("♡", #CareerConfig.Regulars.Hearts - hearts),
			WIDTH - 104,
			6,
			92,
			15,
			{ TextColor3 = C.red, TextXAlignment = Enum.TextXAlignment.Right }
		)
		text(
			f,
			`+{math.floor(hearts * CareerConfig.Regulars.Pay * 100 + 0.5)}% from here`
				.. (if need then `  ·  {need - row.count} more to the next heart` else "  ·  best friends"),
			12,
			25,
			270,
			11,
			SMALL
		)
	end
end

function views.Weekly(list, p)
	local board, friends = Store.get("Board"), Store.get("Friends")
	local f = card(list, 78, 1)
	local together = friends and #friends.names > 0
	text(
		f,
		if together then `👥 With {friends.names[1]}` .. (if #friends.names > 1 then ` and {#friends.names - 1} more` else "") else "👥 Play with a friend",
		12,
		9,
		WIDTH - 24,
		14
	)
	text(f, if together then "+10% pay for both of you, right now" else "You both earn 10% more", 12, 27, WIDTH - 24, 11, SMALL)
	Kit.button(
		{
			Parent = f,
			Name = "Invite",
			Text = "Invite friends",
			Position = UDim2.fromOffset(12, 45),
			Size = UDim2.fromOffset(WIDTH - 24, 26),
			TextSize = 13,
			BackgroundColor3 = C.raised,
		},
		function()
			pcall(function()
				if SocialService:CanSendGameInviteAsync(Players.LocalPlayer) then
					SocialService:PromptGameInvite(Players.LocalPlayer)
				end
			end)
		end
	)
	if not board then
		return
	end
	local left = math.max(0, board.endsAt - Workspace:GetServerTimeNow())
	header(list, `Top drivers this week  ·  {if left > 86400 then `{math.floor(left / 86400)} days` else `{math.ceil(left / 3600)} hours`} left`, 2)
	local listed = false
	local function row(place: string, name: string, cash: number, mine: boolean, order: number)
		local r = card(list, 34, order)
		if mine then
			r.BackgroundColor3 = C.accentDark
		end
		text(r, place, 10, 8, 34, 14, { TextColor3 = C.amber })
		text(r, name, 46, 8, 140, 14)
		text(r, Format.money(cash), WIDTH - 112, 8, 100, 14, { TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.accent })
	end
	for i, entry in board.rows do
		local mine = entry.id == board.me
		listed = listed or mine
		row(({ "🥇", "🥈", "🥉" })[i] or tostring(i), entry.name, entry.cash, mine, 2 + i)
	end
	if not listed then
		row("–", "You", board.mine, true, 60)
	end
	if #board.rows == 0 then
		header(list, "Be the first on the table this week", 59)
	end
	local _ = p
end

return function(container: Frame, phone: any)
	local current = "Goals"
	local tabs: { [string]: TextButton } = {}
	local bar = Kit.new("Frame", { Name = "Views", Parent = container, BackgroundTransparency = 1, Size = UDim2.fromOffset(WIDTH, 30) })
	local list = Kit.scroller({ Parent = container, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 1, -38) }, 9)
	local function render()
		local p, career = Store.get("Profile"), Store.get("Career")
		if not p or not career then
			return
		end
		local scrollTo = list.CanvasPosition
		Kit.clear(list)
		for name, tab in tabs do
			tab.BackgroundColor3 = if name == current then C.accent else C.raised
			tab.TextColor3 = if name == current then C.ink else C.text
		end
		views[current](list, p, career, phone)
		list.CanvasPosition = scrollTo
	end
	for i, name in { "Goals", "Badges", "Regulars", "Weekly" } do
		tabs[name] = Kit.button(
			{
				Name = name,
				Parent = bar,
				Text = name,
				TextSize = 12,
				Position = UDim2.fromOffset((i - 1) * 75, 0),
				Size = UDim2.fromOffset(71, 30),
				BackgroundColor3 = C.raised,
			},
			function()
				current = name
				list.CanvasPosition = Vector2.zero
				render()
			end
		)
	end
	PageKit.live(container, { "Profile", "Career", "Board", "Friends" }, render)
end
