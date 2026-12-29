--!strict
-- Merges keyboard, gamepad and on-screen controls into one driving input.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Input = {}

-- swing: only from a touch screen, how far past full lock the thumb is (VehicleDynamics)
export type Reading = { throttle: number, steer: number, handbrake: boolean, nitro: boolean, analog: boolean, swing: number? }

-- written by UI/Controls. steer: -1 to 1; swing: 0 to 1; shown: there are buttons on the screen to drive with
Input.touch = { steer = 0, swing = 0, gas = false, brake = false, nitro = false, shown = false }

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
	-- with a button of a menu selected, the stick and A belong to the menu
	local browsing = GuiService.SelectedObject ~= nil
	if UserInputService.GamepadEnabled then
		for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			local code = state.KeyCode
			if code == K.Thumbstick1 then
				local stick = shape(state.Position.X, 1.4)
				if stick ~= 0 and not browsing then
					steer, analog = stick, true
				end
			elseif code == K.ButtonR2 then
				throttle += math.max(0, shape(state.Position.Z, 1))
			elseif code == K.ButtonL2 then
				throttle -= math.max(0, shape(state.Position.Z, 1))
			elseif code == K.ButtonX then
				handbrake = handbrake or (state.Position.Z > 0.5 and not browsing)
			elseif code == K.ButtonA then
				nitro = nitro or (state.Position.Z > 0.5 and not browsing)
			end
		end
	end
	local touch = Input.touch
	-- one thumb cannot hold two pedals, so nitro is gas as well
	throttle += axis(touch.gas or touch.nitro, touch.brake)
	local swing: number? = if touch.shown and steer == 0 then touch.swing else nil
	steer += touch.steer
	return {
		throttle = math.clamp(throttle, -1, 1),
		steer = math.clamp(steer, -1, 1),
		handbrake = handbrake,
		nitro = nitro or touch.nitro,
		analog = analog,
		swing = swing,
	}
end

return Input
