--!strict
-- Which map the player is on. The server decides; this passes it on to whatever has to look different. A race takes place at the
-- speedway in the first town, wherever somebody works.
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
	local function look()
		local profile = Store.get("Profile")
		if not profile then
			return
		end
		local map = if Store.get("Race") then MapConfig.Home else MapConfig.ById[profile.map] or MapConfig.Home
		if known and map == Here.map then
			return
		end
		known, Here.map = true, map
		for _, callback in listeners do
			task.spawn(callback, map)
		end
	end
	Store.on("Profile", look)
	Store.on("Race", look)
end

return Here
