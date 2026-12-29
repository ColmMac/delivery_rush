--!strict
-- Honking. The driver hears it at once; the server passes it on by changing HornAt on the car, for everybody else.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local HornConfig = require(Shared.HornConfig)

local Audio = require(script.Parent.Audio)
local DriveController = require(script.Parent.Drive.DriveController)
local Net = require(script.Parent.Net)

local Horn = {}
local last = 0

local function sound(model: Model)
	local chassis = model:FindFirstChild("Chassis")
	local horn = HornConfig.ByKey[model:GetAttribute("Horn") :: any] or HornConfig.List[1]
	if chassis then
		Audio.playAt(horn.sound, chassis :: BasePart)
	end
end

function Horn.honk()
	local ride = DriveController.ride
	if ride and os.clock() - last >= HornConfig.Every then
		last = os.clock()
		sound(ride.model)
		task.spawn(Net.call, "Horn")
	end
end

-- Listens to the horn of a car that has just appeared
function Horn.follow(model: Model): RBXScriptConnection
	return model:GetAttributeChangedSignal("HornAt"):Connect(function()
		local ride = DriveController.ride
		if not ride or ride.model ~= model then
			sound(model)
		end
	end)
end

return Horn
