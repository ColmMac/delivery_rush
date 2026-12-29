--!strict
--[[
	Always-on information. Down the left: cash, the menu (UI/Phone), goal, event and small map. Along the top: the
	delivery as a track with a stop for every address, or the way to the next level when there is none. Bottom right:
	the speedometer. Prompts are in Coach.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeliveryConfig = require(Shared.DeliveryConfig)
local EventConfig = require(Shared.EventConfig)
local Format = require(Shared.Format)
local GoalConfig = require(Shared.GoalConfig)
local RankConfig = require(Shared.RankConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local TutorialConfig = require(Shared.TutorialConfig)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Takedown = require(script.Parent.Parent.Drive.Takedown)
local Navigator = require(script.Parent.Parent.World.Navigator)
local Settings = require(script.Parent.Parent.Settings)
local Store = require(script.Parent.Parent.Store)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Plate)
local Phone = require(script.Parent.Phone)
local C = Kit.Color

local Hud = {}
local alert: Frame

-- True while there is a warning under the delivery
function Hud.warning(): boolean
	return alert ~= nil and alert.Visible
end

local function pill(props: { [string]: any }, children: { Instance }, rim: Color3?): Frame
	props.BackgroundColor3, props.BackgroundTransparency = C.bg, Kit.Glass
	local frame = Kit.block(props, { rim = rim })
	for _, child in children do
		child.Parent = frame
	end
	return frame
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

function Hud.start()
	local gui = Kit.screen("Hud", 10)

	-- cash -----------------------------------------------------------------------------------
	local wide = if Kit.touch then 212 else Kit.Column
	local cash = Kit.label({ Text = "£0", Font = Kit.Black, Outline = 2, Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -96, 1, 0), TextSize = 27 })
	local note = Icons.new("cash")
	note.AnchorPoint, note.Position, note.Size = Vector2.new(0, 0.5), UDim2.new(0, 10, 0.5, 0), UDim2.fromOffset(34, 34)
	local wallet = pill({ Name = "Wallet", Size = UDim2.fromOffset(wide, 44), Parent = gui }, { note, cash, Kit.scale() })
	Kit.fit(cash, wallet, 22)
	local more = Kit.button({
		Name = "More",
		Parent = wallet,
		Text = "+",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(36, 32),
		TextSize = 27,
		Visible = false,
	}, function()
		Phone.open("Shop")
	end)
	local boost = Kit.label({
		Text = "",
		Outline = true,
		Parent = wallet,
		Position = UDim2.new(1, 14, 0, 0),
		Size = UDim2.new(0, 130, 1, 0),
		TextSize = 20,
		TextColor3 = C.amber,
		ZIndex = 6,
	})
	Kit.tag(boost, "double", 26)

	-- "+£120" floats up out of the wallet
	local function gained(amount: number)
		local gain = Kit.label({
			Parent = wallet,
			Text = `+{Format.money(amount)}`,
			Outline = true,
			Position = UDim2.new(1, 12, 0, 6),
			Size = UDim2.fromOffset(150, 30),
			TextSize = 24,
			TextColor3 = C.cash,
			ZIndex = 7,
		})
		local outline = gain:FindFirstChild("Outline") :: UIStroke
		Kit.pop(gain, 0.6, 1, 0.25)
		Kit.pop(note, 1.25, 1, 0.4)
		task.wait(0.9)
		Kit.tween(gain, 0.5, { TextTransparency = 1, Position = UDim2.new(1, 12, 0, -20) })
		Kit.tween(outline, 0.4, { Transparency = 1 })
		task.wait(0.55)
		gain:Destroy()
	end

	-- top right of the speedometer: what this job pays, the streak and the bonus for friends
	local side = Kit.new("Frame", {
		Name = "Extras",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(220, 124),
	}, { Kit.scale() })
	local function extra(name: string, y: number, size: number, color: Color3, icon: string?): TextLabel
		local label = Kit.label({
			Name = name,
			Text = "",
			Parent = side,
			Position = UDim2.new(0, 0, 1, y),
			Size = UDim2.new(1, 0, 0, size + 6),
			TextSize = size,
			TextColor3 = color,
			Font = Kit.Black,
			Outline = 2,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		if icon then
			Kit.tag(label, icon, math.ceil(size * 1.3))
		end
		return label
	end
	local pays, payTitle = extra("Pays", -38, 34, C.cash), extra("PayTitle", -60, 17, C.text)
	local streak, together = extra("Streak", -88, 21, C.amber, "flame"), extra("Friends", -116, 19, C.cash, "friends")
	Store.on("Friends", function(f)
		together.Text = if #f.names > 0 then `+{math.floor((f.bonus - 1) * 100 + 0.5)}%` else ""
	end)

	local boostLeft = 0
	Store.on("Rewards", function(rewards)
		boostLeft = rewards.boostLeft
	end)
	task.spawn(function()
		while true do
			local treat = Store.get("Treat")
			local shared = if treat then treat.endsAt - now() else 0 -- a player's own boost waits while the town is treated
			local left = if shared > 0 then shared else boostLeft
			boost.Text = if left > 0 then `x2 {Format.time(left)}` else ""
			local passed = task.wait(0.5)
			boostLeft -= if shared > 0 then 0 else passed
		end
	end)

	local shown, loaded = 0, false
	Store.on("Profile", function(p)
		streak.Text = if p.streak > 1 then `STREAK x{p.streak}` else ""
		more.Visible = p.deliveries >= TutorialConfig.MenuAfter.Shop
		local from = shown
		shown = p.cash
		if loaded and p.cash > from then
			task.spawn(gained, p.cash - from)
		end
		loaded = true
		for i = 1, 14 do
			if shown ~= p.cash then
				return
			end
			cash.Text = Format.money(from + (p.cash - from) * i / 14)
			task.wait(1 / 40)
		end
	end)

	-- the track along the top -----------------------------------------------------------------
	local TRACK, NODE = Kit.Track - (if Kit.touch then 330 else 360), 40 -- length of the bar, size of a stop on it
	local card = Kit.new("Frame", {
		Name = "Delivery",
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(Kit.Track, 98),
		Visible = false,
	}, { Kit.scale() })
	local function word(name: string, props: { [string]: any }): TextLabel
		props.Name, props.Parent, props.Text = name, card, ""
		props.Font, props.Outline = props.Font or Kit.Black, props.Outline or 2.5
		return Kit.label(props)
	end
	local heading = word("Heading", { Size = UDim2.new(0.5, -TRACK / 2 - 30, 0, 44), TextSize = 28, TextXAlignment = Enum.TextXAlignment.Right })
	local distance = word("Distance", { Position = UDim2.new(0.5, TRACK / 2 + 30, 0, 0), Size = UDim2.new(0.5, -TRACK / 2 - 30, 0, 44), TextSize = 28 })
	if Kit.touch then -- the menu is right beside it
		Kit.fit(distance, card, 28)
	end
	local detail = word("Detail", {
		Position = UDim2.fromOffset(0, 45),
		Size = UDim2.new(1, 0, 0, 22),
		TextSize = if Kit.touch then 20 else 18, -- the whole track is smaller on a phone, but this has to stay readable
		Outline = 2,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local timer =
		word("Timer", { Position = UDim2.fromOffset(0, 65), Size = UDim2.new(1, 0, 0, 36), TextSize = 34, TextXAlignment = Enum.TextXAlignment.Center })
	Kit.tag(timer, "express", 32)
	local rail, railFill = Kit.bar(
		{ Name = "Track", Parent = card, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 13), Size = UDim2.fromOffset(TRACK, 18) },
		C.orange
	)
	-- the track opens the job: where it goes, and the way to cancel it
	local open = Kit.new("TextButton", {
		Name = "Details",
		Parent = card,
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(TRACK + 60, 68),
		Visible = false,
		ZIndex = 8,
	})
	open.Activated:Connect(function()
		Phone.open("Jobs")
	end)
	local nodes: { Frame } = {}
	-- one round stop per picture, spread over the bar; the ones reached get an orange rim
	local function setNodes(pictures: { string }, reached: number)
		for i = 1, math.max(#pictures, #nodes) do
			local node = nodes[i]
			if not node then
				node = Kit.new("Frame", {
					Name = "Stop",
					Parent = rail,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromOffset(NODE, NODE),
					BackgroundColor3 = C.bg,
					ZIndex = 3,
				}, {
					Kit.corner(NODE),
					Kit.stroke(C.edge, 3),
					Icons.new("box"),
				})
				node.Picture.Position, node.Picture.Size, node.Picture.ZIndex = UDim2.fromOffset(6, 6), UDim2.fromOffset(NODE - 12, NODE - 12), 4
				nodes[i] = node
			end
			node.Visible = i <= #pictures
			if node.Visible then
				node.Position = UDim2.fromScale(if #pictures > 1 then (i - 1) / (#pictures - 1) else 1, 0.5);
				(node :: any).UIStroke.Color = if i <= reached then C.orange else C.edge
				Icons.set((node :: any).Picture, pictures[i])
			end
		end
	end
	local dot = Kit.new(
		"Frame",
		{ Name = "You", Parent = rail, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = C.text, ZIndex = 6 },
		{
			Kit.corner(20),
			Kit.stroke(C.black, 2),
		}
	)
	local function setProgress(share: number)
		share = math.clamp(share, 0, 1)
		railFill.Size = UDim2.fromScale(share, 1)
		dot.Position = UDim2.fromScale(share, 0.5)
		open.Visible = not not Store.get("Delivery")
		dot.Visible = open.Visible -- for levels the filled bar says enough
	end
	-- between jobs the line under the track says what to aim for: starter goals, then the next car or the next rank
	local function aim(p: any): string
		local goal, car = GoalConfig.current(p), GoalConfig.nextCar(p)
		if car and p.cash >= car.price and (not goal or goal.id == "car" or (p.boughtCars or 1) <= 1) then
			return `You can afford the {car.name}!` -- a first new car beats any goal; the prompt points to it
		elseif goal and goal.id ~= "car" then
			return `Goal: {goal.text}  +{Format.money(goal.cash)}`
		end
		local track, count, needed = RankConfig.nearest(p)
		if not goal and track and (not car or count / needed > p.cash / car.price) then
			return `Next rank: {track.name}  {count} / {needed}`
		end
		return if car then `Next car: {car.name}  {Format.money(p.cash)} / {Format.money(car.price)}` else ""
	end
	local function showLevel()
		local p = Store.get("Profile")
		if Store.get("Delivery") or not p then
			return
		end
		card.Visible = p.deliveries > 0
		heading.Text = `LEVEL {p.level}`
		distance.Text = `{Format.commas(p.xpInto)} / {Format.commas(p.xpNeeded)} XP` .. (if p.stars > 0 then `  x{p.stars}` else "")
		detail.Text, timer.Text = aim(p):upper(), ""
		payTitle.Text, pays.Text = "", ""
		setNodes({ "star", "trophy" }, 1)
		setProgress(p.xpInto / p.xpNeeded)
	end
	Store.on("Profile", showLevel)

	-- the one thing to mind right now: raiders, a beam, the minute running out or the parcel in the back ---------
	local raidText =
		Kit.label({ Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -24, 0, 22), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center })
	local raidIcon = Kit.tag(raidText, "raider", 26)
	local raidBar, raidFill = Kit.bar({ Position = UDim2.new(0, 14, 0, 32), Size = UDim2.new(1, -28, 0, 7) }, C.red)
	local barText = Kit.label({
		Name = "Health",
		Parent = raidBar,
		Size = UDim2.fromScale(1, 1),
		TextSize = if Kit.touch then 16 else 14,
		Outline = 2,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
		Visible = false,
	})
	-- under it during a chase: how far they are with grabbing the parcel
	local grabBar, grabFill = Kit.bar({ Name = "Grab", Position = UDim2.fromOffset(14, 56), Size = UDim2.new(1, -28, 0, 19), Visible = false }, C.red)
	local grabText = Kit.label({
		Parent = grabBar,
		Size = UDim2.fromScale(1, 1),
		TextSize = if Kit.touch then 16 else 14,
		Outline = 2,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
	})
	local raidPill = pill(
		{ Name = "Status", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(330, 48), Visible = false, Parent = gui },
		{ raidText, raidBar, grabBar, Kit.scale() },
		C.red
	)

	alert = raidPill

	local function status(icon: string, words: string, share: number, color: Color3, inside: string?, grab: number?)
		raidPill.Visible = not Store.get("TakedownShown")
		-- a taller bar when it is worth reading, with its words inside
		raidPill.Size = UDim2.fromOffset(330, if grab then 83 elseif inside then 60 else 48)
		grabBar.Visible = grab ~= nil
		if grab then
			grabFill.Size = grabFill.Size:Lerp(UDim2.fromScale(grab, 1), 0.3) -- word comes ten times a second
			grabText.Text = if grab > 0 then `Grabbing your parcel {math.floor(grab * 100)}%` else "Keep them off your car"
		end
		raidBar.Size = UDim2.new(1, -28, 0, if inside then 19 else 7)
		barText.Visible, barText.Text = inside ~= nil, inside or ""
		raidText.Text = words
		raidFill.Size, raidFill.BackgroundColor3 = UDim2.fromScale(math.clamp(share, 0, 1), 1), color
		Icons.set(raidIcon, icon)
		Kit.rim(raidPill, color)
	end

	-- Roblox's chat window defaults to the corner the wallet is in; the right-hand side is free
	local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chat then
		chat.HorizontalAlignment = Enum.HorizontalAlignment.Right
		chat.VerticalAlignment = Enum.VerticalAlignment.Center
		chat.HeightScale = 0.6
	end

	-- the way into the job list while there is no delivery (N does the same, see Phone) ----------------
	local nextButton = Kit.button({
		Icon = "box",
		Key = "N",
		Name = "NextJob",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(290, 56),
		Text = "Choose a job",
		TextSize = 25,
		BackgroundColor3 = C.orange,
		Visible = false,
	}, function()
		Phone.open("Jobs")
	end)
	Kit.scale().Parent = nextButton

	-- speedometer: a dial with a needle, or just the numbers where thumbs need the room --------------
	local DIAL, TILE_RIM = 214, Color3.fromRGB(140, 180, 255)
	local ticks: { Frame } = {}
	local speedo: Frame
	local speedText: TextLabel
	local nitroFill: Frame
	local needle: Frame
	local nitroTile: any = nil
	local nitroWord: TextLabel, chargeBar: Frame, chargeFill: Frame
	local unit: TextLabel
	if Kit.touch then
		speedText = Kit.label({
			Position = UDim2.fromOffset(0, 2),
			Size = UDim2.new(1, -62, 0, 46),
			TextSize = 44,
			Font = Kit.Black,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "0",
		})
		unit = Kit.label({ Text = "MPH", Position = UDim2.new(1, -54, 0, 22), Size = UDim2.fromOffset(50, 20), TextSize = 16, TextColor3 = C.muted })
		local bar, fill = Kit.bar({ Position = UDim2.new(0, 14, 1, -18), Size = UDim2.new(1, -28, 0, 8) }, C.blue)
		nitroFill = fill
		speedo = pill(
			{ Name = "Speed", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(170, 74), Visible = false, Parent = gui },
			{ speedText, unit, bar, Kit.scale() }
		)
	else
		speedo = Kit.new("Frame", {
			Name = "Speed",
			Parent = gui,
			AnchorPoint = Vector2.new(1, 1),
			Size = UDim2.fromOffset(DIAL, DIAL),
			BackgroundColor3 = C.bg,
			BackgroundTransparency = 0.12,
			Visible = false,
		}, { Kit.corner(DIAL), Kit.stroke(C.black, 5), Kit.scale() })
		Kit.new("Frame", {
			Parent = speedo,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -2, 1, -2),
			BackgroundTransparency = 1,
		}, { Kit.corner(DIAL), Kit.stroke(C.orange, 2) })
		-- a mark on the dial: a clear square turned about the middle, with the mark at its top
		local function mark(name: string, thick: number, long: number, color: Color3, z: number): Frame
			local arm = Kit.new("Frame", {
				Name = name,
				Parent = speedo,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, -20, 1, -20),
				BackgroundTransparency = 1,
				ZIndex = z,
			})
			Kit.new("Frame", {
				Name = "Mark",
				Parent = arm,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(thick, long),
				BackgroundColor3 = color,
			})
			return arm
		end
		for i = 0, 40 do
			ticks[i + 1] = mark("Tick", if i % 5 == 0 then 4 else 3, if i % 5 == 0 then 20 else 13, C.edge, 2)
			ticks[i + 1].Rotation = -135 + i * 270 / 40
		end
		needle = mark("Needle", 6, 34, C.orange, 4)
		speedText = Kit.label({
			Parent = speedo,
			Position = UDim2.fromOffset(0, 66),
			Size = UDim2.new(1, 0, 0, 66),
			TextSize = 72,
			Font = Kit.Black,
			Text = "0",
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
		})
		unit = Kit.label({
			Parent = speedo,
			Text = "MPH",
			Position = UDim2.fromOffset(0, 132),
			Size = UDim2.new(1, 0, 0, 22),
			TextSize = 22,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
		})
		-- the nitro button next to it fills up like a tank
		nitroTile = Kit.block({
			Name = "NitroTile",
			Parent = gui,
			AnchorPoint = Vector2.new(1, 1),
			Size = UDim2.fromOffset(78, 78),
			BackgroundColor3 = Color3.fromRGB(38, 62, 120),
			Visible = false,
		}, { rim = TILE_RIM })
		nitroFill = Kit.new("Frame", {
			Name = "Tank",
			Parent = nitroTile,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 5, 1, -5),
			BackgroundColor3 = C.blue,
			BackgroundTransparency = 0.1,
		})
		Kit.icon(nitroTile, "nitro", 17, 6, 44, { ZIndex = 3 })
		nitroWord = Kit.label({
			Parent = nitroTile,
			Text = "NITRO",
			Font = Kit.Black,
			Outline = 2,
			TextSize = 19,
			Position = UDim2.fromOffset(0, 51),
			Size = UDim2.new(1, 0, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		})
		Kit.prompt(nitroTile, "Shift", 22, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(10, 3) })
		-- holding it charges a takedown (Drive/Takedown)
		chargeBar, chargeFill = Kit.bar({
			Name = "Charge",
			Parent = nitroTile,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromOffset(0, -7),
			Size = UDim2.new(1, 0, 0, 11),
			Visible = false,
		}, C.amber)
		Kit.scale().Parent = nitroTile
		Kit.dock(wallet, 7) -- the minimap is 1, the menu 6
	end
	Settings.on("units", function(units)
		unit.Text = units
	end)
	Kit.onLayout(function(inset, scale)
		local top = 12 + inset
		local y, size = Kit.trackPlace(inset, scale)
		card.Position, raidPill.Position = UDim2.new(0.5, 0, 0, y), UDim2.new(0.5, 0, 0, y + 110 * size)
		for _, part in { card, raidPill } do
			Kit.setRest(part:FindFirstChildOfClass("UIScale"), size)
		end
		if Kit.touch then -- across the top, because the thumbs need the bottom corners; a computer has Kit.dock
			wallet.Position = UDim2.fromOffset(16, top)
			side.Position = UDim2.new(1, -14 - 182 * scale, 1, -8 - 312 * scale) -- beside the speed, clear of it at any size
		else
			side.Position = UDim2.new(1, -20, 1, -26 - DIAL * scale)
			nitroTile.Position = UDim2.new(1, -30 - DIAL * scale, 1, -18)
		end
		nextButton.Position = UDim2.new(0.5, 0, 1, if Kit.touch then -18 - 122 * scale else -36 - 66 * scale)
		speedo.Position = if Kit.touch then UDim2.new(1, -14, 1, -8 - 318 * scale) else UDim2.new(1, -18, 1, -18)
	end)

	local legKey, legLength = "", 0 -- how far the leg was when it began, to place the dot between two stops
	local legFrom, legs = 0, 1
	Store.on("Delivery", function(d)
		if not d then
			legKey = ""
			showLevel()
			return
		end
		card.Visible = true
		local target = RoadNetwork.LocationById[d.target]
		local many = #d.job.dropoffs > 1
		if d.stage == "ToPickup" then
			heading.Text = "COLLECT"
			detail.Text = (`{d.job.item} from {target.name}`):upper()
		else
			heading.Text = if many then `DROP {d.stop}/{#d.job.dropoffs}` else "DELIVER"
			detail.Text = (`{d.job.item} to {target.name}`):upper()
		end
		payTitle.Text, pays.Text = "THIS JOB", Format.money(d.job.payment * d.job.mapPay)
		local pictures = { "car", DeliveryConfig.icon(d.job) }
		for i in d.job.dropoffs do
			table.insert(pictures, if i == #d.job.dropoffs then "flag" else "multi")
		end
		legFrom, legs = if d.stage == "ToPickup" then 0 else d.stop, #pictures - 1
		setNodes(pictures, legFrom + 1)
		local key = `{d.job.id}{d.stage}{d.stop}`
		if key ~= legKey then
			legKey, legLength = key, 0
			Kit.pop(nodes[legFrom + 1], 1.5, 1, 0.4)
		end
	end)

	local lastTick, shownTicks, charged = 0, -1, false
	RunService.Heartbeat:Connect(function()
		local d, profile = Store.get("Delivery"), Store.get("Profile")
		local started = profile ~= nil and profile.deliveries > 0 -- the first delivery has the screen to itself
		local racing = not not Store.get("Race") -- UI/Race has the top of the screen, and nothing else matters
		card.Visible = not racing and (started or not not d)
		wallet.Visible, side.Visible = not racing, not racing
		if d then
			if d.loading then
				distance.Text = if d.stage == "ToPickup" then "LOADING…" else "UNLOADING…"
			else
				distance.Text = Format.distance(Navigator.distance):upper()
			end
			legLength = math.max(legLength, Navigator.distance)
			setProgress((legFrom + (if legLength > 0 then 1 - Navigator.distance / legLength else 0)) / legs)
			if d.deadline then
				local left = d.deadline - (d.pausedAt or now()) -- the clock waits while the player helps somebody
				timer.Text = if d.pausedAt then "CLOCK STOPPED" elseif left >= 0 then Format.time(left) else "LATE"
				local f = math.clamp(left / d.job.timeLimit, 0, 1)
				local color = if f > 0.4 then C.bright elseif f > 0.15 then C.amber else C.red
				timer.TextColor3 = if f > 0.4 then C.text else color
				if left > 0 and left < 10 and not d.pausedAt and math.ceil(left) ~= lastTick then
					lastTick = math.ceil(left)
					Audio.play("Tick")
					Kit.pop(timer, 1.25, 1, 0.35)
				end
			else
				timer.Text = ""
			end
		end

		local raid, job = Store.get("Raid"), d
		if racing then
			raid, job = nil, nil
		end
		if raid and not raid.over then
			local left = raid.health
			status(
				"raider",
				if raid.startsAt > now()
					then "Raiders incoming!"
					elseif raid.grab > 0.3 then "Get away from them!"
					else `Lose the raiders!  {Format.time(raid.endsAt - now())}`,
				left,
				if left > 0.6 then C.bright elseif left > 0.3 then C.amber else C.red,
				`Car health {math.ceil(left * 100)}%`,
				raid.grab
			)
		elseif job and job.job.rush and job.deadline and job.deadline > now() then
			status("express", `Next minute delivery: {EventConfig.NextMinute.Pay}x pay`, (job.deadline - now()) / job.job.timeLimit, C.orange)
		elseif job and job.stage == "ToDropoff" and DeliveryConfig.Types[job.job.type].fragile then
			local whole = job.integrity
			status("fragile", if whole >= 1 then "Fragile! Do not crash" else "One more crash and it is lost!", whole, if whole >= 1 then C.bright else C.red)
		else
			raidPill.Visible = false
		end

		local ride = DriveController.ride
		speedo.Visible = ride ~= nil
		if nitroTile then
			nitroTile.Visible = speedo.Visible
		end
		if ride then
			local speed = math.abs(DriveController.telemetry.forwardSpeed)
			speedText.Text = tostring((Settings.speed(speed)))
			local hot = DriveController.nitroActive or DriveController.miniBoost or DriveController.driftCharge >= 1
			nitroFill.BackgroundColor3 = if hot then C.orange else C.blue
			if nitroTile then
				nitroFill.Size = UDim2.new(1, -10, DriveController.nitro, -10 * DriveController.nitro)
				local ready, charge = Takedown.ready, Takedown.charge
				chargeBar.Visible, chargeFill.Size = charge > 0, UDim2.fromScale(charge, 1)
				chargeFill.BackgroundColor3 = if ready and os.clock() * 8 % 2 < 1 then C.red else C.amber
				if ready ~= charged then
					charged = ready
					nitroWord.Text = if ready then "HIT!" else "NITRO"
					Kit.rim(nitroTile, if ready then C.red else TILE_RIM)
					if ready then
						Kit.pop(nitroTile, 1.25, 1, 0.35)
					end
				end
				local share = math.clamp(speed / (ride.stats.topSpeed * 1.25), 0, 1)
				needle.Rotation = -135 + 270 * share
				local lit = math.floor(share * 40 + 0.5)
				if lit ~= shownTicks then
					shownTicks = lit
					for i, tick in ticks do
						(tick :: any).Mark.BackgroundColor3 = if i > lit + 1 then C.edge elseif i > 33 then C.red elseif i > 25 then C.amber else C.text
					end
				end
			else
				nitroFill.Size = UDim2.fromScale(DriveController.nitro, 1)
			end
		end

		local lesson = Store.get("Lesson")
		local basics = lesson == "drive" or lesson == "steer" or (lesson == "garage" and profile ~= nil and profile.deliveries == 1) -- one thing at a time
		local offers = Store.get("Offers")
		nextButton.Visible = (ride ~= nil or started) and not d and not racing and not basics and not Kit.panelOpen() and offers ~= nil and #offers.jobs > 0
	end)

	-- callouts: near misses, saucer beams
	local miss = Kit.label({
		Name = "NearMiss",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.64),
		Size = UDim2.fromOffset(400, 50),
		TextSize = 34,
		Outline = true,
		TextColor3 = C.amber,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = gui,
	})
	local missStroke = miss:FindFirstChild("Outline") :: UIStroke
	missStroke.Transparency = 1
	Kit.scale().Parent = miss
	local function callout(words: string, color: Color3)
		miss.Text, miss.TextColor3 = words, color
		miss.TextTransparency, missStroke.Transparency = 0, 0
		Kit.pop(miss, 0.5, 1, 0.3)
		Kit.tween(miss, 1.1, { TextTransparency = 1 })
		Kit.tween(missStroke, 1.1, { Transparency = 1 })
	end
	Store.on("NearMiss", function(combo)
		callout(if combo > 1 then `NEAR MISS x{combo}!` else "NEAR MISS!", C.amber)
	end)
	Store.on("Callout", function(c)
		callout(c.text, c.color)
	end)

	local health = 1
	Store.on("Raid", function(raid)
		if raid.over == "escaped" then
			Audio.play("Purchase")
			require(script.Parent.Toasts).notice("Raiders lost!", "Escape bonus added to this delivery", "good")
		elseif not raid.over and raid.health < health then
			Kit.pop(raidPill, 1.07, 1, 0.2)
		end
		health = raid.health or 1
	end)
end

return Hud
