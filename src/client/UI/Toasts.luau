--!strict
-- Short notices and level-ups. Nothing here ever takes over the controls. The pay-off after a delivery is UI/Results.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local Format = require(Shared.Format)

local Audio = require(script.Parent.Parent.Audio)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local Results = require(script.Parent.Results)
local C = Kit.Color

local Toasts = {}
local stack: Frame
local order = 0

type Notice = { title: string, body: string?, tone: string?, icon: string?, endsAt: number? } -- endsAt: a town event, bigger and up for longer
local waiting: { Notice } = {}
local showing = 0
local room = 0 -- pixels the stack leaves free above it
local place: () -> ()
local show: (Notice) -> ()

-- Notices take turns, so a level-up cannot push a goal reward off the screen before it is read
local function pump()
	while #waiting > 0 and showing < 3 and not Store.get("Cutscene") do
		-- the results of a delivery have the screen to themselves; only answers to a button get through
		local urgent = waiting[1].tone == "warn" or waiting[1].tone == "bad"
		if (Results.isOpen() or Store.get("Race")) and not urgent then
			return
		end
		-- town events wait outside the garage, where nobody can act on them and they would cover the prompts
		local at = 1
		while Store.get("GarageOpen") and waiting[at] and waiting[at].endsAt do
			at += 1
		end
		if not waiting[at] then
			return
		end
		local notice = table.remove(waiting, at) :: Notice
		if not notice.endsAt or notice.endsAt - Workspace:GetServerTimeNow() > 5 then -- an event can be over by the time it gets its turn
			show(notice)
		end
	end
end

function Toasts.notice(title: string, body: string?, tone: string?, icon: string?)
	local notice = { title = title, body = body, tone = tone, icon = icon }
	if tone == "warn" or tone == "bad" then
		table.insert(waiting, 1, notice) -- answers something the player just did
	else
		table.insert(waiting, notice)
	end
	pump()
end

-- For a plate that takes the place of the first notice (UI/RaceInvite)
function Toasts.room(pixels: number)
	if room ~= pixels then
		room = pixels
		place()
	end
end

function show(notice: Notice)
	local title, body, tone = notice.title, notice.body, notice.tone
	order += 1
	showing += 1
	local color = if notice.endsAt then C.orange elseif tone == "good" then C.bright elseif tone == "warn" then C.amber elseif tone == "bad" then C.red else C.text
	local sign = notice.icon or (if tone == "good" then "check" elseif tone == "warn" then "warn" elseif tone == "bad" then "cross" else "info")
	local event = notice.endsAt
	local tall, side = if event then 80 elseif body then 62 else 48, if event then 58 else 40
	local left = side + 22
	local toast = Kit.block({
		Name = "Toast",
		LayoutOrder = order,
		Size = UDim2.fromOffset(if event then 440 else 400, tall),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = 0.06,
		Parent = stack,
	}, { rim = color })
	Kit.icon(toast, sign, 0, 0, side, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 14 + side / 2, 0.5, 0) })
	Kit.label({
		Parent = toast,
		Text = title:upper(),
		Font = Kit.Black,
		Position = UDim2.fromOffset(left, if event then 12 elseif body then 9 else 12),
		Size = UDim2.new(1, -left - (if event then 84 else 12), 0, if event then 32 else 24),
		TextSize = if event then 28 else 20,
		TextColor3 = if event then C.amber else C.text,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	if body then
		Kit.label({
			Parent = toast,
			Text = body,
			Position = UDim2.fromOffset(left, if event then 45 else 34),
			Size = UDim2.new(1, -left - 12, 0, if event then 22 else 18),
			TextSize = if event then 17 else 14,
			TextColor3 = C.muted,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	if event then
		local clock = Kit.label({
			Name = "Left",
			Parent = toast,
			Text = "",
			Font = Kit.Black,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -16, 0, 12),
			Size = UDim2.fromOffset(70, 32),
			TextSize = 22,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		task.spawn(function()
			while toast.Parent do
				clock.Text = Format.time(math.max(0, event - Workspace:GetServerTimeNow()))
				task.wait(0.25)
			end
		end)
	end
	local scale = Kit.new("UIScale", { Scale = if event then 0.6 else 0.9, Parent = toast })
	Kit.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(if event then 6.5 else 3.4, function()
		Kit.tween(scale, 0.2, { Scale = 0 })
		task.wait(0.2)
		toast:Destroy()
		showing -= 1
		pump()
	end)
end

function Toasts.start()
	local gui = Kit.screen("Toasts", 30)
	stack = Kit.new("Frame", {
		Name = "Stack",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(440, 200),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { Kit.list(8, false, Enum.HorizontalAlignment.Center), Kit.scale() })
	local top, size = 0, 1
	function place()
		-- below the delivery track and the status strip, or at the very top while a window is open
		stack.Position = UDim2.new(0.5, 0, 0, room + (if Kit.panelOpen() then 8 elseif Kit.touch then top + 4 + 204 * size else 20 + 200 * size))
	end
	Kit.onLayout(function(inset, scale)
		top, size = Kit.trackPlace(inset, scale)
		place()
	end)
	Results.onClose(pump)
	Store.on("Cutscene", pump)
	Store.on("Race", pump)
	Store.on("GarageOpen", pump)
	-- A town event is announced once, when it starts. After that it shows on the job list and the small map. A race asks a
	-- question and has a plate of its own (UI/RaceInvite).
	local told = 0
	Store.on("TownEvent", function(event)
		local p = Store.get("Profile")
		if event and event.kind ~= "Race" and event.endsAt ~= told and p and p.deliveries > 0 then -- a first delivery has the screen to itself
			told = event.endsAt
			Audio.play("Notify")
			table.insert(waiting, { title = event.title, body = event.body, icon = event.icon, endsAt = event.endsAt })
			pump()
		end
	end)
	Store.on("Completed", function()
		task.wait(0.5) -- the count comes just after the pay
		local event = Store.get("TownEvent")
		if event and event.goal and event.done > 0 and event.done < event.goal then
			Toasts.notice(event.title, `{event.done} of {event.goal} parcels are in the town's bar`, "good", event.icon)
		end
	end)
	-- Something big that has just happened to this player alone, told like a town event
	Store.on("Moment", function(m)
		Audio.play("Alarm")
		table.insert(waiting, 1, m)
		pump()
	end)
	Store.on("Notice", function(n)
		Audio.play(n.sound or "Notify")
		Toasts.notice(n.title, n.body, n.tone, n.icon)
	end)
	Store.on("LevelUp", function(result)
		Audio.play("Purchase")
		Toasts.notice(`Level {result.level}!`, `Level-up bonus {Format.money(result.cash)}`, "good", "trophy")
		for _, id in DeliveryConfig.Order do
			local t = DeliveryConfig.Types[id]
			if t.minLevel == result.level then
				Toasts.notice(`{t.name} unlocked`, t.blurb, "good", t.icon)
			end
		end
	end)
	Store.on("Purchased", function(item)
		Audio.play("Purchase")
		Toasts.notice(`{item.name} is yours`, item.text, "good")
	end)
end

return Toasts
