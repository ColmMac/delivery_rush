--!strict
-- Which map the player is on. The server decides; this passes it on to whatever has to look different.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapConfig = require(ReplicatedStorage:WaitForChild("Shared").MapConfig)
local Store = require(script.Parent.Parent.Store)

local Here = {}
Here.map = MapConfig.Home

local known = false
local listeners: { (MapConfig.Map) -> () } = {}

-- Calls back as soon as the map is known, and again after travelling
function Here.on(callback: (MapConfig.Map) -> ())
	table.insert(listeners, callback)
	if known then
		task.spawn(callback, Here.map)
	end
end

function Here.start()
	Store.on("Profile", function(profile)
		local map = MapConfig.ById[profile.map] or MapConfig.Home
		if known and map == Here.map then
			return
		end
		known, Here.map = true, map
		for _, callback in listeners do
			task.spawn(callback, map)
		end
	end)
end

return Here
