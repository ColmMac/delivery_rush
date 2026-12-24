--!strict
--[[
	The first tab of the Goals menu: today's three challenges by difficulty and the week's big one in gold. Each row shows
	how far along it is and turns into a Claim button when done. The other tabs are in UI/Pages.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local WIDTH, ROW = 744, 73
local TIERS: { { name: string, color: Color3 } } = {
	{ name = "EASY", color = C.bright },
	{ name = "MEDIUM", color = C.orange },
	{ name = "HARD", color = Color3.fromRGB(240, 84, 84) },
	{ name = "WEEKLY", color = C.amber },
}

local function ask(name: string, ...: any): boolean
	local ok, message = Net.call(name, ...)
	if not ok and message then
		Toasts.notice(tostring(message), nil, "warn")
	end
	return ok
end

local function challenge(parent: Instance, quest: any, y: number)
	local tier = TIERS[quest.tier] or TIERS[1]
	local done = quest.progress >= quest.goal
	local ready = done and not quest.claimed
	local row = Kit.block({
		Name = `Challenge{quest.index}`,
		Parent = parent,
		Position = UDim2.fromOffset(4, y),
		Size = UDim2.fromOffset(WIDTH, ROW),
		BackgroundColor3 = if quest.claimed then C.accentDark else C.card,
	}, { rim = if ready then C.bright elseif quest.weekly then C.amber else nil, cut = 16 })
	Kit.icon(row, quest.icon, 24, 7, 58)
	Kit.badge({ Parent = row, Text = tier.name, Position = UDim2.fromOffset(108, 7), Size = UDim2.fromOffset(88, 18) }, tier.color, 13)
	Kit.label({
		Parent = row,
		Text = quest.text,
		Font = Kit.Black,
		Position = UDim2.fromOffset(108, 25),
		Size = UDim2.fromOffset(436, 25),
		TextSize = 22,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local bar, fill = Kit.bar({ Parent = row, Position = UDim2.fromOffset(108, 51), Size = UDim2.fromOffset(400, 16) }, if done then C.bright else C.orange)
	fill.Size = UDim2.fromScale(math.clamp(quest.progress / quest.goal, 0, 1), 1)
	fill.Visible = quest.progress > 0
	Kit.label({
		Parent = bar,
		Text = `{Format.commas(quest.progress)} / {Format.commas(quest.goal)}`,
		Size = UDim2.fromScale(1, 1),
		TextSize = 14,
		Outline = 1.5,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	Kit.label({
		Parent = row,
		Text = Format.money(quest.cash),
		Font = Kit.Black,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, if quest.claimed or ready then 3 else 9),
		Size = UDim2.fromOffset(200, 34),
		TextSize = 31,
		TextColor3 = if quest.weekly then C.amber else C.cash,
		Outline = 2,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	if ready then
		local button = Kit.button({
			Name = "ClaimGoal",
			Parent = row,
			Text = "Claim",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -18, 0, 35),
			Size = UDim2.fromOffset(150, 32),
			TextSize = 22,
		}, function()
			if ask("ClaimQuest", quest.index) then
				Audio.play("Purchase")
				Kit.burst(parent :: GuiObject)
			end
		end)
		Kit.pop(button, 0.8, 1, 0.4)
	else
		Kit.label({
			Parent = row,
			Text = if quest.claimed then "CLAIMED" else `+{quest.xp} XP`,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -20, 0, 43),
			Size = UDim2.fromOffset(200, 22),
			TextSize = 17,
			TextColor3 = if quest.claimed then C.bright else C.muted,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
	end
end

-- How long until midnight UTC, in the two biggest units
local function countdown(seconds: number): string
	local minutes = math.max(0, math.ceil(seconds / 60))
	return if minutes >= 60 then `{minutes // 60}h {minutes % 60}m` else `{minutes}m`
end

return function(container: Frame)
	local clock: TextLabel? = nil
	local function render()
		local r = Store.get("Rewards")
		if not r or not container.Visible then
			return
		end
		Kit.clear(container)
		clock = Kit.label({
			Name = "Clock",
			Parent = container,
			Text = "",
			Position = UDim2.fromOffset(6, 0),
			Size = UDim2.fromOffset(500, 36),
			TextSize = 19,
			TextColor3 = C.muted,
		})
		Kit.button({
			Name = "Swap",
			Parent = container,
			Icon = "refresh",
			Text = if r.canSwap then "Refresh" else "Refreshed",
			Position = UDim2.fromOffset(WIDTH - 156, 2),
			Size = UDim2.fromOffset(160, 34),
			TextSize = 19,
			BackgroundColor3 = if r.canSwap then C.amber else C.raised,
		}, function()
			if ask("SwapQuests") then
				Audio.play("Purchase")
			end
		end)
		local daily, weekly = {}, {}
		for _, quest in r.quests do
			table.insert(if quest.weekly then weekly else daily, quest)
		end
		table.sort(daily, function(a, b)
			return if a.tier ~= b.tier then a.tier < b.tier else a.index < b.index
		end)
		table.move(weekly, 1, #weekly, #daily + 1, daily)
		for i, quest in daily do
			challenge(container, quest, 42 + (i - 1) * (ROW + 6))
		end
	end
	Store.on("Rewards", render)
	container:GetPropertyChangedSignal("Visible"):Connect(render)
	task.spawn(function()
		while true do
			local r = Store.get("Rewards")
			if clock and r and container.Visible then
				clock.Text = `New challenges in {countdown(r.questsEnd - Workspace:GetServerTimeNow())}`
			end
			task.wait(0.5)
		end
	end)
end
