--!strict
--[[
	Tells the server what only this device knows, for the charts that show why players leave (server/Analytics): which screen
	is open, how smoothly the game runs and how long nothing has been touched. No keys, no positions and no typed words.
]]
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(script.Parent.Net)
local Store = require(script.Parent.Store)
local DriveController = require(script.Parent.Drive.DriveController)
local Garage = require(script.Parent.UI.Garage)
local Kit = require(script.Parent.UI.Kit)
local Phone = require(script.Parent.UI.Phone)

local Track = {}
local LOOK = 0.2 -- seconds between two looks at the screen: a player may be gone a moment after opening one
local PULSE = 15 -- seconds between two reports of how the game runs

-- The screen in front, by the names in AnalyticsConfig.Screens, and the page of the garage
function Track.screen(): (string?, string?)
	if Store.get("Cutscene") then
		return "Intro", nil
	end
	local garage = Garage.page()
	if garage then
		return "Garage", garage
	end
	local top = Kit.topPanel()
	if not top then
		return nil, nil
	end
	return if top.Name == "Phone" then Phone.page() else top.Name, nil
end

function Track.start()
	local told, toldPage = nil :: string?, nil :: string?
	local touched, frames, since = os.clock(), 0, os.clock()
	local function touch()
		touched = os.clock()
	end
	UserInputService.InputBegan:Connect(touch)
	UserInputService.InputChanged:Connect(touch)
	local looked = 0
	RunService.Heartbeat:Connect(function(dt)
		frames += 1
		looked += dt
		if looked < LOOK then
			return
		end
		looked = 0
		local screen, page = Track.screen()
		if screen ~= told or page ~= toldPage then
			told, toldPage = screen, page
			Net.track("Screen", screen or false, page)
		end
		local now = os.clock()
		if math.abs(DriveController.telemetry.forwardSpeed) > 5 then
			touched = now -- a key held down says nothing
		end
		if now - since >= PULSE then
			Net.track("Pulse", math.floor(frames / (now - since) + 0.5), math.floor(now - touched))
			frames, since = 0, now
		end
	end)
end

return Track
