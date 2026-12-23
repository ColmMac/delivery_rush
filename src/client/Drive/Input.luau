--!strict
-- Merges keyboard, gamepad and on-screen controls into one driving input.
local UserInputService = game:GetService("UserInputService")

local Input = {}

export type Reading = { throttle: number, steer: number, handbrake: boolean, nitro: boolean, analog: boolean }

-- written by UI/TouchControls
Input.touch = { left = false, right = false, gas = false, brake = false, drift = false, nitro = false }

local DEADZONE = 0.12
local K = Enum.KeyCode

local function key(a: Enum.KeyCode, b: Enum.KeyCode): boolean
	return UserInputService:IsKeyDown(a) or UserInputService:IsKeyDown(b)
end

local function axis(positive: boolean, negative: boolean): number
	return (if positive then 1 else 0) - (if negative then 1 else 0)
end

-- Starts from zero at the edge of the dead zone, and `curve` above 1 gives finer control near the centre
local function shape(value: number, curve: number): number
	local size = math.clamp((math.abs(value) - DEADZONE) / (0.97 - DEADZONE), 0, 1)
	return math.sign(value) * size ^ curve
end

function Input.read(): Reading
	local throttle, steer, handbrake, nitro, analog = 0, 0, false, false, false
	if not UserInputService:GetFocusedTextBox() then
		throttle = axis(key(K.W, K.Up), key(K.S, K.Down))
		steer = axis(key(K.D, K.Right), key(K.A, K.Left))
		handbrake = UserInputService:IsKeyDown(K.Space)
		nitro = key(K.LeftShift, K.RightShift)
	end
	if UserInputService.GamepadEnabled then
		for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			local code = state.KeyCode
			if code == K.Thumbstick1 then
				local stick = shape(state.Position.X, 1.4)
				if stick ~= 0 then
					steer, analog = stick, true
				end
			elseif code == K.ButtonR2 then
				throttle += math.max(0, shape(state.Position.Z, 1))
			elseif code == K.ButtonL2 then
				throttle -= math.max(0, shape(state.Position.Z, 1))
			elseif code == K.ButtonX then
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
		analog = analog,
	}
end

return Input
