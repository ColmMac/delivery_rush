--!strict
-- Driving buttons for touch screens, plus Reset on every platform. There is no getting out of the car.
local UserInputService = game:GetService("UserInputService")

local DriveController = require(script.Parent.Parent.Drive.DriveController)
local Input = require(script.Parent.Parent.Drive.Input)
local Horn = require(script.Parent.Parent.Horn)
local Store = require(script.Parent.Parent.Store)
local Net = require(script.Parent.Parent.Net)
local Kit = require(script.Parent.Plate)
local Toasts = require(script.Parent.Toasts)
local C = Kit.Color

local Controls = {}

-- Also the way back into the car, should anything ever throw the player out of it
local function reset()
	local ok, message = Net.call("ResetVehicle", DriveController.ride == nil)
	if not ok and message then
		Toasts.notice(tostring(message), nil, "warn")
	end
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
	local thumbs: { Frame } = {}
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
		Kit.new("TextButton", {
			Name = "Horn",
			Parent = left,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(162, -6),
			Size = UDim2.fromOffset(66, 66),
			BackgroundColor3 = C.bg,
			BackgroundTransparency = 0.3,
		}, {
			Kit.corner(66),
			Kit.edge(0.55),
			Kit.label({ Text = "Horn", TextSize = 17, Size = UDim2.fromScale(1, 0.96), TextXAlignment = Enum.TextXAlignment.Center }),
		}).Activated
			:Connect(Horn.honk)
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
		Kit.icon(nitro, "nitro", 22, 8, 50)
		Kit.label({
			Parent = nitro,
			Text = "Nitro",
			Position = UDim2.fromOffset(0, 58),
			Size = UDim2.new(1, 0, 0, 20),
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		hold(right, "brake", "Brake", 70, 234, 104, C.bg)
		thumbs = { left, right }
	end
	-- beside the speedometer, over the nitro tank; in the middle between the thumbs on a phone
	local wide, tall = if Kit.touch then 112 else 78, if Kit.touch then 46 else 62
	local button = Kit.button({
		Name = "Reset",
		Parent = gui,
		Key = "R",
		Text = if Kit.touch then "Reset" else "",
		TextSize = 18,
		AnchorPoint = if Kit.touch then Vector2.new(0.5, 1) else Vector2.new(1, 1),
		Size = UDim2.fromOffset(wide, tall),
		BackgroundColor3 = C.slate,
	}, reset)
	Kit.scale().Parent = button
	Kit.onLayout(function(_, scale)
		button.Position = if Kit.touch then UDim2.new(0.5, 0, 1, -10 - 68 * scale) else UDim2.new(1, -30 - 214 * scale, 1, -18 - 92 * scale)
	end)
	if not Kit.touch then
		Kit.icon(button, "refresh", wide / 2 - 17, 5, 34, { ZIndex = 3 })
		Kit.label({
			Parent = button,
			Text = "RESET",
			Font = Kit.Black,
			Outline = 2,
			TextSize = 16,
			Position = UDim2.new(0, 0, 1, -23),
			Size = UDim2.new(1, 0, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		})
	end

	local function changed()
		for _, group in thumbs do
			group.Visible = DriveController.ride ~= nil
		end
		for field in Input.touch do
			(Input.touch :: any)[field] = false
		end
	end
	DriveController.onChanged(changed)
	changed()
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or Store.get("Cutscene") or Store.get("Filming") or Store.get("Finish") or Store.get("GarageOpen") or Store.get("Repairing") then
			return
		end
		-- in a menu the D-pad chooses a button
		if input.KeyCode == Enum.KeyCode.R or (input.KeyCode == Enum.KeyCode.DPadDown and not Kit.panelOpen()) then
			reset()
		elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonL3 then
			Horn.honk()
		end
	end)
end

return Controls
