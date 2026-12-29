--!strict
--[[
	The menu: six tiles on the main screen and the window their pages open in, one page at a time. On a computer the
	tiles are two rows of three down the left, on a phone a line at the top.
	Garage and Map open screens of their own (UI/Garage, UI/Maps), and Rewards shows the calendar first when there is
	something to claim (UI/DailyRewards). The job list has no tile: "Choose a job" and the track at the top open it.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local TutorialConfig = require(ReplicatedStorage:WaitForChild("Shared").TutorialConfig)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local DailyRewards = require(script.Parent.DailyRewards)
local Garage = require(script.Parent.Garage)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Plate)
local Maps = require(script.Parent.Maps)
local Pages = require(script.Parent.Pages)
local Prompts = require(script.Parent.Prompts)
local Results = require(script.Parent.Results)
local SeasonLook = require(script.Parent.SeasonLook)
local Shiny = require(script.Parent.Shiny)
local C = Kit.Color

local Phone = {}
-- screen: not a page of this window. wide: width of the window, if not the usual. band: colours behind the title
type Tab = {
	name: string,
	title: string?,
	icon: string,
	key: Enum.KeyCode?,
	screen: boolean?,
	tile: boolean?,
	color: Color3?,
	wide: number?,
	band: (() -> { Color3 })?,
}
local TABS: { Tab } = {
	{ name = "Jobs", icon = "briefcase", key = Enum.KeyCode.N, tile = false },
	{ name = "Garage", icon = "car", key = Enum.KeyCode.G, screen = true, color = C.orange },
	{ name = "Map", icon = "flag", key = Enum.KeyCode.M, screen = true },
	{ name = "Goals", icon = "trophy", key = Enum.KeyCode.J },
	{ name = "Rewards", icon = "gift", key = Enum.KeyCode.B },
	{ name = "Depot", icon = "depot", key = Enum.KeyCode.H },
	{
		name = "Shop",
		icon = "cart",
		key = Enum.KeyCode.K,
		color = C.amber,
		wide = 1000,
		band = function()
			return { Color3.fromRGB(98, 40, 214), Color3.fromRGB(196, 92, 255) }
		end,
	},
	{ -- opened from the shop and from Goals
		name = "Season",
		title = "Season Pass",
		icon = "trophy",
		tile = false,
		wide = 1000,
		band = function()
			local season = Store.get("Season")
			return SeasonLook.of(if season then season.id else 1).band
		end,
	},
}
local TILES, ACROSS = 0, 3
for _, tab in TABS do
	TILES += if tab.tile == false then 0 else 1
end
local BETWEEN = if Kit.touch then 6 else 7
local TILE = if Kit.touch then 62 else math.floor((Kit.Column - (ACROSS - 1) * BETWEEN) / ACROSS)
Phone.Tile = TILE

local window: any
local open = false
local reported = false -- told the server this player found the menu
local pages: { [string]: Frame } = {}
local rows: { [string]: TextButton } = {}
local current = "Jobs"
local before = "Goals" -- the page the season pass was opened from
local band: Frame? = nil
local backButton: TextButton

-- New players only get the buttons they can already use; the rest pop up as they play
local function unlocked(name: string): boolean
	local profile = Store.get("Profile")
	return profile ~= nil and profile.deliveries >= TutorialConfig.MenuAfter[name]
end

function Phone.show(name: string)
	if name == "Season" and current ~= "Season" then
		before = if current == "Shop" then "Shop" else "Goals"
	end
	current = name
	backButton.Visible = name == "Season"
	for _, tab in TABS do
		if tab.name == name then
			window.title.Text = (tab.title or name):upper()
			Icons.set(window.icon, tab.icon)
			Kit.setWide(window.frame, tab.wide or Kit.Window.X)
			if band then
				band:Destroy()
				band = nil
			end
			if tab.band then
				band = Shiny.band(window.frame, tab.band(), 64)
			end
		end
		if pages[tab.name] then
			pages[tab.name].Visible = tab.name == name
		end
	end
end

-- Where a controller starts: something to press on the page, or else the cross that shuts the window
local function focus()
	if not Kit.focus(pages[current], "Accept") then
		Kit.focus(window.frame)
	end
end

function Phone.open(tab: string?)
	Results.close()
	if tab ~= "Map" then
		Maps.close()
	end
	if tab == "Garage" then
		Phone.close()
		Garage.open()
		return
	elseif tab == "Map" then
		Phone.close()
		Maps.open()
		return
	end
	open = true
	Kit.panel("Phone", true)
	Store.set("PhoneOpen", true)
	Phone.show(tab or current)
	window.open()
	focus()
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
	Kit.unfocus(window.frame)
	window.close()
	pages[current].Visible = false -- hidden pages stop re-rendering
end

-- The next page that this player has, `way` 1 or -1, for a controller
local function leaf(way: number)
	local at = 1
	for i, tab in TABS do
		if tab.name == current then
			at = i
		end
	end
	for _ = 1, #TABS do
		at = (at - 1 + way) % #TABS + 1
		local tab = TABS[at]
		if not tab.screen and tab.name ~= "Season" and (tab.name == "Jobs" or unlocked(tab.name)) then
			if tab.name ~= current then
				Audio.play("Click")
				Phone.open(tab.name)
			end
			return
		end
	end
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

-- Green tag on the shop while the next step of the cash track costs nothing
local function freeTag(parent: Instance): Frame
	return Shiny.ribbon(parent, "FREE", Shiny.Green, {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -18, 0, 8),
		Size = UDim2.fromOffset(48, 22),
		Visible = false,
	})
