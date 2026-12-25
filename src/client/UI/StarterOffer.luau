--!strict
--[[
	The Starter Pack on the right edge of the screen: a round picture of the player's own car in the pack's wrap, with the
	price above it. A press, or U, opens the shop on the pack.

	It keeps the shop's rules (docs/vault/Design/Shop and fairness.md): it slides in only while the car is standing between
	jobs and away again when it drives off, the price is always on it, and there is no countdown or made-up discount.
	It is gone for good once the pack is owned.
]]
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local MonetizationConfig = require(Shared.MonetizationConfig)
local StyleConfig = require(Shared.StyleConfig)
local TutorialConfig = require(Shared.TutorialConfig)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local Garage = require(script.Parent.Garage)
local Kit = require(script.Parent.Plate)
local Phone = require(script.Parent.Phone)
local Preview = require(script.Parent.Preview)
local Results = require(script.Parent.Results)
local Shiny = require(script.Parent.Shiny)

local StarterOffer = {}

local ITEM = MonetizationConfig.ByKey.StarterPack
local KEY = Enum.KeyCode.U
local WIDE, TALL = 176, 172
local DISC, TOP = 118, 18 -- the round picture, and where it starts
local STILL, AWAY = 6, 20 -- studs a second: slower than this it may come, faster and it goes
local WAIT = 0.8 -- seconds of standing still first, so it does not flash up at every junction
local CENTRE = Enum.TextXAlignment.Center

local holder: Frame
local disc: Frame
local rays: ImageLabel?
local price: TextLabel
local shown = false
local rest = UDim2.new()
local pictured = "" -- the car and looks in the picture

local function away(): UDim2
	return rest + UDim2.fromOffset(WIDE * 1.6, 0)
end

local function press()
	Store.set("ShopTop", true)
	Phone.open("Shop")
end

-- Everything but how fast the car goes
local function wanted(): boolean
	local p = Store.get("Profile")
	return p ~= nil
		and Purchases.shown(ITEM)
		and not p.passes[ITEM.key]
		and p.deliveries >= TutorialConfig.MenuAfter.Shop
		and not Store.get("Delivery")
		and not Store.busy()
		and not Store.get("GarageOpen")
		and not Kit.panelOpen()
		and not Results.isOpen()
end

-- The player's car in the wrap that comes with the pack, drawn again only when the car has changed
local function picture()
	local slot, choice = StyleConfig.lookOf(ITEM.key)
	if not slot or not choice then
		return
	end
	local p = Store.get("Profile")
	local id = Garage.carFor({ [slot] = choice } :: any)
	local style = table.clone(p.styles[id] or {})
	style[slot] = choice
	local parts = { id }
	for _, each in StyleConfig.Slots do
		table.insert(parts, tostring(style[each.key]))
	end
	local key = table.concat(parts, "/")
	if key == pictured then
		return
	end
	pictured = key
	local old = disc:FindFirstChild("Preview")
	if old then
		old:Destroy()
	end
	Preview.create(disc, id, style, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -8),
		Size = UDim2.fromOffset(136, 92),
		ZIndex = 4,
	})
end

local function show(on: boolean)
	if on == shown then
		return
	end
	shown = on
	if on then
		price.Text = `{Shiny.Robux} {Format.commas(Purchases.robux(ITEM))}`
		picture()
		if not holder.Visible then
			holder.Position = away()
		end
		holder.Visible = true
		Kit.tween(holder, 0.5, { Position = rest }, Enum.EasingStyle.Back)
	else
		Kit.tween(holder, 0.3, { Position = away() }, Enum.EasingStyle.Quad)
		task.delay(0.3, function()
			if not shown then
				holder.Visible = false
			end
		end)
	end
end

