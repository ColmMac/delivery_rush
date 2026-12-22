--!strict
-- Underglow and the code that puts paint on a car model, shared by the real cars and the previews.
local PaintConfig = require(script.Parent.PaintConfig)

export type Glow = { name: string, color: Color3, milestone: { any } }

local CosmeticConfig = {}

-- Saves store the index, so only ever add to the end. 0 means off.
CosmeticConfig.Glows = {
	{ name = "Rush glow", color = Color3.fromRGB(25, 230, 140), milestone = { "deliveries", 1 } },
	{ name = "Ember glow", color = Color3.fromRGB(255, 110, 50), milestone = { "streak", 2 } },
	{ name = "Ocean glow", color = Color3.fromRGB(60, 150, 255), milestone = { "distance", 2 } },
	{ name = "Siren glow", color = Color3.fromRGB(255, 50, 70), milestone = { "raids", 1 } },
	{ name = "Rescue glow", color = Color3.fromRGB(90, 235, 240), milestone = { "medical", 1 } },
	{ name = "Royal glow", color = Color3.fromRGB(170, 90, 255), milestone = { "medals", 1 } },
} :: { Glow }

-- `claimed` maps milestone id to the number of tiers claimed
function CosmeticConfig.unlocked(item: any, claimed: { [string]: number }?): boolean
	local need = item.milestone
	return need == nil or ((claimed or {})[need[1]] or 0) >= need[2]
end

function CosmeticConfig.paint(model: Instance, index: number?)
	local paint = PaintConfig[index or 0]
	if not paint then
		return
	end
	for _, part in (model:FindFirstChild("Body") :: Instance):GetChildren() do
		if part:GetAttribute("Paint") and part:IsA("BasePart") then
			part.Color = paint.color
			part.Material = paint.material or Enum.Material.SmoothPlastic
			part.Reflectance = paint.reflectance or 0
		end
	end
end

return CosmeticConfig
