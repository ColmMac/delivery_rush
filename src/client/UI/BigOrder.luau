--!strict
--[[
	The town event in which everybody's parcels fill one bar together (EventConfig.Town.BigOrder). While it lasts this says
	what the bar is, how full it is, what to do about it and what there is to win, and it jumps whenever anybody delivers.
	On a computer it tops the left-hand column, on a phone it is beside the small map or under it, clear of both thumbs.
]]
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)

local Audio = require(script.Parent.Parent.Audio)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local C = Kit.Color

local BigOrder = {}
local NEWS = 2.6 -- seconds that a parcel coming in stays in the words under the bar
local RIGHT = Enum.TextXAlignment.Right

function BigOrder.start()
	local gui = Kit.screen("BigOrder", 10)
	-- everything is drawn smaller on a phone, so its letters are bigger
	local wide, tall = if Kit.touch then 300 else Kit.Column, if Kit.touch then 176 else 154
	local size = if Kit.touch then 21 else 16
	local frame = Kit.block({
		Name = "Order",
		Parent = gui,
		Size = UDim2.fromOffset(wide, tall),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = Kit.Glass,
		Visible = false,
	}, { rim = C.bright })
	Kit.scale().Parent = frame
	local function words(name: string, y: number, height: number, props: { [string]: any }): TextLabel
		props.Name, props.Parent, props.Text = name, frame, props.Text or ""
		props.Position, props.Size = UDim2.fromOffset(12, y), UDim2.new(1, -24, 0, height)
		return Kit.label(props)
	end
	Kit.icon(frame, "friends", 10, 7, size + 9)
	local title = words("Title", 8, size + 6, { Text = "DELIVER TOGETHER", Font = Kit.Black, TextSize = size, TextColor3 = C.amber })
	title.Position, title.Size = UDim2.fromOffset(size + 25, 8), UDim2.new(1, -size - 33, 0, size + 6)
	local y = size + 17
	local count = words("Count", y, size + 12, { Font = Kit.Black, TextSize = size + 9, RichText = true })
	local clock = words("Left", y, size + 12, { Font = Kit.Black, TextSize = size + 2, TextXAlignment = RIGHT })
	y += size + 15
	local bar, fill = Kit.bar({ Name = "Bar", Parent = frame, Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, 18) }, C.bright)
	y += 23
	local todo = words("Todo", y, size * 2 + 3, { TextSize = size - 1, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local mine = words("Mine", tall - size - 11, size + 4, { TextSize = size - 1, TextColor3 = C.muted })
	local prize = words("Prize", tall - size - 11, size + 4, { TextSize = size - 1, TextColor3 = C.cash, TextXAlignment = RIGHT })
	if Kit.touch then
		Kit.onLayout(function(inset, scale)
			local camera = Workspace.CurrentCamera
			local under = inset + 28 + (52 + 176) * scale -- the small map
			local room = (if camera then camera.ViewportSize.Y else 390) - 230 * scale -- down to the horn
			-- a tablet has room under the map, next to the cog at the edge
			frame.Position = if under + tall * scale < room then UDim2.fromOffset(62, under) else UDim2.fromOffset(16 + 188 * scale, inset + 20 + 52 * scale)
		end)
	else
		Kit.dock(frame, 8)
	end

	local marks: { Frame } = {}
	local function divide(goal: number)
		for _, mark in marks do
			mark:Destroy()
		end
		table.clear(marks)
		for i = 1, goal - 1 do -- one space for every parcel
			marks[i] = Kit.new("Frame", {
				Name = "Mark",
				Parent = bar,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(i / goal, 0),
				Size = UDim2.new(0, 2, 1, 0),
				BackgroundColor3 = C.bg,
				ZIndex = 3,
			})
		end
	end

	local last: any = nil -- the order on show, also for a moment after it was filled
	local newsTil, news = 0, ""
	local function refresh()
		local event, p = Store.get("TownEvent"), Store.get("Profile")
		local t = os.clock()
		local order = if event and event.goal then event else nil
		if order then
			local before = last
			last = order
			if not before or before.endsAt ~= order.endsAt then
				divide(order.goal)
				newsTil = 0
				fill.Size = UDim2.fromScale(order.done / order.goal, 1)
			elseif order.done > before.done then
				newsTil = t + NEWS
				news = if order.done >= order.goal
					then "The bar is full! Everyone who helped gets paid"
					elseif (order.mine or 0) > (before.mine or 0) then "+1 from you! Keep them coming"
					else "+1 from somebody else in town"
				Kit.tween(fill, 0.5, { Size = UDim2.fromScale(order.done / order.goal, 1) }, Enum.EasingStyle.Back)
				if frame.Visible then
					Audio.play("StepDone")
					Kit.pop(frame, 1.12, 1, 0.45)
					Kit.burst(bar)
				end
			end
		elseif last and t > newsTil then
			last = nil
		end
		local now = last
		local left = if now then now.endsAt - Workspace:GetServerTimeNow() else 0
		-- a first delivery has the screen to itself, and so do races, the garage and somebody's broken-down car
		frame.Visible = now ~= nil
			and (left > 0 or t < newsTil)
			and p ~= nil
			and p.deliveries > 0
			and not (Store.busy() or Store.get("GarageOpen") or Store.get("Repairing"))
		if not now or not frame.Visible then
			return
		end
		local fresh = t < newsTil
		count.Text = `{now.done}/{now.goal} <font size="{size}">PARCELS</font>`
		clock.Text = Format.time(math.max(0, left))
		clock.TextColor3 = if left < 20 then C.red else C.text
		local delivery = Store.get("Delivery")
		todo.Text = if fresh
			then news
			elseif not delivery then "Take a job! Every parcel anyone delivers fills this bar"
			elseif delivery.stage == "ToPickup" then "Collect your parcel and deliver it to fill this bar"
			else "Drop off your parcel to fill this bar"
		todo.TextColor3 = if fresh then C.bright else C.text
		mine.Text = `You: {now.mine or 0}`
		prize.Text = if not now.prize then "" elseif (now.mine or 0) > 0 then `Full bar: +{Format.money(now.prize)}` else `Help: +{Format.money(now.prize)}`
	end
	for _, topic in { "TownEvent", "Profile", "Delivery", "Race", "Cutscene", "GarageOpen", "Repairing" } do
		Store.on(topic, refresh)
	end
	task.spawn(function()
		while true do
			task.wait(0.25)
			if last then
				refresh()
			end
		end
	end)
end

return BigOrder
