--!strict
-- Keeps each player's settings with their save. They only change what that player sees and hears.
local SettingsConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").SettingsConfig)
local DataService = require(script.Parent.DataService)
local Network = require(script.Parent.Network)

local SettingsService = {}

function SettingsService.push(player: Player)
	local data = DataService.get(player)
	if data then
		Network.send(player, "Settings", data.settings)
	end
end

function SettingsService.set(player: Player, raw: unknown): (boolean, string?)
	local data = DataService.get(player)
	if not data or type(raw) ~= "table" then
		return false
	end
	data.settings = SettingsConfig.clean(raw)
	return true
end

function SettingsService.start()
	Network.handle("SaveSettings", 0.5, SettingsService.set)
end

return SettingsService
