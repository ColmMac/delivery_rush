--!strict
--[[
	The daily calendar, full screen: eight cards in a row, the big days in gold, one button to claim today's.
	Missing a day never costs anything; the calendar waits (see QuestService).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)
local TutorialConfig = require(Shared.TutorialConfig)
local VehicleConfig = require(Shared.VehicleConfig)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Kit)
local Preview = require(script.Parent.Preview)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local DailyRewards = {}

local GOLD = Color3.fromRGB(255, 200, 60)
local SMALL, BIG, HEIGHT, GAP = 128, 172, 300, 10
local gui: ScreenGui
local stage: Frame -- everything, at the size the layout was drawn for
local scale: UIScale
local open = false
local offered = false -- already shown by itself once since joining
local restore: (() -> ())? = nil
local whenClosed: (() -> ())? = nil

local function center(parent: Instance, text: string, y: number, height: number, size: number, color: Color3): TextLabel
	return Kit.label({
		Parent = parent,
		Text = text,
		Position = UDim2.fromOffset(6, y),
		Size = UDim2.new(1, -12, 0, height),
		TextSize = size,
		TextColor3 = color,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
end

local function card(reward: any, day: number, x: number, r: any)
	local today = day == r.dailySlot
	local ready = today and r.dailyClaimable
	local w = if reward.big then BIG else SMALL
	local frame = Kit.new("Frame", {
		Name = `Day{day}`,
		Parent = stage,
		Position = UDim2.fromOffset(x, 170),
		Size = UDim2.fromOffset(w, HEIGHT),
		BackgroundColor3 = if reward.big then Color3.fromRGB(62, 50, 26) else Color3.fromRGB(34, 38, 52),
		BackgroundTransparency = if reward.claimed then 0.45 else 0.05,
	}, {
		Kit.corner(20),
		Kit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.72, 0.72, 0.78)) }),
		Kit.stroke(if ready or reward.big then GOLD else C.steel, if ready then 5 elseif reward.big then 3 else 1.5, if reward.claimed then 0.5 else 0),
	})
	Kit.label({
		Parent = frame,
		Text = `DAY {day}`,
		Position = UDim2.fromOffset(14, 12),
		Size = UDim2.fromOffset(80, 20),
		TextSize = 17,
		TextColor3 = if ready then GOLD else C.muted,
	})
	if reward.big then
		Kit.new(
			"Frame",
			{ Parent = frame, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(48, 24), BackgroundColor3 = GOLD },
			{
				Kit.corner(8),
				Kit.label({
					Text = "BIG",
					Outline = false,
					TextColor3 = C.night,
					TextSize = 15,
					Size = UDim2.fromScale(1, 1),
					TextXAlignment = Enum.TextXAlignment.Center,
				}),
			}
		)
	end

	local picture =
		Kit.new("Frame", { Name = "Picture", Parent = frame, BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 46), Size = UDim2.new(1, -8, 0, 128) })
	if reward.car then
		Preview.create(picture, reward.car, nil, { Size = UDim2.new(1, 8, 1, 8), Position = UDim2.fromOffset(-4, 0) })
	else
		local size = if reward.big then 124 else 104
		Kit.icon(picture, reward.icon or "gift", 0, 0, size, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ImageTransparency = if reward.claimed then 0.5 else 0,
		})
	end

	local name, line, extra = reward.name or "", "", ""
	if reward.car then
		name, line = VehicleConfig.ById[reward.car].name, "YOURS TO KEEP"
		extra = `+ {Format.money(reward.cash)}`
	elseif reward.icon == "car" then -- already has the car
		name, line = Format.money(reward.cash), "INSTEAD OF THE CAR"
	elseif reward.cash > 0 then
		line = Format.money(reward.cash)
		extra = if reward.boost > 0 then `+ 2x cash, {reward.boost} min` else ""
	else
		line = `2x for {reward.boost} minutes`
	end
	center(frame, name, 178, 48, if reward.big then 23 else 19, if reward.claimed then C.muted else C.text)
	center(frame, line, 228, 22, if reward.big then 18 else 16, if reward.claimed then C.muted else C.amber)
	if extra ~= "" then
		center(frame, extra, 252, 22, 16, C.cash)
	end
	if reward.claimed then
		Kit.icon(frame, "check", 0, 0, 62, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 112), ZIndex = 5 })
	end
	if ready then
		Kit.pop(frame, 0.94, 1, 0.5)
	end
end

