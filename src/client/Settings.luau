--!strict
-- The player's settings on this device. Changes take effect at once and are saved a moment later.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local SettingsConfig = require(Shared.SettingsConfig)
local Net = require(script.Parent.Net)
local Store = require(script.Parent.Store)

local Settings = {}
-- which of the two graphics settings this device uses
Settings.Graphics = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then "graphicsTouch" else "graphics"

local SAVE_AFTER, RETRY, TRIES = 0.6, 2, 5
local KMH = 1.609
local values = SettingsConfig.clean(nil)
local listeners: { [string]: { (any) -> () } } = {}
local changed: { [string]: boolean } = {} -- by the player since joining, so a save that arrives late does not undo it
local loaded = false
local saves = 0

function Settings.get(key: string): any
	return values[key]
end

-- Calls back now and on every change
function Settings.on(key: string, callback: (any) -> ())
	listeners[key] = listeners[key] or {}
	table.insert(listeners[key], callback)
	callback(values[key])
end

local function put(key: string, value: any)
	if values[key] == value then
		return
	end
	values[key] = value
	for _, callback in listeners[key] or {} do
		callback(value)
	end
end

-- Waits for the last of a run of changes, such as a slider being dragged
local function save()
	saves += 1
	local mine = saves
	task.delay(SAVE_AFTER, function()
		for _ = 1, TRIES do
			if mine ~= saves or not loaded or Net.call("SaveSettings", values) then
				return
			end
			task.wait(RETRY)
		end
	end)
end

function Settings.set(key: string, value: any)
	if values[key] ~= value then
		changed[key] = true
		put(key, value)
		save()
	end
end

function Settings.reset()
	for _, setting in SettingsConfig.List do
		Settings.set(setting.key, setting.default)
	end
end

-- A speed in the player's own units, and what to call them
function Settings.speed(studs: number): (number, string)
	local mph = studs * GameConfig.SpeedDisplayFactor
	return math.floor(mph * (if values.units == "MPH" then 1 else KMH) + 0.5), values.units
end

Store.on("Settings", function(saved)
	for key, value in SettingsConfig.clean(saved) do
		if not changed[key] then
			put(key, value)
		end
	end
	if not loaded then
		loaded = true
		if next(changed) then
			save()
		end
	end
end)

return Settings
