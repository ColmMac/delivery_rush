--!strict
-- Time trials on screen: an offer beside the start line, a gate to aim for, the clock, and the result.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityData = require(Shared.CityData)
local Format = require(Shared.Format)
local SpeedwayConfig = require(Shared.SpeedwayConfig)

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Net = require(script.Parent.Parent.Net)
local Store = require(script.Parent.Parent.Store)
local Kit = require(script.Parent.Plate)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Speedway = {}
local TINTS = { Color3.fromRGB(214, 138, 82), Color3.fromRGB(206, 214, 226), Color3.fromRGB(255, 200, 60) }

local function clock(seconds: number): string
	return string.format("%d:%05.2f", seconds // 60, seconds % 60)
end

-- A glowing arch over the track, moved from one checkpoint to the next
local function buildGate(): Model
	local gate = Instance.new("Model")
	gate.Name = "SpeedwayGate"
	local half = CityData.Track.half + 1
	for _, piece in
		{
			{ Vector3.new(1.4, 16, 1.4), Vector3.new(-half, 8, 0) },
			{ Vector3.new(1.4, 16, 1.4), Vector3.new(half, 8, 0) },
			{ Vector3.new(half * 2, 1.4, 1.4), Vector3.new(0, 16, 0) },
		}
	do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material, p.Color, p.Size, p.CFrame = Enum.Material.Neon, C.amber, piece[1], CFrame.new(piece[2])
		p.Parent = gate
	end
	gate.WorldPivot = CFrame.new()
	return gate
end

function Speedway.start()
	local gui = Kit.screen("Speedway", 12)
	local offer
	local function toggle()
		local ok, message = Net.call("TimeTrial")
		if not ok and message then
			Toasts.notice(tostring(message), nil, "warn")
		end
	end
	offer = Kit.button({
		Name = "Offer",
		Parent = gui,
		Icon = "flag",
		Key = "T",
		Text = "",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -150),
		Size = UDim2.fromOffset(360, 54),
		TextSize = 24,
		BackgroundColor3 = C.orange,
		Visible = false,
	}, toggle)
	Kit.scale().Parent = offer
	local board = Kit.new("Frame", {
		Name = "Clock",
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(300, 92),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = Kit.Glass,
		Visible = false,
	}, { Kit.scale() })
	Kit.skin(board, { rim = C.orange })
	local time = Kit.label({
		Parent = board,
		Size = UDim2.new(1, 0, 0, 52),
		Position = UDim2.fromOffset(0, 4),
		TextSize = 42,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local target = Kit.label({
		Parent = board,
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 58),
		TextSize = 18,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local gate = buildGate()
	local state: any = nil
	Kit.onLayout(function(inset, scale)
		board.Position = UDim2.new(0.5, 0, 0, inset + 12 * scale)
	end)

	Store.on("Speedway", function(s)
		if state and s.active and s.next > state.next then
			Audio.play("Pickup")
		end
		state = s
		gate.Parent = if s.active then Workspace else nil
		if s.active then
			local g = SpeedwayConfig.Gates[s.next]
			gate:PivotTo(CFrame.lookAt(Vector3.new(g.x, 0, g.z), Vector3.new(g.x + g.dx, 0, g.z + g.dz)))
			for _, part in gate:GetChildren() do
				if part:IsA("BasePart") then
					part.Color = if s.next == #SpeedwayConfig.Gates then C.accent else C.amber
				end
			end
		end
	end)
	Store.on("LapResult", function(result)
		local medal = SpeedwayConfig.Medals[result.medal]
		Audio.play(if medal then "Complete" else "Late")
		Toasts.notice(
			`{clock(result.seconds)}{if medal then `, {medal.name}!` else ""}`,
			if result.cash > 0 then `You won {Format.money(result.cash)}` elseif result.best then "Your best lap yet" else "Have another go!",
			if medal then "good" else nil
		)
	end)

	RunService.Heartbeat:Connect(function()
		local ride, running = DriveController.ride, state ~= nil and state.active
		board.Visible = running
		if running and ride then
			if state.startedAt > 0 then
				local t = Workspace:GetServerTimeNow() - state.startedAt
				time.Text = clock(t)
				local reach = SpeedwayConfig.medalFor(t, ride.stats.topSpeed)
				time.TextColor3 = if reach > 0 then TINTS[reach] else C.muted
				target.Text = if reach > 0
					then `{SpeedwayConfig.Medals[reach].name} until {clock(SpeedwayConfig.goal(reach, ride.stats.topSpeed))}   {state.next - 1}/{#SpeedwayConfig.Gates - 1}`
					else `Bring it home   {state.next - 1}/{#SpeedwayConfig.Gates - 1}`
			else
				time.Text, time.TextColor3 = "Ready", C.text
				target.Text = "The clock starts at the line"
			end
		end
		local near = false
		if ride and not running and not Store.get("Delivery") and not Store.get("RaceField") then
			local line, p = SpeedwayConfig.Gates[1], ride.chassis.Position
			near = (Vector2.new(p.X, p.Z) - Vector2.new(line.x, line.z)).Magnitude < SpeedwayConfig.NearStart
		end
		if near and not offer.Visible then
			local best = if state and state.best > 0 then `  Best {clock(state.best)}` else ""
			offer.Text = `Time trial{best}`
			offer.Visible = true
			Kit.pop(offer, 0.7, 1, 0.35)
		elseif not near then
			offer.Visible = false
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		local pressed = input.KeyCode == Enum.KeyCode.T or input.KeyCode == Enum.KeyCode.DPadUp
		if not processed and pressed and not Kit.panelOpen() and (offer.Visible or (state and state.active)) then
			toggle()
		end
	end)
end

return Speedway