end

-- Red dot with an exclamation mark
local function alert(parent: Instance, size: number): Frame
	return Kit.new("Frame", {
		Name = "Badge",
		Parent = parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = C.red,
		Visible = false,
		ZIndex = 5,
	}, {
		Kit.corner(size),
		Kit.stroke(C.text, 2),
		Kit.label({ Text = "!", Font = Kit.Black, Size = UDim2.fromScale(1, 1), TextSize = size - 2, TextXAlignment = Enum.TextXAlignment.Center }),
	})
end

local function mainButton(tab: Tab, rail: Frame): TextButton
	local name = tab.name
	local function press()
		Phone.toggle(name)
	end
	local button = Kit.button({
		Name = name,
		Parent = rail,
		BackgroundColor3 = tab.color or C.bg,
		Rim = if tab.color then nil else C.edge,
		Size = UDim2.fromOffset(TILE, TILE),
	}, press)
	local side = math.floor(TILE * 0.6)
	Kit.icon(button, tab.icon, (TILE - side) / 2, 5, side, { ZIndex = 3 })
	Kit.label({
		Parent = button,
		Name = "Title",
		Text = name:upper(),
		Font = Kit.Black,
		Outline = 1.5,
		TextSize = if #name > 6 then 13 else 15,
		Position = UDim2.new(0, 0, 1, -24),
		Size = UDim2.new(1, 0, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
	})
	-- just the letter: a key cap would cover the tile next door
	local cap = Kit.new(
		"Frame",
		{ Name = "Key", Parent = button, BackgroundTransparency = 1, Position = UDim2.fromOffset(7, 6), Size = UDim2.fromOffset(18, 18), ZIndex = 4 }
	)
	local letter = Kit.label({ Parent = cap, TextSize = 16, Font = Kit.Black, Outline = 1.5, Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	Prompts.follow(cap, (tab.key :: Enum.KeyCode).Name, function(words)
		letter.Text, letter.TextSize = words, if #words > 2 then 11 else 16
	end)
	return button
end

function Phone.start()
	window = Kit.window(Kit.screen("Phone", 20), "Jobs", Phone.close)
	backButton = Kit.button({
		Name = "PassBack",
		Parent = window.frame,
		Text = "Back",
		TextSize = 20,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -78, 0, 10),
		Size = UDim2.fromOffset(110, 44),
		BackgroundColor3 = C.slate,
		Visible = false,
		ZIndex = 6,
	}, function()
		Phone.open(before)
	end)
	local alerts: { [string]: Frame } = {}

	local rail = Kit.new("Frame", {
		Name = "Menu",
		Parent = Kit.screen("Menu", 11),
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(TILES * (TILE + BETWEEN), TILE),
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

	for _, tab in TABS do
		local name = tab.name
		if tab.tile ~= false then
			rows[name] = mainButton(tab, rail)
			alerts[name] = if name == "Shop" then freeTag(rows[name]) else alert(rows[name], 18)
		end
		if not tab.screen then
			pages[name] = Kit.new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = window.body })
			local fill = (Pages :: any)[name]
			fill(pages[name], Phone)
		end
	end

	-- keeps the visible buttons together, and makes a new one jump out
	local seen: { [string]: boolean }? = nil
	Store.on("Profile", function()
		local shown: { [string]: boolean }, count = {}, 0
		for name in rows do
			if unlocked(name) then
				shown[name] = true
				count += 1
			end
		end
		local n = 0
		for _, tab in TABS do
			local button = rows[tab.name]
			if button then
				button.Visible = shown[tab.name] == true
			end
			if shown[tab.name] then
				button.Position = if Kit.touch
					then UDim2.fromOffset((TILES - count + n) * (TILE + BETWEEN) + BETWEEN, 0)
					else UDim2.fromOffset(n % ACROSS * (TILE + BETWEEN), n // ACROSS * (TILE + BETWEEN))
				n += 1
				if seen and not seen[tab.name] then
					Kit.pop(button, 0, 1, 0.6)
				end
			end
		end
		if not Kit.touch then
			rail.Size = UDim2.fromOffset(Kit.Column, math.max(0, math.ceil(count / ACROSS) * (TILE + BETWEEN) - BETWEEN))
		end
		seen = shown
	end)

	local function warnOn(name: string, on: boolean)
		local dot = alerts[name]
		if on and not dot.Visible then
			dot.Visible = true
			Kit.pop(dot, 0, 1, 0.4)
		end
		dot.Visible = on
	end
	-- something to spend cash on
	Store.on("Profile", function(p)
		local item = Results.next(p)
		warnOn("Garage", item ~= nil and p.cash >= item.price)
		warnOn("Shop", Purchases.trackFree(p))
	end)
	Store.on("Rewards", function(r)
		local done, gift = false, r.dailyClaimable
		for _, quest in r.quests do
			done = done or (quest.progress >= quest.goal and not quest.claimed)
		end
		for _, m in r.playtime do
			gift = gift or (r.playSeconds >= m.minutes * 60 and not m.claimed)
		end
		warnOn("Goals", done)
		warnOn("Rewards", gift)
	end)

	Prompts.on(function(device) -- picked up or put down a controller with the window open
		if not open then
			return
		elseif device == "Gamepad" then
			focus()
		else
			Kit.unfocus(window.frame)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		-- with a button selected Roblox has seen these already
		if open and input.UserInputType.Name:sub(1, 7) == "Gamepad" and not Kit.covered() then
			if input.KeyCode == Enum.KeyCode.ButtonB then
				Phone.close()
				return
			elseif (input.KeyCode == Enum.KeyCode.ButtonL1 or input.KeyCode == Enum.KeyCode.ButtonR1) and not Store.get("RaceAsk") then
				leaf(if input.KeyCode == Enum.KeyCode.ButtonR1 then 1 else -1)
				return
			end
		end
		if processed then
			return
		elseif input.KeyCode == Enum.KeyCode.G and Garage.page() then -- the same key shuts it again
			Garage.close()
			return
		elseif Store.busy() or Store.get("GarageOpen") or Kit.covered() or (Kit.panelOpen() and not (open or Results.isOpen() or Maps.isOpen())) then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.Q or key == Enum.KeyCode.ButtonY then
			if open or unlocked("Jobs") then
				Phone.toggle(if open then nil else "Jobs")
			end
			return
		elseif key == Enum.KeyCode.DPadRight then
			key = Enum.KeyCode.G
		elseif open and key == Enum.KeyCode.Backspace then
			Phone.close()
			return
		end
		for _, tab in TABS do
			-- UI/Maps listens for its own key. The job list is always a key away, even before its button appears
			if key == tab.key and tab.name ~= "Map" and (unlocked(tab.name) or (tab.name == "Jobs" and Store.get("Profile"))) then
				Phone.toggle(tab.name)
			end
		end
	end)
end

return Phone
