--!strict
-- First few minutes: a four-step checklist until the first drop-off, then a small "next car" goal.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)
local GameConfig = require(Shared.GameConfig)
local VehicleConfig = require(Shared.VehicleConfig)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local PaceMeter = require(script.Parent.PaceMeter)
local Phone = require(script.Parent.Phone)
local C = Kit.Color

local Onboarding = {}
local STEPS = { "Get in your car", "Accept a delivery", "Collect the parcel", "Drop it off" }

-- Which step a brand new player is on; 5 = finished
function Onboarding.step(delivery: any, driving: boolean, reached: number): number
	if delivery then
		return if delivery.stage == "ToPickup" then 3 else 4
	end
	return if driving or reached > 1 then 2 else 1 -- getting out for a moment is not a step back
end

-- The car to save up for: the cheapest one dearer than anything you have bought
function Onboarding.goal(profile: any): VehicleConfig.VehicleStats?
	local best, goal = 0, nil
	for _, stats in VehicleConfig.List do
		if profile.owned[stats.id] and not stats.pass then
			best = math.max(best, stats.price)
		end
	end
	for _, stats in VehicleConfig.List do
		if not stats.pass and not profile.owned[stats.id] and stats.price > best and (not goal or stats.price < goal.price) then
			goal = stats
		end
	end
	return goal
end

function Onboarding.start()
	local gui = Kit.screen("Onboarding", 9)

	local card = Kit.new("Frame", {
		Name = "FirstShift",
		Size = UDim2.fromOffset(236, if Kit.touch then 58 else 146),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = 0.12,
		Visible = false,
		Parent = gui,
	}, { Kit.corner(14), Kit.stroke(C.accent, 1.5, 0.3), Kit.scale() })
	Kit.label({ Parent = card, Text = "Your first shift", Position = UDim2.fromOffset(14, 9), Size = UDim2.fromOffset(130, 18), TextSize = 15 })
	Kit.label({
		Parent = card,
		Text = `+{Format.money(GameConfig.FirstDeliveryBonus)}`,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 9),
		Size = UDim2.fromOffset(80, 18),
		TextSize = 15,
		TextColor3 = C.accent,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local rows: { TextLabel } = {}
	for i = 1, if Kit.touch then 1 else #STEPS do
		rows[i] = Kit.label({
			Parent = card,
			Text = STEPS[i],
			Position = UDim2.fromOffset(14, 10 + i * 25 - (if Kit.touch then 3 else 0)),
			Size = UDim2.new(1, -28, 0, 20),
			TextSize = 14,
			Font = Kit.Medium,
		})
	end

	local goalPill = Kit.new("TextButton", {
		Name = "NextCar",
		Text = "",
		AutoButtonColor = true,
		Size = UDim2.fromOffset(236, 52),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = 0.12,
		Visible = false,
		Parent = gui,
	}, { Kit.corner(14), Kit.scale() }) :: TextButton
	local goalStroke = Kit.stroke(C.accent, 1.5, 1)
	goalStroke.Parent = goalPill
	local goalName = Kit.label({
		Parent = goalPill,
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -106, 0, 18),
		TextSize = 14,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local goalLeft = Kit.label({
		Parent = goalPill,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 9),
		Size = UDim2.fromOffset(100, 16),
		TextSize = 12,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local _, goalFill = Kit.bar({ Parent = goalPill, Position = UDim2.fromOffset(14, 35), Size = UDim2.new(1, -28, 0, 6) }, C.accent)
	Kit.onResize(function(f, view)
		if Kit.touch then
			-- under the delivery card: the minimap and steering own the left edge
			local below = UDim2.new(0.5, 0, 0, view.centre + (72 + PaceMeter.Height) * f + 8)
			card.AnchorPoint, goalPill.AnchorPoint = Vector2.new(0.5, 0), Vector2.new(0.5, 0)
			card.Position, goalPill.Position = below, below
		else
			local under = UDim2.fromOffset(14, view.bar + 4 + 164 * f) -- wallet, town event and shift come first
			card.Position, goalPill.Position = under, under
		end
	end)

	local ready = false
	local function visitDealer()
		if goalPill.Visible and ready then
			Audio.play("Click")
			Navigator.toDealership()
		end
	end
	goalPill.Activated:Connect(visitDealer)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.N then
			visitDealer()
		end
	end)

	local reached, wait = 1, 0
	RunService.Heartbeat:Connect(function(dt)
		wait -= dt
		if wait > 0 then
			return
		end
		wait = 0.2
		local profile, delivery = Store.get("Profile"), Store.get("Delivery")
		if not profile then
			return
		end
		local novice = profile.deliveries == 0
		card.Visible = novice and not Phone.isOpen()
		if novice then
			local step = Onboarding.step(delivery, DriveController.ride ~= nil, reached)
			if step > reached then
				Audio.play("Notify")
			end
			reached = step
			if Kit.touch then
				rows[1].Text = `{step} of {#STEPS}  ·  {STEPS[step]}`
			else
				for i, row in rows do
					row.Text = (if i < step then "✓  " else `{i}.  `) .. STEPS[i]
					row.TextColor3 = if i == step then C.text elseif i < step then C.accent else C.muted
				end
			end
		end

		local goal = not novice and not delivery and not Phone.isOpen() and Onboarding.goal(profile) or nil
		goalPill.Visible = goal ~= nil and Navigator.target == nil
		if goal then
			local locked = goal.level ~= nil and profile.level < goal.level
			ready = profile.cash >= goal.price and not locked
			goalName.Text = if ready then `Buy {goal.name}` else `Next: {goal.name}`
			goalLeft.Text = if ready
				then (if Kit.device() == "keys" then "Press N" else "Show me")
				elseif profile.cash >= goal.price then `at level {goal.level}`
				else `{Format.money(goal.price - profile.cash)} to go`
			goalLeft.TextColor3 = if ready then C.accent else C.muted
			goalStroke.Transparency = if ready then 0.1 else 1
			goalFill.Size = UDim2.fromScale(math.clamp(profile.cash / goal.price, 0, 1), 1)
		end
	end)
end

return Onboarding
