--!strict
-- "TAKEDOWN" slammed across the screen, who it was and what it paid, as it is in the racers it is taken from. It keeps to
-- the upper half, over the road that has already been read, and is gone in under two seconds. What is read in the same
-- place (the raiders panel in Hud, the prize in Race) makes way for it while "TakedownShown" is set.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage:WaitForChild("Shared").Format)

local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local C = Kit.Color

local TakedownBanner = {}
local STAY = 1.5
local WIDE, TALL = 640, 128

function TakedownBanner.start()
	local gui = Kit.screen("Takedown", 16)
	local place = Kit.new("Frame", {
		Name = "Place",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.34),
		Size = UDim2.fromOffset(WIDE, TALL),
		BackgroundTransparency = 1,
		Rotation = -3,
		Visible = false,
	}, { Kit.scale() })
	if Kit.touch then -- on a phone it would cover the time left for the delivery, so it starts where Hud has the raiders panel
		Kit.onLayout(function(inset, scale)
			local camera = Workspace.CurrentCamera
			local third = if camera then camera.ViewportSize.Y * 0.34 else 0
			local top, size = Kit.trackPlace(inset, scale)
			place.Position = UDim2.new(0.5, 0, 0, math.max(third, top + 110 * size + TALL / 2 * scale))
		end)
	end
	-- a slash of colour that shoots out from the middle behind the words
	local slash = Kit.new("Frame", {
		Name = "Slash",
		Parent = place,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(WIDE / 2, 44),
		Size = UDim2.fromOffset(WIDE, 58),
		BackgroundColor3 = C.red,
	}, {
		Kit.new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, 0.15),
				NumberSequenceKeypoint.new(0.75, 0.15),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	local big = Kit.label({
		Name = "Big",
		Parent = place,
		Font = Kit.Black,
		Outline = 4,
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 0, 76),
		TextSize = 74,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	Kit.new("UIGradient", { Parent = big, Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), C.amber) })
	local small = Kit.label({
		Name = "Small",
		Parent = place,
		Font = Kit.Black,
		Outline = 2.5,
		RichText = true,
		Position = UDim2.fromOffset(0, 84),
		Size = UDim2.new(1, 0, 0, 34),
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})

	local turn = 0
	local who, cash = "", 0
	local function write()
		small.Text = who .. (if cash > 0 then `  <font color="#{C.cash:ToHex()}">+{Format.money(cash)}</font>` else "")
	end
	Store.on("TakedownLanded", function(landed)
		turn += 1
		local mine = turn
		who, cash = (landed.name:upper():gsub("[<>&]", "")), 0
		big.Text = if landed.chain > 1 then `TAKEDOWN x{landed.chain}` else "TAKEDOWN"
		write()
		place.Visible = true
		Store.set("TakedownShown", true)
		Kit.pop(place, 2.1, 1, 0.22)
		slash.Size = UDim2.fromOffset(40, 58)
		Kit.tween(slash, 0.35, { Size = UDim2.fromOffset(WIDE, 58) })
		task.wait(STAY)
		if mine ~= turn then
			return
		end
		Kit.tween(slash, 0.18, { Size = UDim2.fromOffset(WIDE * 1.4, 2) })
		Kit.pop(place, nil, 0, 0.2)
		task.wait(0.2)
		if mine == turn then
			place.Visible = false
			Store.set("TakedownShown", false)
		end
	end)
	-- the server says what it was worth
	Store.on("Takedown", function(told)
		if told.by == Players.LocalPlayer.UserId and (told.cash or 0) > 0 and place.Visible then
			cash = told.cash
			write()
		end
	end)
end

return TakedownBanner
