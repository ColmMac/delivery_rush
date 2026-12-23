--!strict
-- Looks and noises that change nothing about how a car drives. Bought with cash, or earned with a gold badge.
export type Item = {
	id: string,
	slot: string,
	name: string,
	icon: string?,
	color: Color3?,
	price: number?,
	badge: string?,
	sound: string?,
	speed: number?,
	rainbow: boolean?,
}

local List: { Item } = {
	{ id = "GlowGreen", slot = "Glow", name = "Mint", color = Color3.fromRGB(40, 230, 150), price = 1500 },
	{ id = "GlowBlue", slot = "Glow", name = "Ice", color = Color3.fromRGB(70, 170, 255), price = 1500 },
	{ id = "GlowPink", slot = "Glow", name = "Bubblegum", color = Color3.fromRGB(255, 110, 200), price = 3000 },
	{ id = "GlowAmber", slot = "Glow", name = "Sunset", color = Color3.fromRGB(255, 160, 50), price = 3000 },
	{ id = "GlowWhite", slot = "Glow", name = "Moonlight", color = Color3.fromRGB(240, 245, 255), price = 6000 },
	{ id = "GlowRainbow", slot = "Glow", name = "Rainbow", color = Color3.fromRGB(255, 90, 90), rainbow = true, badge = "Drift" },

	{ id = "TrailBlue", slot = "Trail", name = "Skyline", color = Color3.fromRGB(90, 180, 255), price = 2000 },
	{ id = "TrailRed", slot = "Trail", name = "Tail lights", color = Color3.fromRGB(255, 80, 70), price = 2000 },
	{ id = "TrailPurple", slot = "Trail", name = "Neon", color = Color3.fromRGB(190, 110, 255), price = 4000 },
	{ id = "TrailMint", slot = "Trail", name = "Mint", color = Color3.fromRGB(60, 240, 170), price = 4000 },
	{ id = "TrailFire", slot = "Trail", name = "Fire", color = Color3.fromRGB(255, 140, 40), badge = "Streak" },
	{ id = "TrailGold", slot = "Trail", name = "Gold", color = Color3.fromRGB(255, 210, 80), badge = "Parcels" },

	{ id = "HornLow", slot = "Horn", name = "Lorry", icon = "🚛", sound = "HornBig", speed = 1, price = 800 },
	{ id = "HornHigh", slot = "Horn", name = "Beep beep", icon = "🐤", sound = "Horn", speed = 1.5, price = 800 },
	{ id = "HornShip", slot = "Horn", name = "Ferry", icon = "⛴️", sound = "HornBig", speed = 0.6, price = 2500 },
	{ id = "HornFanfare", slot = "Horn", name = "Ta-da!", icon = "🎺", sound = "Fanfare", speed = 1.1, badge = "Bullseye" },
}
local ById: { [string]: Item } = {}
for _, item in List do
	ById[item.id] = item
end
return { List = List, ById = ById, Slots = { "Glow", "Trail", "Horn" }, SlotNames = { Glow = "Underglow", Trail = "Trail", Horn = "Horn" } }
