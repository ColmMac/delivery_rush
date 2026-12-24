--!strict
--[[
	The daily calendar: eight cards in a row, the two big days taller and marked, one button to claim today's.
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
local Kit = require(script.Parent.Plate)
local Preview = require(script.Parent.Preview)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local DailyRewards = {}

local WIDE, TALL, HEAD = 1260, 600, 78
local SMALL, BIG, GAP = 132, 172, 11
local TOP, HEIGHT, RISE = 156, 312, 28 -- where the cards start, how tall they are, how far the big days stick out
local gui: ScreenGui
local stage: Frame -- everything, at the size the layout was drawn for
local scale: UIScale
local open = false
local offered = false -- already shown by itself once since joining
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
	local last = day == #r.daily
	local w, rise = if reward.big then BIG else SMALL, if reward.big then RISE else 0
	local rim = if last then C.amber elseif reward.big then C.blue elseif ready then C.orange else C.edge
	local frame = Kit.block({
		Name = `Day{day}`,
		Parent = stage,
		Position = UDim2.fromOffset(x, TOP - rise),
		Size = UDim2.fromOffset(w, HEIGHT + rise),
		BackgroundColor3 = if reward.claimed then C.night else C.card,
	}, { rim = if ready then C.orange else rim, cut = 20 })
	if reward.big then
		Kit.badge({
			Parent = frame,
			Text = if last then "JACKPOT" else "BIG REWARD",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, -3),
			Size = UDim2.fromOffset(w - 22, 32),
			ZIndex = 5,
		}, rim, 20)
	end
	local title = center(frame, `DAY {day}`, 18 + rise / 4, 32, if reward.big then 31 else 26, if reward.claimed then C.muted else C.text)
	title.FontFace = Kit.Heavy
	Kit.outline(title, 2)

	local big = if reward.big then 128 else 100
	local middle = 58 + rise + 50
	local picture = Kit.new("Frame", {
		Name = "Picture",
		Parent = frame,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, middle),
		Size = UDim2.fromOffset(w - 6, big),
	})
	if reward.car then
		Preview.create(picture, reward.car, nil, { Size = UDim2.fromScale(1, 1) })
	else
		Kit.icon(picture, reward.icon or "gift", 0, 0, big, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ImageTransparency = if reward.claimed then 0.6 else 0,
		})
	end

	-- the prize in the biggest letters, then what comes with it
	local main, extra = "", ""
	if reward.car then
		main, extra = VehicleConfig.ById[reward.car].name:upper(), `+ {Format.money(reward.cash)}`
	elseif reward.cash > 0 then
		main = Format.money(reward.cash)
		extra = if reward.boost > 0 then `+ x2 CASH {reward.boost}M` else ""
	else
		main, extra = "x2 CASH", `{reward.boost} MINUTES`
	end
	local low = 176 + rise
	local prize = center(frame, main, low, 34, if reward.big then 29 else 26, if reward.claimed then C.muted elseif reward.car then C.amber else C.cash)
	prize.FontFace = Kit.Heavy
	Kit.outline(prize, 2)
	if extra ~= "" then
		center(frame, extra, low + 35, 24, 18, if reward.claimed then C.muted elseif reward.car then C.cash else C.purple)
	end
	if reward.claimed then
		Kit.icon(frame, "check", 0, 0, 62, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, middle), ZIndex = 5 })
		center(frame, "CLAIMED", HEIGHT + rise - 48, 26, 20, C.muted)
	elseif today then
		local word = center(frame, if ready then "TODAY!" else "TOMORROW", HEIGHT + rise - 50, 30, if ready then 27 else 20, C.orange)
		word.FontFace = Kit.Heavy
	end
	if ready then
		Kit.pop(frame, 0.9, 1, 0.5)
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
	local slot = r.dailySlot
	local prize = r.daily[slot]
	local ok, message = Net.call("ClaimDaily")
	claiming = false
	if ok then
		Audio.play(if prize.big then "Fanfare" else "Purchase")
		Kit.burst(stage)
		local claimed = stage:FindFirstChild(`Day{slot}`)
		if claimed then
			Kit.pop(claimed :: GuiObject, 1.18, 1, 0.5)
		end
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
	local panel = Kit.block(
		{ Name = "Panel", Parent = stage, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, Active = true, ZIndex = 0 },
		{ rim = C.orange }
	)
	Kit.header(panel, "gift", "Daily rewards", HEAD, DailyRewards.close)
	local total = -GAP
	for _, reward in r.daily do
		total += (if reward.big then BIG else SMALL) + GAP
	end
	local x = (WIDE - total) / 2
	for day, reward in r.daily do
		card(reward, day, x, r)
		x += (if reward.big then BIG else SMALL) + GAP
	end
	Kit.label({
		Parent = stage,
		Text = `Come back any day, your place is kept.\nDay {#r.daily} is the jackpot!`,
		Position = UDim2.fromOffset(34, TOP + HEIGHT + 24),
		Size = UDim2.fromOffset(380, 84),
		TextSize = 21,
		TextWrapped = true,
		TextColor3 = C.muted,
		ZIndex = 3,
	})
	Kit.button({
		Name = "ClaimDaily",
		Parent = stage,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(WIDE / 2, TOP + HEIGHT + 24),
		Size = UDim2.fromOffset(420, 84),
		Text = if r.dailyClaimable then `Claim day {r.dailySlot}` else "See you tomorrow",
		TextSize = if r.dailyClaimable then 48 else 34,
		BackgroundColor3 = if r.dailyClaimable then C.accent else C.raised,
		ZIndex = 3,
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
	require(script.Parent.Results).close()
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
	local after = whenClosed
	whenClosed = nil
	if after then
		after()
	end
end

function DailyRewards.start()
	gui = Kit.screen("DailyRewards", 23)
	gui.Enabled = false
	Kit.shade(gui)
	stage = Kit.new("Frame", {
		Name = "Stage",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDE, TALL),
	})
	scale = Kit.scale()
	scale.Parent = stage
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
		Kit.setRest(scale, math.clamp(math.min((size.X - 40) / WIDE, (size.Y - 60) / TALL), 0.35, 1.3))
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
