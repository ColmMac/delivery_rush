--!strict
-- Showroom: compare and buy vehicles. The server re-checks price, ownership and location.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)
local GoalConfig = require(Shared.GoalConfig)
local GameConfig = require(Shared.GameConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)
local VehicleConfig = require(Shared.VehicleConfig)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local Phone = require(script.Parent.Phone)
local Preview = require(script.Parent.Preview)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Dealership = {}
local window: Kit.Window
local list: ScrollingFrame
local detail: Frame
local selected = "DeliveryVan"
local TIERS = { C.raised, Color3.fromRGB(24, 158, 158), C.blue, C.purple, C.orange, C.red } -- the better the car, the hotter the colour
type Row = { button: TextButton, ring: UIStroke, price: TextLabel }
local rows: { [string]: Row } = {}

local function tierColor(tier: number): Color3
	return TIERS[math.clamp(tier, 1, #TIERS)]
end

local render: () -> ()
local function addRow(stats: VehicleConfig.VehicleStats, order: number): Row
	local ring = Kit.stroke(C.ink, 2.5)
	local button = Kit.new(
		"TextButton",
		{ Parent = list, LayoutOrder = order, Size = UDim2.fromOffset(196, 58), BackgroundColor3 = tierColor(stats.tier) },
		{ Kit.corner(14), Kit.shade(0.07), ring }
	) :: TextButton
	Kit.label({
		Parent = button,
		Text = stats.name,
		Position = UDim2.fromOffset(12, 5),
		Size = UDim2.fromOffset(174, 24),
		TextSize = 19,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local price = Kit.label({ Parent = button, Position = UDim2.fromOffset(12, 29), Size = UDim2.fromOffset(174, 20), TextSize = 16 })
	button.Activated:Connect(function()
		Audio.play("Click")
		selected = stats.id
		render()
	end)
	return { button = button, ring = ring, price = price }
end

render = function()
	local p = Store.get("Profile")
	if not p or not window.frame.Visible then
		return
	end
	local right = detail
	Kit.clear(right)
	for i, stats in VehicleConfig.List do
		local pass = stats.pass and MonetizationConfig.ByKey[stats.pass]
		local owned = p.owned[stats.id]
		if not pass or pass.id > 0 or owned then
			local row = rows[stats.id] or addRow(stats, i)
			rows[stats.id] = row
			local active = stats.id == selected
			row.ring.Color, row.ring.Thickness = if active then C.text else C.ink, if active then 3.5 else 2.5
			row.price.Text = if owned then "Owned" elseif pass then `{Purchases.price(pass)}  exclusive` else Format.money(stats.price)
			row.price.TextColor3 = if owned then C.muted elseif pass then C.amber elseif p.cash >= stats.price then C.cash else C.text
		end
	end

	local stats = VehicleConfig.ById[selected]
	local pass = stats.pass and MonetizationConfig.ByKey[stats.pass]
	local owned = p.owned[selected]
	local stage = Kit.block({ Parent = right, Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 0, 176), BackgroundColor3 = tierColor(stats.tier) })
	Preview.create(stage, selected, p.styles[selected], { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	Kit.label({
		Parent = stage,
		Text = `+{math.floor((stats.payBonus - 1) * 100 + 0.5)}% pay`,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(130, 24),
		TextSize = 21,
		TextColor3 = C.cash,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	})
	Kit.label({ Parent = right, Text = stats.name, Position = UDim2.fromOffset(4, 183), Size = UDim2.new(1, -8, 0, 28), TextSize = 26 })
	Kit.label({ Parent = right, Text = stats.tagline, Position = UDim2.fromOffset(4, 210), Size = UDim2.new(1, -8, 0, 18), TextSize = 15, TextColor3 = C.muted })
	for i, row in { { "Speed", "topSpeed", "gauge" }, { "Launch", "accel", "rocket" }, { "Grip", "grip", "tyre" }, { "Brakes", "brake", "brake" } } do
		local x, y = (i - 1) % 2 * 0.5, 236 + (i - 1) // 2 * 34
		local value = (stats :: any)[row[2]]
		local bar, fill = Kit.bar({ Parent = right, Position = UDim2.new(x, 3, 0, y), Size = UDim2.new(0.5, -9, 0, 26) }, C.blue)
		fill.Size = UDim2.fromScale(math.clamp(value / (VehicleConfig.Best :: any)[row[2]], 0.05, 1), 1)
		Kit.label({ Parent = bar, Text = row[1], Position = UDim2.fromOffset(38, 0), Size = UDim2.fromScale(0.7, 1), TextSize = 16, ZIndex = 3 })
		Kit.icon(bar, row[3], 2, -4, 34, { ZIndex = 4 })
		if i == 1 then
			Kit.label({
				Parent = bar,
				Text = `{math.floor(value * GameConfig.SpeedDisplayFactor)} mph`,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -8, 0, 0),
				Size = UDim2.fromScale(0.5, 1),
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 3,
			})
		end
	end

	local short = stats.price - p.cash
	local y = 312
	if owned then
		Kit.button({
			Parent = right,
			Text = if p.equipped == selected then "In use" else "Drive it",
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, 56),
			TextSize = 25,
			BackgroundColor3 = if p.equipped == selected then C.raised else C.blue,
		}, function()
			if Store.get("Profile").equipped ~= selected then
				local ok, message = Net.call("SpawnVehicle", selected)
				if ok then
					Dealership.close()
				else
					Toasts.notice(tostring(message), nil, "warn")
				end
			end
		end)
	elseif pass then
		Kit.button({
			Parent = right,
			Text = `Get the pass   {Purchases.price(pass)}`,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, 56),
			TextSize = 25,
			BackgroundColor3 = C.accent,
		}, function()
			Purchases.buy(pass)
		end)
	elseif short <= 0 then
		Kit.button(
			{ Parent = right, Text = `Buy for {Format.money(stats.price)}`, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 56), TextSize = 25 },
			function()
				local ok, message = Net.call("BuyVehicle", selected)
				if ok then
					Audio.play("Purchase")
					Kit.burst(window.frame)
					Toasts.notice(`{message} is yours!`, "Press Drive it to take it for a spin", "good")
				else
					Toasts.notice(tostring(message), nil, "warn")
				end
			end
		)
	else
		local average = if p.deliveries > 2 then math.max(120, p.earned / p.deliveries) else 200
		local pack = MonetizationConfig.packFor(short)
		local bar, fill =
			Kit.bar({ Parent = right, Position = UDim2.fromOffset(0, y), Size = if pack then UDim2.new(0.56, 0, 0, 56) else UDim2.new(1, 0, 0, 56) }, C.accent)
		fill.Size = UDim2.fromScale(math.clamp(p.cash / stats.price, 0.04, 1), 1)
		Kit.label({
			Parent = bar,
			Text = `{Format.money(short)} to go\nabout {math.ceil(short / average)} deliveries`,
			Size = UDim2.fromScale(1, 1),
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		})
		if pack then
			Kit.button({
				Parent = right,
				Text = `{pack.text} pack\n{Purchases.price(pack)}`,
				Position = UDim2.new(0.56, 10, 0, y),
				Size = UDim2.new(0.44, -10, 0, 56),
				TextSize = 17,
				BackgroundColor3 = C.accent,
			}, function()
				Purchases.buy(pack)
			end)
		end
	end
end

function Dealership.open()
	Phone.close()
	if window.frame.Visible then
		return
	end
	-- show the best car they can buy right now, or the next one to save for
	local p = Store.get("Profile")
	if p then
		local best = GoalConfig.nextCar(p)
		for _, stats in VehicleConfig.List do
			if not stats.pass and not p.owned[stats.id] and stats.price <= p.cash and (not best or stats.price > best.price) then
				best = stats
			end
		end
		selected = if best then best.id else selected
	end
	window.open()
	Kit.panel("Showroom", true)
	render()
	-- driving away is a clear "no thanks"
	task.spawn(function()
		while window.frame.Visible and math.abs(DriveController.telemetry.forwardSpeed) < 15 do
			task.wait(0.1)
		end
		Dealership.close()
	end)
end

function Dealership.close()
	window.close()
	Kit.panel("Showroom", false)
end

function Dealership.start()
	window = Kit.window(Kit.screen("Dealership", 25), "Showroom", C.orange, "flag", function()
		Dealership.close()
	end)
	window.title.Text = "Rush Motors"
	list = Kit.scroller({ Name = "List", Parent = window.body, Size = UDim2.new(0, 212, 1, 0) }, 8)
	detail = Kit.new(
		"Frame",
		{ Name = "Detail", Parent = window.body, BackgroundTransparency = 1, Position = UDim2.fromOffset(222, 0), Size = UDim2.new(1, -225, 1, 0) }
	)
	local wallet = Kit.label({
		Parent = window.frame,
		Name = "Cash",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -56, 0, 8),
		Size = UDim2.fromOffset(220, 42),
		TextSize = 27,
		TextColor3 = C.cash,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
	})
	Kit.tag(wallet, "cash", 40)
	Store.on("Profile", function(p)
		wallet.Text = Format.money(p.cash)
	end)
	Store.on("Profile", render)
	Store.on("OpenDealership", Dealership.open)
	Store.on("PhoneOpen", function(phoneOpen)
		if phoneOpen and window.frame.Visible then
			Dealership.close()
		end
	end)
end

return Dealership
