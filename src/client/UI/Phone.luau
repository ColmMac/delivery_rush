--!strict
--[[
	The menu: one big window with five tabs, and the row of icon buttons on the main screen that opens it.
	The Garage button opens a screen of its own (UI/Garage), and Rewards shows the calendar first when there is
	something to claim (UI/DailyRewards).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local TutorialConfig = require(ReplicatedStorage:WaitForChild("Shared").TutorialConfig)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local DailyRewards = require(script.Parent.DailyRewards)
local Garage = require(script.Parent.Garage)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Pages = require(script.Parent.Pages)
local C = Kit.Color

local Phone = {}
type Tab = { name: string, icon: string, color: Color3, key: string?, screen: boolean? } -- screen: not a page of this window
local TABS: { Tab } = {
	{ name = "Jobs", icon = "box", color = C.blue, key = "Q" },
	{ name = "Garage", icon = "car", color = C.orange, key = "G", screen = true },
	{ name = "Rewards", icon = "gift", color = C.pink },
	{ name = "Progress", icon = "trophy", color = Color3.fromRGB(240, 164, 20) },
	{ name = "Depot", icon = "depot", color = C.purple },
	{ name = "Shop", icon = "cart", color = C.accent },
}

local window: Kit.Window
local open = false
local reported = false -- told the server this player found the menu
local pages: { [string]: Frame } = {}
local tabs: { [string]: TextButton } = {}
local current = "Jobs"

-- New players only get the buttons they can already use; the rest pop up as they play
local function unlocked(name: string): boolean
	local profile = Store.get("Profile")
	return profile ~= nil and profile.deliveries >= TutorialConfig.MenuAfter[name]
end

function Phone.show(name: string)
	current = name
	for _, tab in TABS do
		if tab.screen then
			continue
		end
		local active = tab.name == name
		pages[tab.name].Visible = active
		tabs[tab.name].BackgroundColor3 = if active then C.amber else C.bg
		if active then
			window.title.Text = tab.name
			Icons.set(window.icon, tab.icon)
			window.header[1].BackgroundColor3 = tab.color
			window.header[2].BackgroundColor3 = tab.color:Lerp(Color3.new(), 0.1)
			Kit.pop(window.icon, 0.5, 1, 0.35)
		end
	end
end

function Phone.open(tab: string?)
	if tab == "Garage" then
		Phone.close()
		Garage.open()
		return
	end
	open = true
	Kit.panel("Phone", true)
	Store.set("PhoneOpen", true)
	Phone.show(tab or current)
	window.open()
	if not reported then
		reported = true
		task.spawn(function()
			reported = Net.call("Milestone", "Phone")
		end)
	end
end

function Phone.close()
	open = false
	Kit.panel("Phone", false)
	Store.set("PhoneOpen", false)
	window.close()
	pages[current].Visible = false -- hidden pages stop re-rendering
end

function Phone.toggle(tab: string?)
	Audio.play("Click")
	local gifts = Store.get("Rewards")
	if open and (not tab or tab == current) then
		Phone.close()
	elseif tab == "Rewards" and gifts and gifts.dailyClaimable then
		DailyRewards.open(function()
			Phone.open("Rewards")
		end)
	else
		Phone.open(tab)
	end
end

function Phone.page(): string
	return current
end

function Phone.isOpen(): boolean
	return open
end

-- Red dot with an exclamation mark
local function alert(parent: Instance, size: number): Frame
	return Kit.new("Frame", {
		Name = "Badge",
		Parent = parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = C.red,
		Visible = false,
		ZIndex = 5,
	}, {
		Kit.corner(size),
		Kit.stroke(C.ink, 2),
		Kit.label({ Text = "!", Size = UDim2.fromScale(1, 1), TextSize = size - 5, TextXAlignment = Enum.TextXAlignment.Center }),
	})
end

function Phone.start()
	window = Kit.window(Kit.screen("Phone", 20), "Phone", C.blue, "box", Phone.close)
	local alerts: { Frame } = {}

	-- the icons sit down the left on a computer; on a phone they use the empty right-hand end of the top bar
	local columns = if Kit.touch then #TABS else 2
	local rail = Kit.new("Frame", {
		Name = "Menu",
		Parent = Kit.screen("Menu", 11),
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(if Kit.touch then 1 else 0, 0),
		Size = UDim2.fromOffset(columns * 76, math.ceil(#TABS / columns) * 76),
	}, { Kit.scale() })
	Kit.onLayout(function(inset, scale)
		rail.Position = if Kit.touch then UDim2.new(1, -10, 0, math.max(5, (inset - 66 * scale) / 2)) else UDim2.fromOffset(16, 12 + inset + 202 * scale)
	end)

	local place = 0 -- tabs close up where a button opens a screen instead
	for i, tab in TABS do
		local name = tab.name
		if not tab.screen then
			local page = Kit.new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = window.body })
			pages[name] = page
			tabs[name] = Kit.button({
				Name = name,
				Parent = window.frame,
				Radius = 12,
				ZIndex = 5,
				Position = UDim2.fromOffset(329 + place * 53, 7),
				Size = UDim2.fromOffset(48, 44),
			}, function()
				Phone.show(name)
			end)
			Kit.icon(tabs[name], tab.icon, 5, 1, 38, { ZIndex = 3 })
			place += 1
		end

		local button = Kit.button({
			Name = name,
			Parent = rail,
			Radius = 16,
			BackgroundColor3 = tab.color,
			Size = UDim2.fromOffset(68, 66),
			Position = UDim2.fromOffset((i - 1) % columns * 76 + 4, (i - 1) // columns * 76),
		}, function()
			Phone.toggle(name)
		end)
		Kit.icon(button, tab.icon, 8, -5, 52, { ZIndex = 3 })
		Kit.label({
			Parent = button,
			Name = "Title",
			Text = name,
			TextSize = 15,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -3),
			Size = UDim2.new(1, 0, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		})
		if tab.key and not Kit.touch then
			Kit.new(
				"Frame",
				{ Parent = button, Name = "Key", Position = UDim2.fromOffset(-6, -6), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = C.text, ZIndex = 5 },
				{
					Kit.corner(7),
					Kit.stroke(C.ink, 2),
					Kit.label({
						Text = tab.key,
						Outline = false,
						TextColor3 = C.ink,
						TextSize = 14,
						Size = UDim2.fromScale(1, 1),
						TextXAlignment = Enum.TextXAlignment.Center,
					}),
				}
			)
		end
		if name == "Rewards" then
			alerts = { alert(button, 24), alert(tabs[name], 20) }
		end
		if pages[name] then
			(Pages :: any)[name](pages[name], Phone)
		end
	end

	-- keeps the visible buttons together, and makes a new one jump out
	local seen: { [string]: boolean }? = nil
	Store.on("Profile", function()
		local shown: { [string]: boolean }, count = {}, 0
		for _, tab in TABS do
			if unlocked(tab.name) then
				shown[tab.name] = true
				count += 1
			end
		end
		local n = 0
		for _, tab in TABS do
			local button = rail:FindFirstChild(tab.name) :: TextButton
			button.Visible = shown[tab.name] == true
			if tabs[tab.name] then
				tabs[tab.name].Visible = button.Visible
			end
			if button.Visible then
				local column = if Kit.touch then columns - count + n else n % columns
				button.Position = UDim2.fromOffset(column * 76 + 4, if Kit.touch then 0 else n // columns * 76)
				n += 1
				if seen and not seen[tab.name] then
					Kit.pop(button, 0, 1, 0.6)
				end
			end
		end
		seen = shown
	end)

	Store.on("Rewards", function(r)
		local waiting = r.dailyClaimable
		for _, quest in r.quests do
			waiting = waiting or (quest.progress >= quest.goal and not quest.claimed)
		end
		for _, m in r.playtime do
			waiting = waiting or (r.playSeconds >= m.minutes * 60 and not m.claimed)
		end
		for _, dot in alerts do
			if waiting and not dot.Visible then
				dot.Visible = true
				Kit.pop(dot, 0, 1, 0.4)
			end
			dot.Visible = waiting
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		elseif input.KeyCode == Enum.KeyCode.G and Garage.page() then -- the same key shuts it again
			Garage.close()
			return
		elseif Store.get("Cutscene") or Store.get("GarageOpen") or DailyRewards.isOpen() then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonY then
			if open or unlocked("Jobs") then
				Phone.toggle(if open then nil else "Jobs")
			end
		elseif input.KeyCode == Enum.KeyCode.G and unlocked("Garage") then
			Phone.open("Garage")
		end
	end)
end

return Phone
