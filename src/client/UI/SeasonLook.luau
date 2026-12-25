--!strict
-- The colours each season theme (SeasonConfig.Themes) wears in the shop and on its own page
local SeasonConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").SeasonConfig)

local rgb = Color3.fromRGB
type Look = { card: { Color3 }, band: { Color3 }, lights: { Color3 } }
local LOOKS: { [string]: Look } = {
	["Frost Run"] = {
		card = { rgb(150, 236, 255), rgb(28, 92, 200) },
		band = { rgb(24, 92, 190), rgb(70, 206, 240) },
		lights = { rgb(40, 140, 255), rgb(90, 240, 255), rgb(120, 90, 255) },
	},
	["Neon Nights"] = {
		card = { rgb(255, 110, 220), rgb(72, 24, 168) },
		band = { rgb(110, 26, 190), rgb(255, 70, 190) },
		lights = { rgb(255, 40, 190), rgb(90, 60, 255), rgb(30, 220, 255) },
	},
	["Harvest Haul"] = {
		card = { rgb(255, 196, 84), rgb(168, 60, 16) },
		band = { rgb(160, 60, 20), rgb(246, 156, 44) },
		lights = { rgb(255, 130, 30), rgb(200, 50, 30), rgb(255, 210, 80) },
	},
}

local SeasonLook = {}
function SeasonLook.of(id: number): Look
	return LOOKS[SeasonConfig.theme(id).name] or LOOKS["Frost Run"]
end
return SeasonLook
