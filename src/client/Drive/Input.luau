--!strict
-- Merges keyboard, gamepad and on-screen controls into one driving input.
local UserInputService = game:GetService("UserInputService")

local Input = {}

-- written by UI/TouchControls
Input.touch = { left = false, right = false, gas = false, brake = false, drift = false, nitro = false }

local DEADZONE = 0.12

local function key(...: Enum.KeyCode): boolean
	for _, code in { ... } do
		if UserInputService:IsKeyDown(code) then
			return true
		end
	end
	return false
end

local function axis(positive: boolean, negative: boolean): number
	return (if positive then 1 else 0) - (if negative then 1 else 0)
end

-- Hold to look behind
function Input.lookBack(): boolean
	return key(Enum.KeyCode.C) and not UserInputService:GetFocusedTextBox()
		or UserInputService.GamepadEnabled and UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR3)
end

function Input.read(): { throttle: number, steer: number, handbrake: boolean, nitro: boolean }
	local K = Enum.KeyCode
	local throttle, steer, handbrake, nitro = 0, 0, false, false
	if not UserInputService:GetFocusedTextBox() then
		throttle = axis(key(K.W, K.Up), key(K.S, K.Down))
		steer = axis(key(K.D, K.Right), key(K.A, K.Left))
		handbrake = key(K.Space)
		nitro = key(K.LeftShift, K.RightShift)
	end
	if UserInputService.GamepadEnabled then
		for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			local code = state.KeyCode
			if code == K.Thumbstick1 and math.abs(state.Position.X) > DEADZONE then
				steer = state.Position.X
			elseif code == K.ButtonR2 and state.Position.Z > DEADZONE then
				throttle += state.Position.Z
			elseif code == K.ButtonL2 and state.Position.Z > DEADZONE then
				throttle -= state.Position.Z
			elseif code == K.ButtonX and state.UserInputState ~= Enum.UserInputState.End then
				handbrake = handbrake or state.Position.Z > 0.5
			elseif code == K.ButtonA then
				nitro = nitro or state.Position.Z > 0.5
			end
		end
	end
	local touch = Input.touch
	throttle += axis(touch.gas, touch.brake)
	steer += axis(touch.right, touch.left)
	return {
		throttle = math.clamp(throttle, -1, 1),
		steer = math.clamp(steer, -1, 1),
		handbrake = handbrake or touch.drift,
		nitro = nitro or touch.nitro,
	}
end

return Input
