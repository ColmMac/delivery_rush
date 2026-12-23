--!strict
-- Driving buttons for touch screens, plus the exit / reset actions on every platform.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local VehicleGeometry = require(ReplicatedStorage:WaitForChild("Shared").VehicleGeometry)

local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Input = require(script.Parent.Parent.Drive.Input)
local Store = require(script.Parent.Parent.Store)
local Net = require(script.Parent.Parent.Net)
local Kit = require(script.Parent.Kit)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Controls = {}

local function request(name: string): boolean
	local ok, message = Net.call(name)
	if not ok and message then
		Toasts.notice(tostring(message), nil, "warn")
	end
	return ok
end

local function getOut()
	local ride = DriveController.ride
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not ride or not character or not humanoid or not request("ExitVehicle") then
		return
	end
	local deadline = os.clock() + 1
	while humanoid.SeatPart and os.clock() < deadline do
		task.wait()
	end
	if humanoid.SeatPart or not ride.model.Parent then
		return
	end
	-- step out on the right, or on the left when something is in the way
	local pivot = ride.model:GetPivot()
	local reach = VehicleGeometry[ride.id].width / 2 + 3
	local blocked = Workspace:Raycast((pivot * CFrame.new(0, 3, 0)).Position, pivot.RightVector * (reach + 1.5), ride.params)
	character:PivotTo(pivot * CFrame.new(if blocked then -reach else reach, 3.5, 0))
end

-- A hold button that survives the finger sliding off it
local function hold(parent: Instance, field: string, label: string, x: number, y: number, size: number, color: Color3): TextButton
	local button = Kit.new("TextButton", {
		Parent = parent,
		Name = field,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color,
		BackgroundTransparency = 0.3,
	}, {
		Kit.corner(size),
		Kit.edge(0.55),
		Kit.new("UIScale", {}),
		Kit.label({
			Text = label,
			TextSize = size * (if #label > 1 then 0.25 else 0.5),
			Size = UDim2.fromScale(1, 0.94),
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	}) :: TextButton
	local owner: InputObject? = nil
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			owner = input;
			(Input.touch :: any)[field] = true
			button.BackgroundTransparency = 0
			Kit.pop(button, nil, 0.9, 0.08)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if owner and input == owner then
			owner = nil
			(Input.touch :: any)[field] = false
			button.BackgroundTransparency = 0.3
			Kit.pop(button, nil, 1, 0.2)
		end
	end)
	return button
end

function Controls.start()
	local gui = Kit.screen("Controls", 8)
	gui.Enabled = false
	if Kit.touch then
		-- one group per thumb, sized together so the buttons never overlap
		local left = Kit.new("Frame", {
			Name = "Steer",
			Parent = gui,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.fromOffset(300, 200),
		}, { Kit.scale() })
		hold(left, "left", "<", 92, 92, 126, C.bg)
		hold(left, "right", ">", 232, 92, 126, C.bg)
		local right = Kit.new("Frame", {
			Name = "Pedals",
			Parent = gui,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromScale(1, 1),
			Size = UDim2.fromOffset(300, 320),
		}, { Kit.scale() })
		hold(right, "gas", "Gas", 204, 196, 128, C.accent)
		hold(right, "drift", "Drift", 216, 70, 104, C.bg) -- a thumb's roll from the gas
		local nitro = hold(right, "nitro", "", 88, 112, 94, C.bg)
		Kit.icon(nitro, "@nitro", 28, 14, 38, { ImageColor3 = C.amber })
		Kit.label({
			Parent = nitro,
			Text = "Nitro",
			Position = UDim2.fromOffset(0, 58),
			Size = UDim2.new(1, 0, 0, 20),
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		hold(right, "brake", "Brake", 70, 234, 104, C.bg)
	end
	local tall, wide = if Kit.touch then 50 else 36, if Kit.touch then 104 else 108
	local row = Kit.new("Frame", {
		Parent = gui,
		Name = "Actions",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(wide * 2 + 8, tall),
		AnchorPoint = if Kit.touch then Vector2.new(0.5, 1) else Vector2.new(1, 1),
	}, { Kit.list(8, true, Enum.HorizontalAlignment.Right), Kit.scale() })
	Kit.onLayout(function(_, scale)
		row.Position = if Kit.touch then UDim2.new(0.5, 0, 1, -10 - 68 * scale) else UDim2.new(1, -16, 1, -22 - 100 * scale)
	end)
	Kit.button({
		Parent = row,
		LayoutOrder = 1,
		Name = "Reset",
		Text = "Reset",
		Key = "R",
		Size = UDim2.fromOffset(wide, tall),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = Kit.Glass,
		TextSize = 16,
	}, function()
		request("ResetVehicle")
	end)
	Kit.button({
		Parent = row,
		LayoutOrder = 2,
		Text = "Get out",
		Key = "F",
		Size = UDim2.fromOffset(wide, tall),
		BackgroundColor3 = C.bg,
		BackgroundTransparency = Kit.Glass,
		TextSize = 16,
	}, getOut)

	-- a car can be bought, and so got into, while the garage covers the screen
	local function show()
		gui.Enabled = DriveController.ride ~= nil and not Store.get("GarageOpen")
	end
	Store.on("GarageOpen", show)
	DriveController.onChanged(function()
		show()
		for field in Input.touch do
			(Input.touch :: any)[field] = false
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not DriveController.ride or Store.get("GarageOpen") then
			return
		end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonB then
			getOut()
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.DPadDown then
			request("ResetVehicle")
		end
	end)
end

return Controls