function StarterOffer.start()
	local gui = Kit.screen("StarterOffer", 11)
	holder = Kit.new("Frame", {
		Name = "Holder",
		Parent = gui,
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(WIDE, TALL),
		BackgroundTransparency = 1,
		Visible = false,
	}, { Kit.scale() })
	local button = Kit.new("TextButton", { Name = "Open", Parent = holder, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }) :: TextButton
	Kit.press(button, press)

	local middle = UDim2.new(0.5, 0, 0, TOP + DISC / 2)
	rays = Shiny.art(
		button,
		"rays",
		Color3.fromRGB(255, 226, 120),
		0.45,
		{ AnchorPoint = Vector2.new(0.5, 0.5), Position = middle, Size = UDim2.fromOffset(WIDE + 24, WIDE + 24), ZIndex = 1 }
	)
	disc = Kit.new("Frame", {
		Name = "Disc",
		Parent = button,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = middle,
		Size = UDim2.fromOffset(DISC, DISC),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 2,
	}, { Kit.corner(DISC), Kit.stroke(Shiny.Black, 3), Shiny.blend({ Color3.fromRGB(110, 226, 255), Color3.fromRGB(16, 74, 206) }) }) :: Frame
	local rim = Kit.stroke(Color3.new(1, 1, 1), 4)
	Shiny.blend(Shiny.Gold).Parent = rim
	Kit.new("Frame", {
		Name = "Rim",
		Parent = disc,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(5, 5),
		Size = UDim2.new(1, -10, 1, -10),
		ZIndex = 2,
	}, { Kit.corner(DISC), rim })
	Kit.icon(disc, "cash", 4, 58, 50, { ZIndex = 6 })
	Kit.icon(disc, "double", 64, 58, 50, { ZIndex = 6 })

	price = Shiny.text(button, "", 0, 0, WIDE, 23, { Name = "Price", TextXAlignment = CENTRE, ZIndex = 8, Line = 3 })
	Shiny.text(button, ITEM.name, 0, 118, WIDE, 26, { Name = "Title", TextXAlignment = CENTRE, ZIndex = 8, Line = 3.5 })
	local gets =
		Shiny.text(button, `{Format.money(ITEM.cash or 0)} + 2x cash`, 0, 147, WIDE, 17, { Name = "Gets", TextXAlignment = CENTRE, ZIndex = 8, Line = 2.5 })
	Shiny.blend(Shiny.Gold).Parent = gets
	if not Kit.touch then
		Kit.key(button, KEY.Name, 24, { Position = UDim2.fromOffset(18, 14), ZIndex = 8 })
	end

	-- just above the speedometer, and on a computer above the streak and the bonus for friends when they are there
	local size = 1
	local function place()
		local p, friends = Store.get("Profile"), Store.get("Friends")
		local extras = if friends and #friends.names > 0 then 122 elseif p and p.streak > 1 then 94 else 0
		local up = if Kit.touch then 14 + 392 * size else 34 + (214 + extras) * size
		local at = UDim2.new(1, if Kit.touch then -10 else -22, 1, -math.floor(up))
		if at ~= rest then
			rest = at
			holder.Position = if shown then rest else away()
		end
	end
	Kit.onLayout(function(_, scale)
		size = scale
		place()
	end)
	Store.on("Profile", place)
	Store.on("Friends", place)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and shown and input.KeyCode == KEY then
			Audio.play("Click")
			press()
		end
	end)

	task.spawn(function()
		local still, beat = 0, 0
		while true do
			local passed = task.wait(0.1)
			local speed = if DriveController.ride then math.abs(DriveController.telemetry.forwardSpeed) else 0
			still = if speed < STILL then still + passed elseif speed > AWAY then 0 else still
			show(still >= WAIT and wanted())
			-- a small beat now and then, so it is noticed without flashing
			beat = if shown then beat + passed else 0
			if beat > 5 then
				beat = 0
				Kit.pop(disc, 1.1, 1, 0.6)
			end
		end
	end)
	game:GetService("RunService").Heartbeat:Connect(function(passed)
		if rays and holder.Visible then
			rays.Rotation = (rays.Rotation + passed * 14) % 360
		end
	end)
end

return StarterOffer
