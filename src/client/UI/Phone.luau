--!strict
-- The delivery app: a phone that slides in from the right.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MilestoneConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").MilestoneConfig)
local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local Pages = require(script.Parent.Pages)
local C = Kit.Color

local Phone = {}
local TABS = { { "Jobs", "📦" }, { "Garage", "🚗" }, { "Depot", "🏢" }, { "Rewards", "🎁" }, { "Shop", "🛒" } }

local frame: Frame
local open = false
local pages: { [string]: Frame } = {}
local buttons: { [string]: TextButton } = {}
local title: TextLabel
local current = "Jobs"
local launcher: TextButton

local SHOWN = UDim2.new(1, -16, 0.5, if Kit.touch then 0 else 14)
local HIDDEN = UDim2.new(1, 420, 0.5, 14)
local HEIGHT = 590

function Phone.show(tab: string)
	current = tab
	title.Text = tab
	for name, page in pages do
		page.Visible = name == tab
		buttons[name].TextTransparency = if name == tab then 0 else 0.45
		buttons[name].BackgroundTransparency = if name == tab then 0 else 1
	end
end

function Phone.open(tab: string?)
	open = true
	launcher.Visible = false
	frame.Visible = true
	Phone.show(tab or current)
	Kit.tween(frame, 0.35, { Position = SHOWN })
	if Kit.device() == "pad" then
		GuiService.SelectedObject = pages[current]:FindFirstChildWhichIsA("TextButton", true) or buttons[current]
	end
end

function Phone.close()
	open = false
	launcher.Visible = true
	GuiService.SelectedObject = nil
	Kit.tween(frame, 0.3, { Position = HIDDEN })
	task.delay(0.3, function()
		if not open then
			frame.Visible = false
			pages[current].Visible = false -- hidden pages stop re-rendering
		end
	end)
end

function Phone.toggle(tab: string?)
	Audio.play("Click")
	if open and (not tab or tab == current) then
		Phone.close()
	else
		Phone.open(tab)
	end
end

function Phone.isOpen(): boolean
	return open
end

function Phone.start()
	local gui = Kit.screen("Phone", 20)
	title = Kit.label({ Text = "Jobs", Position = UDim2.fromOffset(20, 16), Size = UDim2.fromOffset(200, 28), TextSize = 24, Font = Kit.Black })
	frame = Kit.new("Frame", {
		Name = "Phone",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = HIDDEN,
		Size = UDim2.fromOffset(336, 590),
		BackgroundColor3 = C.bg,
		Visible = false,
		Active = true,
		Parent = gui,
	}, { Kit.corner(30), Kit.stroke(Color3.fromRGB(70, 80, 100), 3), title, Kit.scale() })
	local function fitHeight(f: number)
		-- short screens get a shorter phone, not smaller text
		local camera = Workspace.CurrentCamera
		frame.Size = UDim2.fromOffset(336, math.clamp(((if camera then camera.ViewportSize.Y else 720) - 24) / f, 380, HEIGHT))
	end
	Kit.onResize(fitHeight)
	Kit.button(
		{ Parent = frame, Text = "×", Position = UDim2.new(1, -52, 0, 14), Size = UDim2.fromOffset(34, 32), BackgroundColor3 = C.raised, TextSize = 24 },
		Phone.close
	)

	local speaker
	speaker = Kit.button({
		Parent = frame,
		Text = "🔊",
		Name = "Sound",
		Position = UDim2.new(1, -92, 0, 14),
		Size = UDim2.fromOffset(34, 32),
		BackgroundColor3 = C.raised,
		TextSize = 15,
	}, function()
		local on = Audio.toggle()
		speaker.Text = if on then "🔊" else "🔇"
		task.spawn(Net.call, "SetMuted", not on)
	end)
	local restored = false
	Store.on("Profile", function(profile)
		if not restored then
			restored = true
			if profile.muted and Audio.isOn() then
				Audio.toggle()
				speaker.Text = "🔇"
			end
		end
	end)

	local bar = Kit.new("Frame", {
		Name = "Tabs",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(300, 52),
		BackgroundColor3 = C.card,
		Parent = frame,
	}, { Kit.corner(18) })
	for i, tab in TABS do
		local name = tab[1]
		local page = Kit.new(
			"Frame",
			{ Name = name, BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 56), Size = UDim2.new(1, -30, 1, -132), Visible = false, Parent = frame }
		)
		pages[name] = page
		buttons[name] = Kit.new("TextButton", {
			Parent = bar,
			Text = `{tab[2]}\n{name}`,
			TextSize = 11,
			BackgroundColor3 = C.raised,
			Position = UDim2.fromOffset(5 + (i - 1) * 58, 5),
			Size = UDim2.fromOffset(57, 42),
		}, { Kit.corner(13) })
		buttons[name].Activated:Connect(function()
			Audio.play("Click")
			Phone.show(name)
		end);
		(Pages :: any)[name](page, Phone)
	end

	-- launcher
	local badge = Kit.new("Frame", {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -5, 0, 5),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = C.red,
		Visible = false,
	}, { Kit.corner(7) })
	launcher = Kit.button({
		Parent = gui,
		Text = if Kit.touch then "📱\nJobs" else "📱\nQ",
		TextSize = 17,
		BackgroundColor3 = C.bg,
		Radius = 18,
		AnchorPoint = if Kit.touch then Vector2.zero else Vector2.new(1, 0.5),
		ZIndex = 0,
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(62, 66),
	}, function()
		Phone.toggle()
	end)
	Kit.stroke(C.accent, 2, 0.2).Parent = launcher
	Kit.scale().Parent = launcher
	if Kit.touch then
		Kit.onResize(function(f, view)
			-- right of the minimap, under the delivery card and clear of both thumbs
			launcher.Position = UDim2.fromOffset(24 + 196 * f, view.centre + 110 * f + 8)
		end)
	end
	badge.Parent = launcher
	local function updateBadge()
		local r = Store.get("Rewards")
		if not r then
			return
		end
		local waiting = r.dailyClaimable
		for _, m in Store.get("Milestones") or {} do
			local tier = MilestoneConfig.ById[m.id].tiers[m.claimed + 1]
			waiting = waiting or (tier ~= nil and m.value >= tier.goal)
		end
		for _, quest in r.quests do
			waiting = waiting or (quest.progress >= quest.goal and not quest.claimed)
		end
		for _, m in r.playtime do
			waiting = waiting or (r.playSeconds >= m.minutes * 60 and not m.claimed)
		end
		badge.Visible = waiting
	end
	Store.on("Rewards", updateBadge)
	Store.on("Milestones", updateBadge)

	UserInputService.InputBegan:Connect(function(input, processed)
		if open and input.KeyCode == Enum.KeyCode.ButtonB then
			task.defer(Phone.close) -- after Controls has seen that the phone was open
			return
		end
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonY then
			Phone.toggle()
		elseif input.KeyCode == Enum.KeyCode.G then
			Phone.toggle("Garage")
		end
	end)
end

return Phone