local claiming = false
local function claim()
	if claiming then
		return
	end
	local r = Store.get("Rewards")
	if not r or not r.dailyClaimable then
		DailyRewards.close()
		return
	end
	claiming = true
	local prize = r.daily[r.dailySlot]
	local ok, message = Net.call("ClaimDaily")
	claiming = false
	if ok then
		Audio.play(if prize.big then "Fanfare" else "Purchase")
		Kit.burst(stage)
		if prize.car then
			Toasts.notice(`{VehicleConfig.ById[prize.car].name} is yours!`, "It is waiting in your garage", "good")
		end
	elseif message then
		Toasts.notice(tostring(message), nil, "warn")
	end
end

local function render()
	local r = Store.get("Rewards")
	if not open or not r then
		return
	end
	Kit.clear(stage)
	local total = -GAP
	for _, reward in r.daily do
		total += (if reward.big then BIG else SMALL) + GAP
	end
	local middle = { TextXAlignment = Enum.TextXAlignment.Center }
	local function line(text: string, y: number, size: number, color: Color3)
		Kit.label({
			Parent = stage,
			Text = text,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, size + 8),
			TextSize = size,
			TextColor3 = color,
			TextXAlignment = middle.TextXAlignment,
		})
	end
	line(`DAILY REWARDS  ·  DAY {r.dailySlot} OF {#r.daily}`, 14, 18, C.amber)
	line("COME BACK EVERY DAY", 38, 58, C.text)
	line("Days 2 and 8 are the big ones. Miss a day and the calendar just waits for you.", 112, 19, C.muted)
	local x = (stage.Size.X.Offset - total) / 2
	for day, reward in r.daily do
		card(reward, day, x, r)
		x += (if reward.big then BIG else SMALL) + GAP
	end
	Kit.button({
		Name = "ClaimDaily",
		Parent = stage,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 496),
		Size = UDim2.fromOffset(430, 74),
		Radius = 20,
		Text = if r.dailyClaimable then `CLAIM DAY {r.dailySlot}` else "SEE YOU TOMORROW",
		TextSize = 32,
		TextColor3 = if r.dailyClaimable then C.night else C.text,
		BackgroundColor3 = if r.dailyClaimable then GOLD else C.slate,
	}, claim)
end

function DailyRewards.isOpen(): boolean
	return open
end

function DailyRewards.open(after: (() -> ())?)
	if open or not Store.get("Rewards") or Store.get("Cutscene") or Store.get("GarageOpen") then
		return
	end
	open, offered, whenClosed = true, true, after
	restore = Kit.hideScreens(gui, { "Toasts", "Coach" })
	gui.Enabled = true
	Kit.panel("DailyRewards", true)
	render()
	Kit.pop(stage, 0.92, 1, 0.35)
end

function DailyRewards.close()
	if not open then
		return
	end
	open = false
	gui.Enabled = false
	Kit.panel("DailyRewards", false)
	if restore then
		restore()
		restore = nil
	end
	local after = whenClosed
	whenClosed = nil
	if after then
		after()
	end
end

function DailyRewards.start()
	gui = Kit.screen("DailyRewards", 23)
	gui.Enabled = false
	-- a button, so clicks do not reach the game behind it
	Kit.new("TextButton", {
		Name = "Shade",
		Parent = gui,
		Position = UDim2.fromOffset(-Kit.Bleed, 0),
		Size = UDim2.new(1, Kit.Bleed * 2, 1, 0),
		BackgroundColor3 = Color3.fromRGB(12, 14, 22),
		BackgroundTransparency = 0.14,
		ZIndex = 0,
	})
	stage = Kit.new("Frame", {
		Name = "Stage",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 10),
		Size = UDim2.fromOffset(1220, 590),
	})
	scale = Kit.scale()
	scale.Parent = stage
	local shut = Kit.button({
		Name = "Close",
		Parent = gui,
		Text = "X",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -22, 0, 22),
		Size = UDim2.fromOffset(58, 56),
		BackgroundColor3 = C.red,
		TextSize = 30,
		Radius = 16,
		ZIndex = 5,
	}, DailyRewards.close)
	Kit.scale().Parent = shut
	Store.on("Rewards", function(r)
		render()
		-- once per visit, and never over the top of someone who is driving or still learning
		local p = Store.get("Profile")
		if not offered and p and r.dailyClaimable and p.deliveries >= TutorialConfig.MenuAfter.Rewards then
			offered = true
			task.delay(2.5, function()
				local now = Store.get("Rewards")
				if now and now.dailyClaimable and not DriveController.ride and not Kit.panelOpen() then
					DailyRewards.open()
				end
			end)
		end
	end)
	local function fit()
		local camera = Workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		Kit.setRest(scale, math.clamp(math.min((size.X - 24) / 1220, (size.Y - 24) / 610), 0.35, 1.3))
	end
	Kit.onLayout(fit)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not open or processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA then
			claim()
		elseif input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.ButtonB then
			DailyRewards.close()
		end
	end)
end

return DailyRewards
