--!strict
-- Two small windows off the shop: the words on the number plates, and which horn to use. Both can be tried before buying.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local HornConfig = require(Shared.HornConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)
local NumberPlates = require(Shared.NumberPlates)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local Prompts = require(script.Parent.Prompts)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Personal = {}
local WIDE, TALL, HEAD = 560, 400, 62
local gui: ScreenGui
local stage: Frame
local page: string? = nil

function Personal.close()
	page = nil
	gui.Enabled = false
	Kit.panel("Personal", false)
	Kit.clear(stage)
end

local function has(key: string): boolean
	local p = Store.get("Profile")
	return p ~= nil and p.passes[key] == true
end

local function frame(icon: string, title: string): Frame
	Kit.clear(stage)
	local panel = Kit.block({ Name = "Panel", Parent = stage, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, Active = true }, { rim = C.orange })
	Kit.header(panel, icon, title, HEAD, Personal.close)
	return panel
end

local function buyButton(panel: Frame, key: string)
	local item = MonetizationConfig.ByKey[key]
	Kit.button({
		Name = "Buy",
		Parent = panel,
		Text = if item.id > 0 then `Buy  {Purchases.price(item)}` else "Not on sale yet",
		Position = UDim2.fromOffset(28, TALL - 74),
		Size = UDim2.fromOffset(WIDE - 56, 50),
		TextSize = 22,
		BackgroundColor3 = if item.id > 0 then C.accent else C.raised,
	}, function()
		Purchases.buy(item)
	end)
end

local function plates()
	local panel = frame("tag", "Number plate")
	local p = Store.get("Profile")
	local words = p and p.plate or ""
	local plate = Kit.new("Frame", {
		Name = "Plate",
		Parent = panel,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, HEAD + 28),
		Size = UDim2.fromOffset(400, 112),
		BackgroundColor3 = Color3.fromRGB(250, 204, 52),
	}, { Kit.corner(12), Kit.stroke(Color3.fromRGB(22, 24, 29), 5) })
	local box = Kit.new("TextBox", {
		Name = "Words",
		Parent = plate,
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -24, 1, -12),
		BackgroundTransparency = 1,
		Font = Enum.Font.BuilderSansExtraBold,
		TextSize = 82,
		TextColor3 = Color3.fromRGB(22, 24, 29),
		PlaceholderText = "YOUR 1",
		PlaceholderColor3 = Color3.fromRGB(186, 146, 24),
		Text = words,
		ClearTextOnFocus = false,
	}) :: TextBox
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local tidy = box.Text:upper():gsub("[^A-Z0-9 ]", ""):sub(1, NumberPlates.Longest)
		if box.Text ~= tidy then
			box.Text = tidy
		end
	end)
	Kit.label({
		Parent = panel,
		Text = `Tap the plate and type up to {NumberPlates.Longest} letters and numbers. It goes on every car you drive, and Roblox checks the words first.`,
		Position = UDim2.fromOffset(40, HEAD + 158),
		Size = UDim2.fromOffset(WIDE - 80, 62),
		TextSize = 17,
		TextWrapped = true,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	if not has("NumberPlate") then
		buyButton(panel, "NumberPlate")
		return
	end
	local function save(text: string)
		local ok, message = Net.call("SetPlate", text)
		if ok then
			Audio.play("Purchase")
			Toasts.notice(if text == "" then "Plates back to normal" else "New plates fitted", nil, "good", "tag")
			Personal.close()
		elseif message then
			Toasts.notice(tostring(message), nil, "warn")
		end
	end
	Kit.button({
		Name = "Clear",
		Parent = panel,
		Text = "Take off",
		Position = UDim2.fromOffset(28, TALL - 74),
		Size = UDim2.fromOffset(170, 50),
		TextSize = 19,
		BackgroundColor3 = C.raised,
	}, function()
		save("")
	end)
	Kit.button({
		Name = "Fit",
		Parent = panel,
		Text = "Fit plates",
		Position = UDim2.fromOffset(210, TALL - 74),
		Size = UDim2.fromOffset(WIDE - 238, 50),
		TextSize = 22,
	}, function()
		if NumberPlates.clean(box.Text) then
			save(box.Text)
		else
			Toasts.notice("Type something first", nil, "warn")
		end
	end)
end

local function horns()
	local panel = frame("siren", "Horns")
	local p = Store.get("Profile")
	for i, horn in HornConfig.List do
		local locked = horn.pass ~= nil and not has(horn.pass)
		local worn = p ~= nil and p.horn == horn.key and not locked
		local column, row = (i - 1) % 2, (i - 1) // 2
		Kit.button({
			Name = horn.key,
			Parent = panel,
			Text = horn.name,
			Icon = if worn then "@check" elseif locked then "@lock" else nil,
			Position = UDim2.fromOffset(28 + column * 258, HEAD + 24 + row * 66),
			Size = UDim2.fromOffset(246, 54),
			TextSize = 21,
			BackgroundColor3 = if worn then C.accent else C.raised,
		}, function()
			Audio.play(horn.sound)
			if not locked and not worn and Net.call("SetHorn", horn.key) and page == "Horns" then
				horns()
			end
		end)
	end
	if has("HornPack") then
		local device = Prompts.device()
		Kit.label({
			Parent = panel,
			Text = if device == "Touch"
				then "Press the horn button while you drive"
				elseif device == "Gamepad" then "Press the left stick while you drive"
				else "Press F while you drive",
			Position = UDim2.fromOffset(28, TALL - 66),
			Size = UDim2.fromOffset(WIDE - 56, 30),
			TextSize = 18,
			TextColor3 = C.muted,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
	else
		buyButton(panel, "HornPack")
	end
end

local PAGES: { [string]: () -> () } = { Plates = plates, Horns = horns }

function Personal.open(name: string)
	page = name
	gui.Enabled = true
	Kit.panel("Personal", true)
	PAGES[name]()
	Kit.pop(stage, 0.92, 1, 0.3)
end

function Personal.start()
	gui = Kit.screen("Personal", 24)
	gui.Enabled = false
	Kit.shade(gui)
	stage = Kit.new("Frame", {
		Name = "Stage",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDE, TALL),
	}, { Kit.windowScale() })
	-- just bought: the lock comes off
	local owned = ""
	Store.on("Profile", function(p)
		local now = `{p.passes.NumberPlate}{p.passes.HornPack}`
		if owned ~= now and page then
			PAGES[page]()
		end
		owned = now
	end)
end

return Personal
