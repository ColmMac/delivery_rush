--!strict
--[[
	The season pass, opened from the shop or from Goals: the step you are on at the top, then the free track, the paid track
	and the steps under them, side by side. A press on a look tries it on in the garage.
	All prizes can be seen before buying, and the days left are always shown (docs/vault/Design/Shop and fairness.md).
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local MonetizationConfig = require(Shared.MonetizationConfig)
local SeasonConfig = require(Shared.SeasonConfig)
local UnlockConfig = require(Shared.UnlockConfig)

local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local Live = require(script.Parent.Live)
local Looks = require(script.Parent.Looks)
local SeasonLook = require(script.Parent.SeasonLook)
local Shiny = require(script.Parent.Shiny)
local Toasts = require(script.Parent.Toasts)

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local CENTRE = Enum.TextXAlignment.Center
local LEFT, CELL, GAP, TALL = 106, 138, 10, 128 -- the two labels on the left, and one prize
local FREE, PASS, STEPS = 0, TALL + 12, TALL * 2 + 22 -- heights inside the tracks
local GOLD = rgb(255, 206, 20)

local function rewardText(tier: any): string
	return if tier.cash and tier.cash > 0 then Format.money(tier.cash) else `2x cash {tier.boost}m`
end

-- One prize. `state` is "done", "locked" (needs the pass) or nil
local function prize(track: Instance, tier: any, n: number, y: number, paid: boolean, state: string?)
	local unlock = tier.unlock and UnlockConfig.ById[tier.unlock]
	local look = unlock and unlock.kind == "style"
	local f = Kit.new("Frame", {
		Name = `{if paid then "Pass" else "Free"}{n}`,
		Parent = track,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset((n - 1) * (CELL + GAP), y),
		Size = UDim2.fromOffset(CELL, TALL),
	})
	-- the plate starts lower than the picture, so the prize stands on it
	Kit.new("Frame", {
		Name = "Plate",
		Parent = f,
		Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, 0, 1, -26),
		BackgroundColor3 = WHITE,
	}, {
		Kit.corner(8),
		Shiny.blend(
			if state == "done"
				then { rgb(40, 120, 62), rgb(18, 62, 34) }
				elseif paid then { rgb(92, 70, 14), rgb(34, 26, 10) }
				else { rgb(40, 43, 56), rgb(16, 17, 24) }
		),
	})
	Kit.new("Frame", {
		Name = "Edge",
		Parent = f,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundColor3 = if state == "done" then rgb(92, 232, 96) elseif paid then GOLD else WHITE,
		ZIndex = 2,
	}, { Kit.corner(5) })
	Shiny.art(
		f,
		"glow",
		if paid then GOLD else rgb(140, 200, 255),
		0.55,
		{ Position = UDim2.fromOffset(4, -6), Size = UDim2.fromOffset(CELL - 8, 116), ZIndex = 2 }
	)
	if look then
		Looks.picture(f, { unlock }, 2, 0, CELL - 4, 92)
		Looks.tryOn(f, unlock.id, { unlock }, UDim2.fromScale(1, 1), "Season")
	else
		Kit.icon(f, if unlock then "tag" elseif tier.boost > 0 then "rocket" else "cash", CELL / 2 - 47, -2, 94, { ZIndex = 3 })
	end
	Shiny.text(f, if unlock then unlock.name else rewardText(tier), 2, 74, CELL - 4, 18, {
		Size = UDim2.fromOffset(CELL - 4, 40),
		TextWrapped = true,
		TextXAlignment = CENTRE,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		ZIndex = 6,
		Line = 3,
	})
	if state == "done" then
		Kit.icon(f, "check", CELL - 36, 16, 36, { Name = "Done", ZIndex = 7 })
	elseif state == "locked" then
		Kit.icon(f, "@lock", CELL - 28, 30, 22, { Name = "Locked", ZIndex = 7 })
	end
end

return function(container: Frame)
	local lights = {}
	local behind = Kit.new("Frame", {
		Name = "Lights",
		Parent = container,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(-24, -14),
		Size = UDim2.new(1, 38, 1, 28),
		ZIndex = 0,
	})
	for i, at in { { 0.12, 0.7 }, { 0.55, 0.25 }, { 0.84, 0.5 } } do -- soft colours behind everything
		lights[i] = Shiny.art(behind, "glow", WHITE, 0.55, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(at[1], at[2]),
			Size = UDim2.fromScale(0.62, 1.05),
			ScaleType = Enum.ScaleType.Stretch,
			ZIndex = 0,
		})
	end
	local head = Kit.new("Frame", { Name = "Head", Parent = container, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 88) }) :: Frame
	local side = Kit.new(
		"Frame",
		{ Name = "Side", Parent = container, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 90), Size = UDim2.new(0, LEFT, 1, -90) }
	) :: Frame
	local tracks = Kit.new("ScrollingFrame", {
		Name = "Tracks",
		Parent = container,
		Position = UDim2.fromOffset(LEFT, 90),
		Size = UDim2.new(1, -LEFT - 8, 0, STEPS + 38),
		BackgroundTransparency = 1,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = GOLD,
		CanvasSize = UDim2.fromOffset(10 * (CELL + GAP) - GAP, 0),
	}) :: ScrollingFrame

	local function pixels(): number -- real pixels in one of ours
		return tracks.AbsoluteSize.Y / tracks.Size.Y.Offset
	end
	local function turn(by: number)
		local far = math.max(0, tracks.AbsoluteCanvasSize.X - tracks.AbsoluteWindowSize.X)
		local step = (CELL + GAP) * pixels()
		local to = math.clamp((math.round(tracks.CanvasPosition.X / step) + by) * step, 0, far)
		Kit.tween(tracks, 0.4, { CanvasPosition = Vector2.new(to, 0) })
	end

	local function render()
		local season = Store.get("Season")
		if not season or not Store.get("Profile") then
			return
		end
		local theme, look = SeasonConfig.theme(season.id), SeasonLook.of(season.id)
		local item = MonetizationConfig.ByKey.SeasonPass
		local both = season.pass or Purchases.passShown()
		for i, light in lights do
			(light :: ImageLabel).ImageColor3 = look.lights[i]
		end
		Looks.keep("Season")
		Kit.clear(head)
		Kit.clear(side)
		Kit.clear(tracks)

		-- the step you are on and what the next one takes
		local steps = #season.tiers
		local from = if season.tier > 0 then season.tiers[season.tier].points else 0
		local next = season.tiers[season.tier + 1]
		local wide = if both then 520 else 840
		local box = Kit.new(
			"Frame",
			{ Name = "Step", Parent = head, Size = UDim2.fromOffset(wide, 80), BackgroundColor3 = rgb(12, 13, 20), BackgroundTransparency = 0.25 },
			{ Kit.corner(8) }
		)
		Shiny.text(box, tostring(season.tier), 0, 2, 92, 44, { TextXAlignment = CENTRE, Line = 4 })
		Shiny.text(box, "Step", 0, 48, 92, 21, { TextXAlignment = CENTRE, TextColor3 = rgb(206, 212, 230) })
		Kit.new(
			"Frame",
			{ Name = "Bubble", Parent = box, Position = UDim2.fromOffset(98, 7), Size = UDim2.fromOffset(wide - 110, 30), BackgroundColor3 = WHITE, ZIndex = 2 },
			{ Kit.corner(7) }
		)
		local P = SeasonConfig.Points
		Shiny.text(
			box,
			if next
				then `{next.points - season.points} more points: daily goal {P.quest}, shift {P.shift}, weekly {P.weekly}, delivery {P.delivery}`
				else "Every step done. A new season starts soon!",
			104,
			10,
			wide - 122,
			17,
			{ Name = "Hint", TextColor3 = rgb(20, 20, 28), Line = 0, TextXAlignment = CENTRE, TextTruncate = Enum.TextTruncate.AtEnd }
		)
		local bar = Kit.new("Frame", {
			Name = "Bar",
			Parent = box,
			Position = UDim2.fromOffset(98, 46),
			Size = UDim2.fromOffset(wide - 110, 24),
			BackgroundColor3 = rgb(52, 56, 74),
			ZIndex = 2,
		}, { Kit.corner(12), Kit.stroke(Shiny.Black, 3) })
		local share = if next then math.clamp((season.points - from) / (next.points - from), 0, 1) else 1
		if share > 0 then
			Kit.new(
				"Frame",
				{ Name = "Fill", Parent = bar, Size = UDim2.fromScale(math.max(share, 0.06), 1), BackgroundColor3 = WHITE, ZIndex = 3 },
				{ Kit.corner(12), Shiny.blend(Shiny.Gold) }
			)
		end
		Shiny.text(bar, if next then `{season.points} / {next.points}` else `{season.points}`, 14, 0, 200, 17, { ZIndex = 5 })
		Shiny.text(
			bar,
			if next then `Step {season.tier + 1}` else "Finished",
			wide - 224,
			0,
			100,
			17,
			{ ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Right }
		)

		if both then
			local set = {}
			for _, id in { theme.pass.wrap, theme.pass.topper, theme.pass.tint, theme.pass.glow } do
				table.insert(set, UnlockConfig.ById[id])
			end
			Shiny.button(
				{ Name = "TryPass", Parent = head, Position = UDim2.fromOffset(532, 28), Size = UDim2.fromOffset(120, 52) },
				"Try the set",
				Shiny.Blue,
				20,
				function()
					Looks.wear(set, "Season")
				end
			)
			local buy = { Name = "BuyPass", Parent = head, Position = UDim2.fromOffset(662, 28), Size = UDim2.fromOffset(180, 52) }
			if season.pass then
				Shiny.button(buy, "Pass active", Shiny.Grey, 22, function() end, "@check")
			else
				Shiny.button(buy, `Pass  {Shiny.Robux} {Format.commas(Purchases.robux(item))}`, Shiny.Gold, 26, function()
					if item.id <= 0 then
						Toasts.notice("Not on sale yet", nil, "warn")
					else
						Purchases.buy(item)
					end
				end)
			end
			Shiny.text(
				head,
				`{season.daysLeft} day{if season.daysLeft == 1 then "" else "s"} left` .. (if season.double then "  -  double points!" else ""),
				532,
				0,
				310,
				19,
				{ Name = "Days", TextXAlignment = CENTRE }
			)
		end
		for i, way in { "<", ">" } do
			Shiny.button(
				{
					Name = if i == 1 then "Earlier" else "Later",
					Parent = head,
					Position = UDim2.fromOffset(852 + (i - 1) * 48, 28),
					Size = UDim2.fromOffset(42, 52),
				},
				way,
				Shiny.Grey,
				30,
				function()
					turn(if i == 1 then -4 else 4)
				end
			)
		end

		-- what each line is
		for i, line in { { "@trophy", "FREE", WHITE }, { "@crown", "PASS", GOLD } } do
			if i == 1 or both then
				local f = Kit.new("Frame", {
					Name = line[2],
					Parent = side,
					Position = UDim2.fromOffset(0, (if i == 1 then FREE else PASS) + 4),
					Size = UDim2.fromOffset(LEFT - 12, TALL - 4),
					BackgroundColor3 = line[3],
				}, { Kit.corner(8) })
				Kit.icon(f, line[1] :: string, (LEFT - 12 - 58) / 2, 18, 58, { ImageColor3 = rgb(16, 16, 22) })
				Shiny.text(f, line[2] :: string, 0, 84, LEFT - 12, 24, { TextXAlignment = CENTRE, TextColor3 = rgb(16, 16, 22), Line = 0 })
			end
		end

		local under = if both then STEPS else PASS
		Kit.new("Frame", {
			Name = "Rail",
			Parent = tracks,
			Position = UDim2.fromOffset(0, under),
			Size = UDim2.fromOffset(steps * (CELL + GAP) - GAP, 28),
			BackgroundColor3 = rgb(12, 13, 20),
			BackgroundTransparency = 0.2,
		}, { Kit.corner(6) })
		for n, tier in season.tiers do
			local reached = n <= season.tier
			prize(tracks, tier, n, FREE, false, if reached then "done" else nil)
			if both then
				prize(tracks, season.paid[n], n, PASS, true, if n <= season.passTier then "done" elseif not season.pass then "locked" else nil)
			end
			local x = (n - 1) * (CELL + GAP)
			Shiny.text(tracks, tostring(n), x, under - 1, CELL, 19, { TextXAlignment = CENTRE, ZIndex = 4, Line = 2 })
			Kit.new("Frame", {
				Name = `Mark{n}`,
				Parent = tracks,
				Position = UDim2.fromOffset(x, under + 22),
				Size = UDim2.fromOffset(CELL, 6),
				BackgroundColor3 = if reached then rgb(92, 240, 60) else rgb(84, 88, 104),
				ZIndex = 3,
			}, { Kit.corner(3) })
		end
		Looks.drop()
	end
	Live(container, { "Profile", "Season" }, render)

	container:GetPropertyChangedSignal("Visible"):Connect(function()
		if container.Visible then -- start at the step you are on, with the one before it still in view
			task.defer(function()
				local season = Store.get("Season")
				if season then
					local far = math.max(0, tracks.AbsoluteCanvasSize.X - tracks.AbsoluteWindowSize.X)
					tracks.CanvasPosition = Vector2.new(math.clamp((season.tier - 1) * (CELL + GAP) * pixels(), 0, far), 0)
				end
			end)
		end
	end)
end
