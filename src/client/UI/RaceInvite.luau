--!strict
--[[
	The invitation to a speedway race: a town event (EventConfig.Town.Race) told on the same kind of plate as the others,
	but it stays for its whole minute and asks. It shows what first place would pay this player. Whoever joins keeps a
	small plate with the time left. The race itself is UI/Race.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage:WaitForChild("Shared").Format)
local Audio = require(script.Parent.Parent.Audio)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local Hud = require(script.Parent.Hud)
local Kit = require(script.Parent.Plate)
local Results = require(script.Parent.Results)
local SettingsScreen = require(script.Parent.SettingsScreen)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local RaceInvite = {}
local WIDE, TALL = if Kit.touch then 716 else 660, if Kit.touch then 92 else 84
local JOIN, DECLINE = { Enum.KeyCode.Y, Enum.KeyCode.ButtonR1 }, { Enum.KeyCode.X, Enum.KeyCode.ButtonL1 }

local showing = false
function RaceInvite.showing(): boolean
	return showing
end

local function answer(yes: boolean)
	local ok, message = Net.call("JoinRace", yes)
	if not ok and message then
		Toasts.notice(tostring(message), nil, "warn")
	end
end

-- The event if it is a race that this player can still answer
local function asked(): any
	local event, p = Store.get("TownEvent"), Store.get("Profile")
	local open = event and event.kind == "Race" and event.endsAt > Workspace:GetServerTimeNow()
	-- a first delivery has the screen to itself, and there is only one race at a time
	return if open and p and p.deliveries > 0 and not Store.get("Race") and not Store.get("RaceField") then event else nil
end

function RaceInvite.start()
	local gui = Kit.screen("RaceInvite", 29)
	local invite = Kit.block({
		Name = "Invite",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(WIDE, TALL),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = Kit.Glass,
		Visible = false,
	}, { rim = C.orange })
	Kit.scale().Parent = invite
	Kit.icon(invite, "flag", 14, (TALL - 56) / 2, 56)
	local wide, tall, gap = if Kit.touch then 146 else 124, if Kit.touch then 70 else 50, 8
	local room = 2 * wide + gap + 14 -- that the buttons take
	Kit.label({
		Name = "Title",
		Parent = invite,
		Text = "SPEEDWAY RACE!",
		Font = Kit.Black,
		Position = UDim2.new(0, 82, 0.5, -31),
		Size = UDim2.new(1, -82 - room - 70, 0, 32),
		TextSize = 28,
		TextColor3 = C.amber,
	})
	local clock = Kit.label({
		Name = "Left",
		Parent = invite,
		Font = Kit.Black,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -room - 14, 0.5, -31),
		Size = UDim2.fromOffset(66, 32),
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local prize = Kit.label({
		Name = "Prize",
		Parent = invite,
		RichText = true,
		Position = UDim2.new(0, 82, 0.5, 3),
		Size = UDim2.new(1, -82 - room, 0, 26),
		TextSize = 21,
	})
	local function button(name: string, key: string, color: Color3, right: number, yes: boolean): TextButton
		return Kit.button({
			Name = name,
			Parent = invite,
			Text = name,
			Key = key,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -right, 0.5, 0),
			Size = UDim2.fromOffset(wide, tall),
			TextSize = 23,
			BackgroundColor3 = color,
		}, function()
			answer(yes)
		end)
	end
	local join = button("Join", "Y", C.accent, 14 + wide + gap, true)
	local decline = button("Decline", "X", C.slate, 14, false)

	-- once you have said yes
	local ready = Kit.block({
		Name = "Ready",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(if Kit.touch then 470 else 430, if Kit.touch then 70 else 54),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = Kit.Glass,
		Visible = false,
	}, { rim = C.bright })
	Kit.scale().Parent = ready
	local starts = Kit.label({
		Name = "Starts",
		Parent = ready,
		Font = Kit.Black,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -136, 1, 0),
		TextSize = 21,
	})
	Kit.tag(starts, "check", 30)
	Kit.button({
		Name = "Leave",
		Parent = ready,
		Text = "Leave",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(if Kit.touch then 116 else 92, if Kit.touch then 52 else 36),
		TextSize = 18,
		BackgroundColor3 = C.slate,
	}, function()
		answer(false)
	end)

	local told, inset, scale = 0, 0, 1
	Kit.onLayout(function(top, size)
		inset, scale = top, size
	end)
	local function refresh()
		local event = asked()
		local clear = not (Results.isOpen() or Store.get("Cutscene") or Store.get("GarageOpen") or Store.get("Repairing"))
		local asks = event ~= nil and clear and event.joined == nil
		if event then
			local left = Format.time(math.max(0, event.endsAt - Workspace:GetServerTimeNow()))
			clock.Text = left
			prize.Text = `{event.laps} LAPS.  1ST PLACE WINS <font color="#{C.cash:ToHex()}">{Format.money(event.prizes[1])}</font>`
			starts.Text = `YOU'RE IN! RACE IN {left}`
		end
		if asks and event.endsAt ~= told then
			told = event.endsAt
			Audio.play("Event")
			Kit.pop(invite, 0.6, 1, 0.35)
		end
		showing = asks
		invite.Visible, ready.Visible = asks, event ~= nil and clear and event.joined == true
		-- under the delivery at the top, or under the warning below it. Notices make room when that is their place
		local plate = if invite.Visible then invite elseif ready.Visible then ready else nil
		local low = Hud.warning()
		local y = if Kit.panelOpen()
			then 8
			elseif low then (if Kit.touch then inset + 12 + 204 * scale else 20 + 200 * scale)
			else (if Kit.touch then inset else 0) + 8 + 110 * scale
		invite.Position, ready.Position = UDim2.new(0.5, 0, 0, y), UDim2.new(0.5, 0, 0, y)
		Toasts.room(if plate and (low or Kit.panelOpen()) then (plate.Size.Y.Offset + 8) * scale else 0)
	end
	for _, topic in { "TownEvent", "Race", "RaceField", "Cutscene", "GarageOpen", "Repairing" } do
		Store.on(topic, refresh)
	end
	Results.onClose(refresh)
	task.spawn(function()
		while true do
			task.wait(0.2)
			if invite.Visible or ready.Visible or asked() then
				refresh()
			end
		end
	end)

	local function caps()
		local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		for each, keys in { [join] = JOIN, [decline] = DECLINE } do
			local cap = each:FindFirstChild("Key")
			local letter = cap and cap:FindFirstChildOfClass("TextLabel")
			if letter then
				letter.Text = SettingsScreen.printed(keys[if pad then 2 else 1].Name)
			end
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(caps)
	caps()
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not invite.Visible then
			return
		elseif table.find(JOIN, input.KeyCode) then
			answer(true)
		elseif table.find(DECLINE, input.KeyCode) then
			answer(false)
		end
	end)
end

return RaceInvite
