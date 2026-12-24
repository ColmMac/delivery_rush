--!strict
--[[
	The raiders got the parcel. A red flash, a dark band across the screen, and a masked face that snatches the box and
	runs off with it, leaving the words behind him. Then the streak burns out.
	It never takes the controls, and is gone by itself after a few seconds.
]]
local Audio = require(script.Parent.Parent.Audio)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local C = Kit.Color

type News = { grabbed: boolean, streak: number }

local Stolen = {}
local BAND, WIDE = 176, 760
local STAYS = 3.9 -- seconds until it leaves
local gui: ScreenGui
local visit = 0

function Stolen.show(news: News)
	visit += 1
	local mine = visit
	Kit.clear(gui)
	gui.Enabled = true

	local flash = Kit.new("Frame", {
		Name = "Flash",
		Parent = gui,
		Position = UDim2.fromOffset(-Kit.Bleed, 0),
		Size = UDim2.new(1, Kit.Bleed * 2, 1, 0),
		BackgroundColor3 = C.red,
		BackgroundTransparency = 0.35,
	})
	-- the stage is scaled to the screen; the band on it is far wider than any screen
	local stage = Kit.new("Frame", {
		Name = "Stage",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(WIDE, BAND),
		BackgroundTransparency = 1,
		Rotation = -3,
	}, { Kit.scale() })
	local band = Kit.new("Frame", {
		Name = "Band",
		Parent = stage,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, -4200, 0, 0),
		Size = UDim2.fromOffset(4000, BAND),
		BackgroundColor3 = C.black,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
	})
	for i, y in { 0, BAND - 6 } do
		Kit.new("Frame", {
			Name = `Edge{i}`,
			Parent = band,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, 6),
			BackgroundColor3 = C.red,
			BorderSizePixel = 0,
		})
	end

	local title = Kit.label({
		Name = "Title",
		Parent = stage,
		Text = "DELIVERY STOLEN!",
		Font = Kit.Black,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 68),
		Size = UDim2.fromOffset(WIDE, 80),
		TextSize = 82,
		TextXAlignment = Enum.TextXAlignment.Center,
		Outline = 4,
		Visible = false,
		ZIndex = 3,
	})
	local reason = Kit.label({
		Name = "Reason",
		Parent = stage,
		Text = if news.grabbed then "They grabbed it right out of your car" else "They shot up your car",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 118),
		Size = UDim2.fromOffset(WIDE, 28),
		TextSize = 24,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 3,
	})
	local lost = Kit.block({
		Name = "Streak",
		Parent = stage,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, BAND + 12),
		Size = UDim2.fromOffset(290, 54),
		BackgroundColor3 = C.bg,
		Visible = false,
		ZIndex = 3,
	}, { rim = C.amber })
	local flame = Kit.icon(lost, "flame", 18, 9, 36)
	local count = Kit.label({
		Parent = lost,
		Text = `STREAK x{news.streak}`,
		Font = Kit.Black,
		Position = UDim2.fromOffset(62, 0),
		Size = UDim2.new(1, -72, 1, 0),
		TextSize = 28,
		TextColor3 = C.amber,
	})

	local middle = Vector2.new(0.5, 0.5)
	local box = Kit.icon(stage, "box", 0, 0, 120, { AnchorPoint = middle, Position = UDim2.new(0.5, 0, 0, BAND / 2), ZIndex = 5, Visible = false })
	local thief = Kit.icon(stage, "raider", 0, 0, 132, { AnchorPoint = middle, Position = UDim2.new(0.5, -1500, 0, BAND / 2), ZIndex = 6 })

	-- false once another one has started
	local function pause(seconds: number): boolean
		task.wait(seconds)
		return visit == mine
	end

	Audio.play("Alarm")
	Kit.tween(flash, 0.7, { BackgroundTransparency = 0.72 })
	Kit.tween(band, 0.28, { Position = UDim2.new(0.5, 0, 0, 0) })
	task.spawn(function()
		if not pause(0.16) then
			return
		end
		box.Visible = true
		Kit.pop(box, 0.3, 1, 0.25)
		if not pause(0.3) then
			return
		end
		-- in from the left, and out on the right with the box under his arm
		Kit.tween(thief, 0.26, { Position = UDim2.new(0.5, -46, 0, BAND / 2 - 6) }, Enum.EasingStyle.Quad)
		if not pause(0.26) then
			return
		end
		Audio.play("Bump")
		Kit.pop(thief, 1.25, 1, 0.2)
		Kit.tween(box, 0.12, { Rotation = 18, Size = UDim2.fromOffset(96, 96) })
		if not pause(0.24) then
			return
		end
		Kit.tween(thief, 0.7, { Position = UDim2.new(0.5, 1700, 0, BAND / 2 - 20), Rotation = 14 }, Enum.EasingStyle.Quad)
		Kit.tween(box, 0.7, { Position = UDim2.new(0.5, 1760, 0, BAND / 2 - 10), Rotation = 60 }, Enum.EasingStyle.Quad)
		if not pause(0.12) then
			return
		end
		title.Visible = true
		Kit.pop(title, 1.9, 1, 0.3)
		Audio.play("Late")
		Kit.tween(flash, 0.5, { BackgroundTransparency = 0.88 })
		-- a thump that shakes the band
		for k = 1, 6 do
			stage.Position = UDim2.new(0.5, (if k % 2 == 0 then 1 else -1) * (14 - 2 * k), 0.42, 0)
			if not pause(1 / 30) then
				return
			end
		end
		stage.Position = UDim2.fromScale(0.5, 0.42)
		reason.Visible = true
		if news.streak > 1 then
			lost.Visible = true
			Kit.pop(lost, 0.4, 1, 0.3)
			if not pause(0.55) then
				return
			end
			for k = 1, 8 do
				count.Text = `STREAK x{math.floor(news.streak * (1 - k / 8) + 0.5)}`
				if not pause(0.05) then
					return
				end
			end
			count.Text, count.TextColor3 = "STREAK LOST", C.red
			Kit.pop(lost, 1.18, 1, 0.3)
			Kit.tween(flame, 0.4, { ImageTransparency = 0.7, ImageColor3 = C.muted })
			Audio.play("Bump")
		end
	end)
	task.delay(STAYS, function()
		if visit ~= mine then
			return
		end
		Kit.tween(flash, 0.3, { BackgroundTransparency = 1 })
		Kit.tween(stage, 0.35, { Position = UDim2.new(1.5, 2600, 0.42, 0) }, Enum.EasingStyle.Quad)
		if pause(0.4) then
			gui.Enabled = false
			Kit.clear(gui)
		end
	end)
end

function Stolen.start()
	gui = Kit.screen("Stolen", 28)
	gui.Enabled = false
	Store.on("Stolen", Stolen.show)
end

return Stolen
