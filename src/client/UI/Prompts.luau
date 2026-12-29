--!strict
--[[
	Which button to show. Everything that says "press this" names the key on a keyboard; this says what the player is
	really holding, which controller button does the same, and what is printed on it. It changes the moment they pick up
	something else, so nothing on the screen may work it out only once.

	A new key binding that a controller has as well goes in PAD. A key without an entry shows nothing on a controller,
	which is better than showing one that is not there. Touch screens never show any: their buttons say what they do.
]]
local UserInputService = game:GetService("UserInputService")

local Prompts = {}
export type Device = "Keyboard" | "Gamepad" | "Touch"

local PAD: { [string]: string } = {
	W = "ButtonR2",
	S = "ButtonL2",
	A = "Thumbstick1",
	D = "Thumbstick1",
	Shift = "ButtonA",
	Space = "ButtonX", -- drift, and the work at a breakdown
	F = "ButtonL3",
	R = "DPadDown",
	E = "DPadUp",
	T = "DPadUp", -- never on offer at the same time as E
	N = "ButtonY",
	G = "DPadRight",
	M = "ButtonSelect",
	Y = "ButtonR1", -- join a race
	X = "ButtonL1", -- or not
	Enter = "ButtonA",
	Backspace = "ButtonB",
}

-- What Roblox calls a button, and what is printed on it. PlayStation pads report names of their own.
local PRINTED = {
	ButtonA = "A",
	ButtonB = "B",
	ButtonX = "X",
	ButtonY = "Y",
	ButtonL1 = "LB",
	ButtonR1 = "RB",
	ButtonL2 = "LT",
	ButtonR2 = "RT",
	ButtonL3 = "L3",
	ButtonR3 = "R3",
	ButtonSelect = "View",
	ButtonCross = "Cross",
	ButtonCircle = "Circle",
	ButtonSquare = "Square",
	ButtonTriangle = "Triangle",
	ButtonTouchpad = "Touchpad",
	ButtonShare = "Share",
	DPadUp = "Up",
	DPadDown = "Down",
	DPadLeft = "Left",
	DPadRight = "Right",
	Thumbstick1 = "L",
	Thumbstick2 = "R",
}
local SONY = { ButtonL1 = "L1", ButtonR1 = "R1", ButtonL2 = "L2", ButtonR2 = "R2" }

local touchOnly = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

-- What the player is using right now; plugging in a controller changes it
function Prompts.device(): Device
	local preferred = (UserInputService :: any).PreferredInput
	if preferred == Enum.PreferredInput.Gamepad then
		return "Gamepad"
	elseif preferred == Enum.PreferredInput.Touch or (preferred == nil and touchOnly) then
		return "Touch"
	end
	return "Keyboard"
end

-- Calls back now and whenever the player picks up something else. The function returned stops that
local listeners: { [(Device) -> ()]: boolean } = {}
function Prompts.on(callback: (Device) -> ()): () -> ()
	listeners[callback] = true
	callback(Prompts.device())
	return function()
		listeners[callback] = nil
	end
end
local shown = Prompts.device()
UserInputService:GetPropertyChangedSignal("PreferredInput" :: any):Connect(function()
	local device = Prompts.device()
	if device ~= shown then
		shown = device
		for callback in table.clone(listeners) do
			task.spawn(callback, device)
		end
	end
end)

function Prompts.printed(button: string): string
	if not (PRINTED :: any)[button] then
		return button
	end
	local function named(code: string): string
		local ok, name = pcall(function()
			return UserInputService:GetStringForKeyCode((Enum.KeyCode :: any)[code])
		end)
		return if ok and type(name) == "string" and name ~= "" then name else code
	end
	local name = named(button)
	return (if named("ButtonA") == "ButtonCross" then SONY[button] else nil) or PRINTED[name] or PRINTED[button]
end

-- Roblox's own picture of a controller button, in the style of the controller that is plugged in
local function picture(button: string): string?
	local ok, image = pcall(function()
		return (UserInputService :: any):GetImageForKeyCode((Enum.KeyCode :: any)[button])
	end)
	return if ok and type(image) == "string" and image ~= "" then image else nil
end

-- The button to show for a key: the key itself, the one on the controller, or nil when there is nothing to show
function Prompts.button(key: string, pad: string?): string?
	local device = Prompts.device()
	return if device == "Keyboard" then key elseif device == "Gamepad" then pad or PAD[key] else nil
end

-- Puts the picture of a controller button on a key cap, or takes it off again. False when there is none for it: the cap has
-- to say it in words
function Prompts.draw(cap: Frame, button: string?): boolean
	local image = if button then picture(button) else nil
	local glyph = cap:FindFirstChild("Glyph") :: ImageLabel?
	if image and not glyph then
		local made = Instance.new("ImageLabel")
		made.Name, made.BackgroundTransparency, made.BorderSizePixel = "Glyph", 1, 0
		made.AnchorPoint, made.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		made.Size, made.ScaleType, made.ZIndex = UDim2.fromScale(0.94, 0.94), Enum.ScaleType.Fit, cap.ZIndex + 2
		made.Parent = cap
		glyph = made
	end
	if glyph then
		glyph.Visible, glyph.Image = image ~= nil, image or ""
	end
	local words = cap:FindFirstChildOfClass("TextLabel")
	if words then
		words.Visible = image == nil
	end
	return image ~= nil
end

--[[
	Keeps a key cap (a Frame with a label in it) right from now on. `write(cap, words)` fits it to its words, as every look
	has a size of its own. `pad` is the controller button when it is not the usual one for that key.
]]
function Prompts.follow(cap: Frame, key: string, write: (words: string) -> (), pad: string?)
	local stop = Prompts.on(function(device)
		local button = Prompts.button(key, pad)
		cap.Visible = button ~= nil
		local drawn = Prompts.draw(cap, if device == "Gamepad" then button else nil)
		write(if drawn then "" elseif device == "Gamepad" and button then Prompts.printed(button) else key)
	end)
	cap.Destroying:Connect(stop)
end

return Prompts
