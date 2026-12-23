--!strict
-- Driving buttons for touch screens, plus the exit / reset actions on every platform.
local UserInputService = game:GetService("UserInputService")

local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Input = require(script.Parent.Parent.Drive.Input)
local Net = require(script.Parent.Parent.Net)
local Kit = require(script.Parent.Kit)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Controls = {}

local function request(name: string)
	local ok, message = Net.call(name)
	if not ok and message then
		Toasts.notice(tostring(message), nil, "warn")
	end
end

-- A hold button that survives the finger sliding off it
local function hold(parent: Instance, field: string, label: string, position: UDim2, size: number, color: Color3?)
	local button = Kit.new("TextButton", {
		Parent = parent, Name = field, Text = label, TextSize = size * 0.3, AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color or C.bg, BackgroundTransparency = 0.35,
	}, { Kit.corner(size), Kit.stroke(C.text, 2, 0.6), Kit.scale() }) :: TextButton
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
			owner = nil;
			(Input.touch :: any)[field] = false
			button.BackgroundTransparency = 0.35
		end
	end)
end

function Controls.start()
	local gui = Kit.screen("Controls", 8)
	gui.Enabled = false
	if Kit.touch then
		hold(gui, "left", "<", UDim2.new(0, 70, 1, -76), 92)
		hold(gui, "right", ">", UDim2.new(0, 178, 1, -76), 92)
		hold(gui, "gas", "GAS", UDim2.new(1, -70, 1, -86), 104, C.accentDark)
		hold(gui, "brake", "BRAKE", UDim2.new(1, -178, 1, -66), 84, Color3.fromRGB(96, 38, 38))
		hold(gui, "nitro", "🔥", UDim2.new(1, -176, 1, -152), 64)
		hold(gui, "drift", "DRIFT", UDim2.new(1, -262, 1, -56), 66)
	end
	local row = Kit.new("Frame", {
		Parent = gui, Name = "Actions", BackgroundTransparency = 1, Size = UDim2.fromOffset(if Kit.touch then 240 else 190, 34),
		AnchorPoint = if Kit.touch then Vector2.new(0.5, 1) else Vector2.new(1, 1), Position = if Kit.touch then UDim2.new(0.5, 0, 1, -64) else UDim2.new(1, -14, 1, -112),
	}, { Kit.list(8, true, Enum.HorizontalAlignment.Right), Kit.scale() })
	Kit.button({ Parent = row, LayoutOrder = 1, Text = if Kit.touch then "Reset" else "Reset  R", Size = UDim2.fromOffset(86, 34), BackgroundColor3 = C.bg, TextSize = 13 }, function()
		request("ResetVehicle")
	end)
	Kit.button({ Parent = row, LayoutOrder = 2, Text = if Kit.touch then "Get out" else "Get out  F", Size = UDim2.fromOffset(86, 34), BackgroundColor3 = C.bg, TextSize = 13 }, function()
		request("ExitVehicle")
	end)

	if Kit.touch then
		Kit.button({ Parent = row, LayoutOrder = 0, Name = "Horn", Text = "📯", Size = UDim2.fromOffset(44, 34), BackgroundColor3 = C.bg, TextSize = 16 }, function()
			Net.call("Horn")
		end)
	end

	DriveController.onChanged(function(ride)
		gui.Enabled = ride ~= nil
		for field in Input.touch do
			(Input.touch :: any)[field] = false
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not DriveController.ride then
			return
		end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonB then
			request("ExitVehicle")
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.DPadDown then
			request("ResetVehicle")
		elseif input.KeyCode == Enum.KeyCode.H or input.KeyCode == Enum.KeyCode.ButtonL3 then
			Net.call("Horn")
		end
	end)
end

return Controls
