--!strict
--[[
	Robux items. Create each one on the Creator Hub, then paste its number into `id`.
	While `id` is 0 the item is hidden from players, so the game is safe to run before the shop is set up.
	`robux` is only a suggested price; the shop shows the live price Roblox reports.

	House rules (keep them, most players are children): everything needed to progress is earnable by
	playing, prices are always visible, no fake discounts or countdowns, no paid random items, and
	offers never interrupt driving.
]]
export type Item = {
	key: string,
	id: number,
	robux: number,
	name: string,
	icon: string,
	text: string,
	vehicle: string?,
	cash: number?,
	boostMinutes: number?,
}

local Passes: { Item } = {
	{ key = "CourierPlus", id = 0, robux = 299, name = "Courier+", icon = "star", text = "+25% cash from every delivery, forever" },
	{ key = "PriorityDispatch", id = 0, robux = 149, name = "Priority Dispatch", icon = "phone", text = "A 4th job offer and instant refreshes" },
	{ key = "Overdrive", id = 0, robux = 199, name = "Overdrive", icon = "nitro", text = "Nitro recharges twice as fast" },
	{ key = "ArmouredCargo", id = 0, robux = 149, name = "Armoured Cargo", icon = "shield", text = "Raiders take twice as long to grab your parcel" },
	{ key = "VoltEV", id = 0, robux = 449, name = "Volt EV", icon = "ev", text = "Exclusive electric coupe with savage acceleration", vehicle = "VoltEV" },
	{ key = "BigRig", id = 0, robux = 599, name = "Big Stomper", icon = "monster", text = "Exclusive monster truck. Huge pay bonus", vehicle = "BigStomper" },
}

local Products: { Item } = {
	{ key = "CashSmall", id = 0, robux = 49, name = "Glovebox Cash", icon = "cash", text = "£2,500", cash = 2500 },
	{ key = "CashMedium", id = 0, robux = 149, name = "Briefcase", icon = "briefcase", text = "£9,000", cash = 9000 },
	{ key = "CashLarge", id = 0, robux = 399, name = "Safe", icon = "safe", text = "£28,000", cash = 28000 },
	{ key = "CashMega", id = 0, robux = 799, name = "Vault", icon = "gold", text = "£65,000", cash = 65000 },
	{ key = "Boost30", id = 0, robux = 59, name = "2x Cash", icon = "rocket", text = "Double delivery cash for 30 minutes of play", boostMinutes = 30 },
	{ key = "StreakSaver", id = 0, robux = 25, name = "Streak Saver", icon = "saver", text = "Restore the on-time streak you just lost" },
}

local byKey, passById, productById = {}, {}, {}
for _, item in Passes do
	byKey[item.key] = item
	if item.id > 0 then
		passById[item.id] = item
	end
end
for _, item in Products do
	byKey[item.key] = item
	if item.id > 0 then
		productById[item.id] = item
	end
end

-- Smallest cash pack that covers a shortfall
local function packFor(shortfall: number): Item?
	for _, item in Products do
		if item.cash and item.cash >= shortfall and item.id > 0 then
			return item
		end
	end
	return nil
end

return {
	Passes = Passes,
	Products = Products,
	ByKey = byKey,
	PassById = passById,
	ProductById = productById,
	packFor = packFor,
	CourierPlusBonus = 0.25,
}
