--!strict
-- Showroom: compare and buy vehicles. The server re-checks price, ownership and location.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityData = require(Shared.CityData)
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local MonetizationConfig = require(Shared.MonetizationConfig)
local VehicleConfig = require(Shared.VehicleConfig)

local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Purchases = require(script.Parent.Parent.Purchases)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local Phone = require(script.Parent.Phone)
local Preview = require(script.Parent.Preview)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Dealership = {}
local panel: Frame
local selected = "DeliveryVan"
local BEST = { topSpeed = 200, accel = 104, brake = 186, grip = 232 }

-- What makes this car worth picking, in one line
local function perk(stats: any): string
	local parts = {}
	if stats.bonusFor then
		table.insert(parts, `+{math.floor(stats.bonusAmount * 100 + 0.5)}% on {DeliveryConfig.Types[stats.bonusFor].name} jobs`)
	end
	table.insert(parts, stats.character)
	return table.concat(parts, "  ·  ")
end

local function render()
	local p = Store.get("Profile")
	if not p or not panel.Visible then
		return
	end
	local left = panel:FindFirstChild("List") :: ScrollingFrame
	local right = panel:FindFirstChild("Detail") :: Frame
	Kit.clear(left)
	Kit.clear(right)
	for i, stats in VehicleConfig.List do
		local pass = stats.pass and MonetizationConfig.ByKey[stats.pass]
		local owned = p.owned[stats.id]
		if not pass or pass.id > 0 or owned then
			local active = stats.id == selected
			local row = Kit.new(
				"TextButton",
				{ Parent = left, LayoutOrder = i, Size = UDim2.fromOffset(200, 58), BackgroundColor3 = if active then C.raised else C.card },
				{ Kit.corner(12), Kit.stroke(if active then C.accent else C.line, if active then 2 else 1) }
			) :: TextButton
			Kit.label({ Parent = row, Text = stats.name, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(170, 20), TextSize = 16 })
			Kit.label({
				Parent = row,
				Text = if owned
					then "Owned"
					elseif pass then `{Purchases.price(pass)}  exclusive`
					elseif p.level < (stats.level or 1) then `🔒 Level {stats.level}  ·  {Format.money(stats.price)}`
					else Format.money(stats.price),
				Position = UDim2.fromOffset(14, 31),
				Size = UDim2.fromOffset(170, 16),
				TextSize = 13,
				TextColor3 = if owned
					then C.accent
					elseif pass then C.blue
					elseif p.cash >= stats.price and p.level >= (stats.level or 1) then C.amber
					else C.muted,
			})
			row.Activated:Connect(function()
				Audio.play("Click")
				Dealership.select(stats.id)
			end)
		end
	end

	local stats = VehicleConfig.ById[selected]
	local pass = stats.pass and MonetizationConfig.ByKey[stats.pass]
	local owned = p.owned[selected]
	Kit.new("Frame", { Parent = right, Size = UDim2.new(1, 0, 0, 176), BackgroundColor3 = C.card }, { Kit.corner(16) })
	Preview.create(right, selected, p.paints[selected], { Size = UDim2.new(1, 0, 0, 176), ZIndex = 2 }, true)
	Kit.label({ Parent = right, Text = stats.name, Position = UDim2.fromOffset(4, 184), Size = UDim2.new(0.6, 0, 0, 26), TextSize = 23, Font = Kit.Black })
	Kit.label({
		Parent = right,
		Text = stats.tagline,
		Position = UDim2.fromOffset(4, 210),
		Size = UDim2.new(1, 0, 0, 16),
		TextSize = 13,
		Font = Kit.Medium,
		TextColor3 = C.muted,
	})
	Kit.label({
		Parent = right,
		Text = `+{math.floor((stats.payBonus - 1) * 100 + 0.5)}% pay`,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 188),
		Size = UDim2.fromOffset(110, 20),
		TextSize = 16,
		TextColor3 = C.accent,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	for i, row in { { "Top speed", "topSpeed" }, { "Acceleration", "accel" }, { "Handling", "grip" }, { "Brakes", "brake" } } do
		local y = 214 + i * 23
		local value = (stats :: any)[row[2]]
		Kit.label({
			Parent = right,
			Text = row[1],
			Position = UDim2.fromOffset(4, y),
			Size = UDim2.fromOffset(100, 18),
			TextSize = 13,
			Font = Kit.Medium,
			TextColor3 = C.muted,
		})
		local _, fill = Kit.bar({ Parent = right, Position = UDim2.fromOffset(108, y + 5), Size = UDim2.new(1, -176, 0, 8) }, C.accent)
		fill.Size = UDim2.fromScale(math.clamp(value / BEST[row[2]], 0.05, 1), 1)
		Kit.label({
			Parent = right,
			Text = if i == 1 then `{math.floor(value * GameConfig.SpeedDisplayFactor)} mph` else "",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, y),
			Size = UDim2.fromOffset(60, 18),
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
	end

	Kit.label({
		Parent = right,
		Text = perk(stats),
		Position = UDim2.fromOffset(4, 330),
		Size = UDim2.new(1, -8, 0, 18),
		TextSize = 13,
		TextColor3 = C.amber,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local short = stats.price - p.cash
	local y = 358
	if owned then
		Kit.button({
			Parent = right,
			Text = if p.equipped == selected then "In use" else "Drive it",
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, 44),
			TextSize = 17,
			BackgroundColor3 = if p.equipped == selected then C.raised else C.accent,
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
			Size = UDim2.new(1, 0, 0, 44),
			TextSize = 17,
			BackgroundColor3 = C.blue,
		}, function()
			Purchases.buy(pass)
		end)
	elseif p.level < (stats.level or 1) then
		Kit.new("TextLabel", {
			Parent = right,
			BackgroundTransparency = 0,
			BackgroundColor3 = C.raised,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, 44),
			TextSize = 15,
			Text = `🔒 {Format.money(stats.price)}, unlocks at level {stats.level}`,
		}, { Kit.corner(10) })
	elseif short <= 0 then
		Kit.button(
			{ Parent = right, Text = `Buy for {Format.money(stats.price)}`, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 44), TextSize = 17 },
			function()
				local ok, message = Net.call("BuyVehicle", selected)
				if ok then
					Audio.play("Purchase")
					Toasts.notice(`{message} is yours!`, "Press Drive it to take it for a spin", "good")
				else
					Toasts.notice(tostring(message), nil, "warn")
				end
			end
		)
	else
		local average = if p.deliveries > 2 then math.max(120, p.earned / p.deliveries) else 200
		local pack = MonetizationConfig.packFor(short)
		Kit.new("TextLabel", {
			Parent = right,
			BackgroundTransparency = 0,
			BackgroundColor3 = C.raised,
			Position = UDim2.fromOffset(0, y),
			Size = if pack then UDim2.new(0.56, 0, 0, 44) else UDim2.new(1, 0, 0, 44),
			TextSize = 14,
			Text = `{Format.money(short)} to go` .. (if pack then "\n" else "  ·  ") .. `about {math.ceil(short / average)} deliveries`,
		}, { Kit.corner(10) })
		if pack then
			Kit.button({
				Parent = right,
				Text = `{pack.text} pack\n{Purchases.price(pack)}`,
				Position = UDim2.new(0.56, 8, 0, y),
				Size = UDim2.new(0.44, -8, 0, 44),
				TextSize = 13,
				BackgroundColor3 = C.blue,
			}, function()
				Purchases.buy(pack)
			end)
		end
	end
end

function Dealership.select(id: string)
	selected = id
	render()
end

-- The server only sells to somebody at the showroom, so the window closes once you have left
local function awayFromDealer(): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character.PrimaryPart
	local dealer = CityData.Points.dealer
	return root == nil or Vector2.new(root.Position.X - dealer.x, root.Position.Z - dealer.z).Magnitude > GameConfig.Dealership.BuyRadius
end

function Dealership.open()
	Phone.close()
	panel.Visible = true
	render()
end

function Dealership.close()
	panel.Visible = false
end

function Dealership.isOpen(): boolean
	return panel ~= nil and panel.Visible
end

function Dealership.start()
	local gui = Kit.screen("Dealership", 25)
	panel = Kit.new("Frame", {
		Name = "Showroom",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, if Kit.touch then 0 else 14),
		Size = UDim2.fromOffset(640, 490),
		BackgroundColor3 = C.bg,
		Visible = false,
		Active = true,
		Parent = gui,
	}, {
		Kit.corner(24),
		Kit.stroke(C.line, 2),
		Kit.scale(490),
		Kit.label({ Text = "Rush Motors", Position = UDim2.fromOffset(22, 16), Size = UDim2.fromOffset(300, 30), TextSize = 25, Font = Kit.Black }),
		Kit.new("Frame", { Name = "Detail", BackgroundTransparency = 1, Position = UDim2.fromOffset(248, 62), Size = UDim2.new(1, -270, 1, -80) }),
	})
	Kit.scroller({ Name = "List", Parent = panel, Position = UDim2.fromOffset(22, 62), Size = UDim2.new(0, 212, 1, -80) }, 8)
	Kit.button(
		{ Parent = panel, Text = "×", Position = UDim2.new(1, -56, 0, 14), Size = UDim2.fromOffset(36, 34), BackgroundColor3 = C.raised, TextSize = 25 },
		Dealership.close
	)
	Store.on("Profile", render)
	Store.on("OpenDealership", Dealership.open)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if panel.Visible and awayFromDealer() then
				Dealership.close()
			end
		end
	end)
end

return Dealership
