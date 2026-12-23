--!strict
-- Counts how long a drift is held and calls it out when it ends. The nitro it earns comes from DriveController.
local RunService = game:GetService("RunService")

local DriveController = require(script.Parent.DriveController)
local Store = require(script.Parent.Parent.Store)

local Drifts = {}
local SLIP, SPEED, GRACE, SHORTEST = 0.35, 30, 0.35, 0.9 -- same slip and speed that fill the nitro bar
local held, loose = 0, 0

function Drifts.name(seconds: number): string
	return if seconds >= 3.5 then "Unreal drift" elseif seconds >= 2 then "Great drift" else "Nice drift"
end

function Drifts.step(sliding: boolean, dt: number)
	if sliding then
		held += dt + loose -- a brief straightening does not end it
		loose = 0
	elseif held > 0 then
		loose += dt
		if loose > GRACE then
			if held >= SHORTEST then
				Store.set("Callout", string.format("%s  %.1fs", Drifts.name(held), held))
			end
			held, loose = 0, 0
		end
	end
end

function Drifts.start()
	DriveController.onImpact(function()
		held, loose = 0, 0 -- crashing out does not count
	end)
	RunService.Heartbeat:Connect(function(dt)
		local t = DriveController.telemetry
		Drifts.step(t.slip > SLIP and t.forwardSpeed > SPEED, dt)
	end)
end

return Drifts
