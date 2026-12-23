--!strict
-- Resprays. Index 0 means factory colour. Saves store the index, so only ever add to the end.
-- `milestone` = { id, tier }: the paint is offered once that MilestoneConfig tier has been claimed.
export type Paint = { name: string, color: Color3, material: Enum.Material?, reflectance: number?, milestone: any? }

local Paints: { Paint } = {
	{ name = "Coral", color = Color3.fromRGB(242, 128, 102) },
	{ name = "Racing red", color = Color3.fromRGB(214, 52, 48) },
	{ name = "Sunset", color = Color3.fromRGB(243, 156, 61) },
	{ name = "Taxi", color = Color3.fromRGB(247, 201, 72) },
	{ name = "Lime", color = Color3.fromRGB(150, 205, 70) },
	{ name = "Rush green", color = Color3.fromRGB(25, 195, 125) },
	{ name = "Sky", color = Color3.fromRGB(96, 184, 236) },
	{ name = "Royal", color = Color3.fromRGB(52, 98, 200) },
	{ name = "Violet", color = Color3.fromRGB(125, 98, 196) },
	{ name = "Bubblegum", color = Color3.fromRGB(242, 140, 190) },
	{ name = "Pearl", color = Color3.fromRGB(240, 238, 230) },
	{ name = "Midnight", color = Color3.fromRGB(38, 42, 54) },
	{ name = "Copper", color = Color3.fromRGB(196, 118, 78), material = Enum.Material.Metal, reflectance = 0.12, milestone = { "deliveries", 2 } },
	{ name = "Chrome", color = Color3.fromRGB(214, 220, 228), material = Enum.Material.Metal, reflectance = 0.35, milestone = { "streak", 3 } },
	{ name = "Gold", color = Color3.fromRGB(232, 184, 70), material = Enum.Material.Metal, reflectance = 0.22, milestone = { "golden", 2 } },
	{ name = "Stealth", color = Color3.fromRGB(24, 26, 32), material = Enum.Material.Slate, milestone = { "raids", 2 } },
	{ name = "Porcelain", color = Color3.fromRGB(250, 250, 252), material = Enum.Material.Marble, milestone = { "fragile", 2 } },
	{ name = "Champion", color = Color3.fromRGB(94, 60, 190), material = Enum.Material.Metal, reflectance = 0.25, milestone = { "medals", 2 } },
	{ name = "Postcard", color = Color3.fromRGB(64, 190, 180), material = Enum.Material.Metal, reflectance = 0.2, milestone = { "sights", 3 } },
}
return Paints
