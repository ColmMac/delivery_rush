--!strict
-- Every setting a player can change, what it starts as and what it may be. Saved with the player; see client/Settings.
export type Setting = { key: string, default: any, options: { any }? } -- without options: a whole number from 0 to 100

local SettingsConfig = {}
local LEVELS = { "Auto", "Low", "Medium", "High" }

SettingsConfig.List = {
	-- a phone and a computer each keep their own
	{ key = "graphics", default = "Auto", options = LEVELS },
	{ key = "graphicsTouch", default = "Auto", options = LEVELS },
	{ key = "showFps", default = false, options = { true, false } },

	{ key = "volume", default = 100 }, -- everything; the three below are shares of it, named after the groups in SoundConfig
	{ key = "Music", default = 100 },
	{ key = "World", default = 100 },
	{ key = "Interface", default = 100 },

	{ key = "shake", default = true, options = { true, false } },
	{ key = "camera", default = "Normal", options = { "Close", "Normal", "Far" } },
	{ key = "units", default = "MPH", options = { "MPH", "KM/H" } },
} :: { Setting }

-- A full set of settings from anything at all: unknown ones are dropped, missing or bad ones go back to the default
function SettingsConfig.clean(raw: any): { [string]: any }
	local clean = {}
	for _, setting in SettingsConfig.List do
		local value = if type(raw) == "table" then raw[setting.key] else nil
		if setting.options then
			clean[setting.key] = if value ~= nil and table.find(setting.options, value) then value else setting.default
		else
			clean[setting.key] = if type(value) == "number" and value == value then math.clamp(math.floor(value), 0, 100) else setting.default
		end
	end
	return clean
end

return SettingsConfig
