--!strict
--[[
	The menu: one big window with five tabs, and the buttons on the main screen that open it. On a computer those are a
	column of rows with their keys down the left, on a phone a line of tiles at the top.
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
local Kit = require(script.Parent.Kit)
local Pages = require(script.Parent.Pages)
local C = Kit.Color

local Phone = {}
type Tab = { name: string, icon: string, key: Enum.KeyCode, screen: boolean? } -- screen: not a page of this window
local TABS: { Tab } = {
	{ name = "Jobs", icon = "@jobs", key = Enum.KeyCode.N },
	{ name = "Garage", icon = "@car", key = Enum.KeyCode.G, screen = true },
	{ name = "Rewards", icon = "@gift", key = Enum.KeyCode.B },
	{ name = "Progress", icon = "@trophy", key = Enum.KeyCode.P },
	{ name = "Depot", icon = "@depot", key = Enum.KeyCode.H },
	{ name = "Shop", icon = "@cart", key = Enum.KeyCode.K },
}
local ROW, TILE = 40, 62 -- height of a row, side of a tile on touch screens

local window: Kit.Window
local open = false
local reported = false -- told the server this player found the menu
local pages: { [string]: Frame } = {}
local tabs: { [string]: TextButton } = {}
local rows: { [string]: TextButton } = {}
local current = "Jobs"

-- New players only get the buttons they can already use; the rest pop up as they play
local function unlocked(name: string): boolean
	local profile = Store.get("Profile")
	return profile ~= nil and profile.deliveries >= TutorialConfig.MenuAfter[name]
end

-- The button of the page on show turns amber
local function highlight()
	for name, button in rows do
		if name ~= "Shop" or Kit.touch then
			local on, parts = open and name == current, button :: any
			local color = if on then C.amber else C.text
			parts.Title.TextColor3, parts.Picture.ImageColor3 = color, color
			parts.Marker.Visible = on
			button.BackgroundColor3 = if on then C.bg:Lerp(C.amber, 0.22) else C.bg
		end
	end
end

function Phone.show(name: string)
	current = name
	for _, tab in TABS do
		if not tab.screen then
			local active = tab.name == name
			pages[tab.name].Visible = active
			tabs[tab.name].BackgroundColor3 = if active then C.amber else C.slate
		end
	end
	window.title.Text = name
	highlight()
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
	highlight()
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
		Position = UDim2.new(1, -3, 0, 3),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = C.red,
		Visible = false,
		ZIndex = 5,
	}, {
		Kit.corner(size),
		Kit.stroke(C.text, 1.5),
		Kit.label({ Text = "!", Size = UDim2.fromScale(1, 1), TextSize = size - 4, TextXAlignment = Enum.TextXAlignment.Center }),
	})
end

local function mainButton(tab: Tab, rail: Frame): TextButton
	local name = tab.name
	local function press()
		Phone.toggle(name)
	end
	if name == "Shop" and not Kit.touch then -- next to the cash, see Hud
		return Kit.button({
			Name = name,
			Parent = rail,
			Text = name,
			TextSize = 17,
			BackgroundColor3 = C.amber,
			Size = UDim2.fromOffset(78, 42),
		}, press)
	end
	local button = Kit.button({
		Name = name,
		Parent = rail,
		Radius = 8,
		BackgroundColor3 = C.bg,
		BackgroundTransparency = Kit.Glass,
		Size = if Kit.touch then UDim2.fromOffset(TILE, TILE - 4) else UDim2.fromOffset(Kit.Column, ROW),
	}, press)
	Kit.marker(button, 0, if Kit.touch then 14 else 6, if Kit.touch then 28 else ROW - 13).Visible = false
	if Kit.touch then
		Kit.icon(button, tab.icon, 17, 7, 28, { ZIndex = 3 })
	else
		Kit.icon(button, tab.icon, 14, 7, 25, { ZIndex = 3 })
		Kit.key(button, tab.key.Name, 22, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -9, 0.5, -1) })
	end
	Kit.label({
		Parent = button,
		Name = "Title",
		Text = name,
		TextSize = if Kit.touch then 13 else 18,
		Position = if Kit.touch then UDim2.fromOffset(0, 36) else UDim2.fromOffset(54, 0),
		Size = if Kit.touch then UDim2.new(1, 0, 0, 16) else UDim2.new(1, -90, 1, -2),
		TextXAlignment = if Kit.touch then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left,
		ZIndex = 4,
	})
	return button
end

function Phone.start()
	window = Kit.window(Kit.screen("Phone", 20), "Jobs", Phone.close)
	local alerts: { Frame } = {}

	local rail = Kit.new("Frame", {
		Name = "Menu",
		Parent = Kit.screen("Menu", 11),
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(#TABS * (TILE + 6), TILE),
	}, { Kit.scale() })
	if Kit.touch then
		-- the empty right-hand end of Roblox's top bar
		Kit.onLayout(function(inset, scale)
			rail.Position = UDim2.new(1, -10, 0, math.max(5, (inset - TILE * scale) / 2))
		end)
	else
		rail.Size = UDim2.fromOffset(Kit.Column, 0)
		Kit.dock(rail, 6)
	end

	local place = 0 -- tabs close up where a button opens a screen instead
	for _, tab in TABS do
		local name = tab.name
		if not tab.screen then
			local page = Kit.new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = window.body })
			pages[name] = page
			tabs[name] = Kit.button({
				Name = name,
				Parent = window.header,
				Icon = tab.icon,
				Text = name,
				TextSize = 15,
				BackgroundColor3 = C.slate,
				Position = UDim2.fromOffset(188 + place * 106, 11),
				Size = UDim2.fromOffset(100, 35),
			}, function()
				Phone.show(name)
			end)
			place += 1
		end
		rows[name] = mainButton(tab, rail)
		if name == "Rewards" then
			alerts = { alert(rows[name], 22), alert(tabs[name], 18) }
		end
		if pages[name] then
			(Pages :: any)[name](pages[name], Phone)
		end
	end
	highlight()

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
			local button = rows[tab.name]
			button.Visible = shown[tab.name] == true
			if tabs[tab.name] then
				tabs[tab.name].Visible = button.Visible
			end
			if button.Visible then
				if Kit.touch then
					button.Position = UDim2.fromOffset((#TABS - count + n) * (TILE + 6) + 6, 0)
				elseif tab.name ~= "Shop" then
					button.Position = UDim2.fromOffset(0, n * (ROW + 6))
				end
				n += 1
				if seen and not seen[tab.name] then
					Kit.pop(button, 0, 1, 0.6)
				end
			end
		end
		if not Kit.touch then
			local tall = math.max(0, (if shown.Shop then n - 1 else n) * (ROW + 6) - 6)
			rail.Size = UDim2.fromOffset(Kit.Column, tall)
			rows.Shop.Position = UDim2.fromOffset(Kit.Column - 78, tall + 6)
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
		elseif Store.get("Cutscene") or Store.get("GarageOpen") or (Kit.panelOpen() and not open) then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.Q or key == Enum.KeyCode.ButtonY then
			if open or unlocked("Jobs") then
				Phone.toggle(if open then nil else "Jobs")
			end
			return
		elseif key == Enum.KeyCode.DPadRight then
			key = Enum.KeyCode.N
		elseif open and key == Enum.KeyCode.Backspace then
			Phone.close()
			return
		end
		for _, tab in TABS do
			-- the job list is always a key away, even before its button appears
			if key == tab.key and (unlocked(tab.name) or (tab.name == "Jobs" and Store.get("Profile"))) then
				Phone.toggle(tab.name)
			end
		end
	end)
end

return Phone
