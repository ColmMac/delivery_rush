--!strict
-- Driving buttons for touch screens, plus the exit / reset actions on every platform.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Audio = require(script.Parent.Parent.Audio)
local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Store = require(script.Parent.Parent.Store)
local Input = require(script.Parent.Parent.Drive.Input)
local Net = require(script.Parent.Parent.Net)
local Kit = require(script.Parent.Kit)
local Phone = require(script.Parent.Phone)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local ENTER_RANGE = 13 -- same reach as the car's own prompt
local UPENDED = 1.5 -- seconds on the roof before the car is put back on its wheels

local Controls = {}

local function request(name: string)
	local ok, message = Net.call(name)
	if not ok and message then
		Toasts.notice(tostring(message), nil, "warn")
	end
end

-- A hold button that survives the finger sliding off it
local function hold(parent: Instance, field: string, label: string, x: number, y: number, size: number, color: Color3?)
	local button = Kit.new("TextButton", {
		Parent = parent,
		Name = field,
		Text = label,
		TextSize = size * 0.3,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(if x < 0 then 1 else 0, x, 1, y),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color or C.bg,
		BackgroundTransparency = 0.35,
	}, { Kit.corner(size), Kit.stroke(C.text, 2, 0.6) }) :: TextButton
	local owner: InputObject? = nil
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			owner = input;
			(Input.touch :: any)[field] = true
			button.BackgroundTransparency = 0.05
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if owner and input == owner then
			owner = nil
			(Input.touch :: any)[field] = false
			button.BackgroundTransparency = 0.35
		end
	end)
end

local function cluster(parent: Instance, side: number): Frame
	return Kit.new("Frame", {
		Parent = parent,
		Name = if side == 0 then "Steering" else "Pedals",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(side, 1),
		Position = UDim2.fromScale(side, 1),
		Size = UDim2.fromOffset(400, 260),
	}, { Kit.scale() })
end

function Controls.start()
	local gui = Kit.screen("Controls", 8)
	gui.Enabled = false
	local honkedAt = 0
	local function honk()
		if os.clock() - honkedAt > 0.4 then
			honkedAt = os.clock()
			Audio.play("Horn")
			Store.set("Horn", honkedAt)
			task.spawn(Net.call, "Honk")
		end
	end
	if Kit.touch then
		-- each thumb's buttons scale as one group, so their spacing is the same on every phone and tablet
		local steering = cluster(gui, 0)
		hold(steering, "left", "<", 93, -101, 92)
		hold(steering, "right", ">", 237, -101, 92)
		local pedals = cluster(gui, 1)
		hold(pedals, "gas", "GAS", -93, -115, 104, C.accentDark)
		hold(pedals, "brake", "BRAKE", -237, -88, 84, Color3.fromRGB(96, 38, 38))
		hold(pedals, "nitro", "🔥", -235, -203, 64)
		hold(pedals, "drift", "DRIFT", -349, -75, 66)
		Kit.button({
			Parent = pedals,
			Name = "Horn",
			Text = "📢",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -339, 1, -176),
			Size = UDim2.fromOffset(52, 52),
			BackgroundColor3 = C.bg,
			TextSize = 20,
			Radius = 26,
		}, honk)
	end
	local row = Kit.new("Frame", {
		Parent = gui,
		Name = "Actions",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(190, 34),
		AnchorPoint = if Kit.touch then Vector2.new(0.5, 1) else Vector2.new(1, 1),
	}, { Kit.list(8, true, Enum.HorizontalAlignment.Right), Kit.scale() })
	Kit.onResize(function(f)
		-- on phones: in the gap between steering and pedals, above the hint
		row.Position = if Kit.touch then UDim2.new(0.5, -50 * f, 1, -22 - 50 * f) else UDim2.new(1, -14, 1, -112)
	end)
	Kit.button({
		Parent = row,
		LayoutOrder = 1,
		Text = if Kit.touch then "Reset" else "Reset  R",
		Size = UDim2.fromOffset(86, 34),
		BackgroundColor3 = C.bg,
		TextSize = 13,
	}, function()
		request("ResetVehicle")
	end)
	Kit.button({
		Parent = row,
		LayoutOrder = 2,
		Text = if Kit.touch then "Get out" else "Get out  F",
		Size = UDim2.fromOffset(86, 34),
		BackgroundColor3 = C.bg,
		TextSize = 13,
	}, function()
		request("ExitVehicle")
	end)

	-- on foot: one button brings the current car to you
	local walk = Kit.screen("OnFoot", 8)
	local function call()
		local profile = Store.get("Profile")
		if profile then
			local ok, message = Net.call("SpawnVehicle", profile.equipped)
			if not ok and message then
				Toasts.notice(tostring(message), nil, "warn")
			end
		end
	end
	local callButton = Kit.button({
		Parent = walk,
		Name = "Call",
		Text = if Kit.touch then "🚗  Call my car" else "🚗  Call my car   C",
		Size = UDim2.fromOffset(168, 40),
		TextSize = 15,
		BackgroundColor3 = C.bg,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -74),
	}, call)
	Kit.stroke(C.accent, 2, 0.2).Parent = callButton
	Kit.scale().Parent = callButton

	-- Roblox hides a prompt whose car is off screen, such as when you stand with your back to it
	local function enter()
		local player = Players.LocalPlayer
		local root = player.Character and player.Character.PrimaryPart
		local folder = Workspace:FindFirstChild("Vehicles")
		for _, model in if root and folder then folder:GetChildren() else {} do
			local chassis = model:GetAttribute("Owner") == player.UserId and model:FindFirstChild("Chassis") :: BasePart?
			if root and chassis and (chassis.Position - root.Position).Magnitude <= ENTER_RANGE then
				Net.call("EnterVehicle")
			end
		end
	end
	task.spawn(function()
		while true do
			task.wait(0.25)
			if DriveController.upendedFor > UPENDED then
				DriveController.upendedFor = 0
				request("ResetVehicle")
			end
		end
	end)

	DriveController.onChanged(function(ride)
		gui.Enabled = ride ~= nil
		walk.Enabled = ride == nil
		for field in Input.touch do
			(Input.touch :: any)[field] = false
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or (input.KeyCode == Enum.KeyCode.ButtonB and Phone.isOpen()) then
			return -- B closes the phone first
		end
		if not DriveController.ride then
			if input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.DPadLeft then
				call()
			elseif input.KeyCode == Enum.KeyCode.E then
				enter()
			end
			return
		end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonB then
			request("ExitVehicle")
		elseif input.KeyCode == Enum.KeyCode.H or input.KeyCode == Enum.KeyCode.ButtonL3 then
			honk()
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.DPadDown then
			request("ResetVehicle")
		end
	end)
end

return Controls
