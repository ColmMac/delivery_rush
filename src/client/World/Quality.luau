--!strict
--[[
	How much scenery to draw. Level 0 is everything, 1 drops shadows and half the extras, 2 keeps only what matters for
	driving. The player can fix a level in the settings. On Auto it steps down when the frame rate stays low and never
	climbs back by itself, so the picture does not flicker between levels.
]]
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Settings = require(script.Parent.Parent.Settings)

local Quality = {}
Quality.level = 0
local LOW_FPS, WINDOW, STRIKES, SETTLE = 32, 4, 3, 25 -- three bad four-second windows in a row, after loading has settled
local FIXED: { [string]: number } = { High = 0, Medium = 1, Low = 2 }
local listeners: { (number) -> () } = {}

-- Pure rule: strikes so far and the frame rate of the last window -> new strikes, and whether to step down
function Quality.judge(strikes: number, fps: number): (number, boolean)
	strikes = if fps < LOW_FPS then strikes + 1 else 0
	if strikes >= STRIKES then
		return 0, true
	end
	return strikes, false
end

function Quality.onChanged(callback: (number) -> ())
	table.insert(listeners, callback)
	callback(Quality.level)
end

function Quality.set(level: number)
	Quality.level = level
	Lighting.GlobalShadows = level == 0
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	for _, effect in { Lighting:FindFirstChild("Bloom"), Lighting:FindFirstChild("SunRays"), terrain and terrain:FindFirstChild("Clouds") } :: { any } do
		effect.Enabled = level < 2
	end
	for _, callback in listeners do
		callback(level)
	end
end

function Quality.start()
	local frames, elapsed, strikes, settle = 0, 0, 0, SETTLE
	local fixed: number? = nil
	Settings.on(Settings.Graphics, function(choice)
		fixed = FIXED[choice]
		frames, elapsed, strikes, settle = 0, 0, 0, math.max(settle, 6)
		Quality.set(fixed or 0)
	end)
	RunService.Heartbeat:Connect(function(dt)
		if settle > 0 then
			settle -= dt
			return
		end
		if fixed or dt > 0.5 or Quality.level >= 2 then
			return -- a single long pause is an app switch, not a slow device
		end
		frames += 1
		elapsed += dt
		if elapsed >= WINDOW then
			local down
			strikes, down = Quality.judge(strikes, frames / elapsed)
			frames, elapsed = 0, 0
			if down then
				Quality.set(Quality.level + 1)
				settle = 6
			end
		end
	end)
end

return Quality
