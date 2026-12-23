--!strict
-- The delivery app: a phone that slides in from the right.
local UserInputService = game:GetService("UserInputService")

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local Pages = require(script.Parent.Pages)
local C = Kit.Color

local Phone = {}
local TABS = { { "Jobs", "📦" }, { "Garage", "🚗" }, { "Depot", "🏢" }, { "Career", "🏆" }, { "Rewards", "🎁" }, { "Shop", "🛒" } }

local frame: Frame
local open = false
local pages: { [string]: Frame } = {}
local buttons: { [string]: TextButton } = {}
local title: TextLabel
local current = "Jobs"
local launcher: TextButton

local SHOWN = UDim2.new(1, -16, 0.5, 14)
local HIDDEN = UDim2.new(1, 420, 0.5, 14)

function Phone.show(tab: string)
	current = tab
	title.Text = tab
	Net.report("Phone", tab)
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
end

function Phone.close()
	open = false
	launcher.Visible = true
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

function Phone.tab(): string
	return current
end

function Phone.isOpen(): boolean
	return open
end

function Phone.start()
	local gui = Kit.screen("Phone", 20)
	title = Kit.label({ Text = "Jobs", Position = UDim2.fromOffset(20, 16), Size = UDim2.fromOffset(200, 28), TextSize = 24, Font = Kit.Black })
	frame = Kit.new("Frame", {
		Name = "Phone", AnchorPoint = Vector2.new(1, 0.5), Position = HIDDEN, Size = UDim2.fromOffset(336, 590), BackgroundColor3 = C.bg, Visible = false, Active = true, Parent = gui,
	}, { Kit.corner(30), Kit.stroke(Color3.fromRGB(70, 80, 100), 3), title, Kit.scale() })
	Kit.button({ Parent = frame, Text = "✕", Position = UDim2.new(1, -52, 0, 14), Size = UDim2.fromOffset(34, 32), BackgroundColor3 = C.raised, TextSize = 15 }, Phone.close)

	local music: TextButton
	music = Kit.button({ Name = "Music", Parent = frame, Text = "🎵", Position = UDim2.new(1, -94, 0, 14), Size = UDim2.fromOffset(34, 32), BackgroundColor3 = C.raised, TextSize = 15 }, function()
		local on = not (Store.get("Settings") or { music = true }).music
		Store.set("Settings", { music = on })
		Net.call("SetSetting", "music", on)
	end)
	Store.on("Settings", function(settings)
		music.TextTransparency = if settings.music then 0 else 0.7
	end)

	local bar = Kit.new("Frame", { Name = "Tabs", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(300, 52), BackgroundColor3 = C.card, Parent = frame }, { Kit.corner(18) })
	for i, tab in TABS do
		local name = tab[1]
		local page = Kit.new("Frame", { Name = name, BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 56), Size = UDim2.new(1, -30, 1, -132), Visible = false, Parent = frame })
		pages[name] = page
		buttons[name] = Kit.new("TextButton", {
			Name = `Tab{name}`, Parent = bar, Text = `{tab[2]}\n{name}`, TextSize = 10, BackgroundColor3 = C.raised, Position = UDim2.fromOffset(4 + (i - 1) * 49, 5), Size = UDim2.fromOffset(47, 42),
		}, { Kit.corner(13) })
		buttons[name].Activated:Connect(function()
			Audio.play("Click")
			Phone.show(name)
		end);
		(Pages :: any)[name](page, Phone)
	end

	-- launcher
	local badge = Kit.new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -5, 0, 5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = C.red, Visible = false }, { Kit.corner(7) })
	launcher = Kit.button({
		Name = "Launcher", Parent = gui, Text = if Kit.touch then "📱\nJobs" else "📱\nQ", TextSize = 17, BackgroundColor3 = C.bg, Radius = 18, AnchorPoint = Vector2.new(1, 0.5), ZIndex = 0,
		Position = UDim2.new(1, -14, 0.5, if Kit.touch then -96 else 0), Size = UDim2.fromOffset(62, 66),
	}, function()
		Phone.toggle()
	end)
	Kit.stroke(C.accent, 2, 0.2).Parent = launcher
	Kit.scale().Parent = launcher
	badge.Parent = launcher
	Store.on("Rewards", function(r)
		local waiting = r.dailyClaimable
		for _, quest in r.quests do
			waiting = waiting or (quest.progress >= quest.goal and not quest.claimed)
		end
		for _, m in r.playtime do
			waiting = waiting or (r.playSeconds >= m.minutes * 60 and not m.claimed)
		end
		badge.Visible = waiting
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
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
