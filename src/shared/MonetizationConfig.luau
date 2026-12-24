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
	gives: { string }?, -- a pack: the keys of the passes inside it
	season: boolean?, -- unlocks the paid track of the season it is bought in
}

local Passes: { Item } = {
	{ key = "CourierPlus", id = 0, robux = 299, name = "Courier+", icon = "star", text = "+25% cash from every delivery, forever" },
	{ key = "PriorityDispatch", id = 0, robux = 149, name = "Priority Dispatch", icon = "phone", text = "A 4th job offer and instant refreshes" },
	{ key = "Overdrive", id = 0, robux = 199, name = "Overdrive", icon = "nitro", text = "Nitro recharges twice as fast" },
	{ key = "ArmouredCargo", id = 0, robux = 149, name = "Armoured Cargo", icon = "shield", text = "Raiders do half the damage to your car" },
	{ key = "VoltEV", id = 0, robux = 449, name = "Volt EV", icon = "ev", text = "Exclusive electric coupe with savage acceleration", vehicle = "VoltEV" },
	{ key = "BigRig", id = 0, robux = 599, name = "Big Stomper", icon = "monster", text = "Exclusive monster truck. Huge pay bonus", vehicle = "BigStomper" },
	{ key = "HexPulseWrap", id = 0, robux = 199, name = "Hex pulse wrap", icon = "spray", text = "Animated wrap for all your cars. Fit it in the garage" },
	{ key = "NebulaWrap", id = 0, robux = 199, name = "Nebula wrap", icon = "spray", text = "Animated wrap for all your cars. Fit it in the garage" },
	{
		key = "RainbowGlow",
		id = 0,
		robux = 99,
		name = "Rainbow glow",
		icon = "bulb",
		text = "Colour-changing underglow for all your cars. Fit it in the garage",
	},
	{ key = "RainbowSmoke", id = 0, robux = 99, name = "Rainbow smoke", icon = "tyre", text = "Rainbow tyre smoke for all your cars. Fit it in the garage" },
	{
		key = "RainbowFlames",
		id = 0,
		robux = 99,
		name = "Rainbow flames",
		icon = "flame",
		text = "Rainbow nitro flames for all your cars. Fit it in the garage",
	},
	{
		key = "RainbowMarks",
		id = 0,
		robux = 99,
		name = "Rainbow skid marks",
		icon = "spray",
		text = "Rainbow skid marks for all your cars. Fit it in the garage",
	},
	{ key = "ThunderGlow", id = 0, robux = 99, name = "Thunder glow", icon = "bulb", text = "Lightning running round your car. Fit it in the garage" },
	{
		key = "ThunderSmoke",
		id = 0,
		robux = 99,
		name = "Thunder smoke",
		icon = "tyre",
		text = "Storm cloud tyre smoke for all your cars. Fit it in the garage",
	},
	{
		key = "ThunderFlames",
		id = 0,
		robux = 99,
		name = "Thunder flames",
		icon = "flame",
		text = "Electric nitro flames for all your cars. Fit it in the garage",
	},
	{
		key = "ThunderMarks",
		id = 0,
		robux = 99,
		name = "Thunder skid marks",
		icon = "spray",
		text = "Lightning skid marks for all your cars. Fit it in the garage",
	},
	-- packs: one gamepass that brings everything in `gives`
	{
		key = "RainbowPack",
		id = 0,
		robux = 299,
		name = "Rainbow Pack",
		icon = "star",
		text = "All four Rainbow effects, for all your cars",
		gives = { "RainbowGlow", "RainbowSmoke", "RainbowFlames", "RainbowMarks" },
	},
	{
		key = "ThunderPack",
		id = 0,
		robux = 299,
		name = "Thunder Pack",
		icon = "bolt",
		text = "All four Thunder effects, for all your cars",
		gives = { "ThunderGlow", "ThunderSmoke", "ThunderFlames", "ThunderMarks" },
	},
}

local Products: { Item } = {
	-- a product and not a gamepass, because it is for one season at a time
	{ key = "SeasonPass", id = 0, robux = 399, name = "Season Pass", icon = "trophy", text = "A second prize on every season step", season = true },
	{ key = "CashSmall", id = 0, robux = 49, name = "Glovebox Cash", icon = "cash", text = "£8,000", cash = 8000 },
	{ key = "CashMedium", id = 0, robux = 149, name = "Briefcase", icon = "briefcase", text = "£30,000", cash = 30000 },
	{ key = "CashLarge", id = 0, robux = 399, name = "Safe", icon = "safe", text = "£100,000", cash = 100000 },
	{ key = "CashMega", id = 0, robux = 799, name = "Vault", icon = "gold", text = "£250,000", cash = 250000 },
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

-- The pack a pass is also part of
local function packWith(key: string): Item?
	for _, item in Passes do
		if item.gives and table.find(item.gives, key) then
			return item
		end
	end
	return nil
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
	packWith = packWith,
	CourierPlusBonus = 0.25,
}
