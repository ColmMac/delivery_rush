--!strict
--[[
	Robux items. Create each one on the Creator Hub, then paste its number into `id`.
	While `id` is 0 the item is hidden from players, so the game is safe to run before the shop is set up.
	`robux` is only a suggested price; the shop shows the live price Roblox reports.

	House rules (keep them, most players are children): everything needed to progress is earnable by
	playing, prices are always visible, no fake discounts or countdowns, no paid random items, and
	offers never interrupt driving. Gifts carry ready-made notes, never text a player has typed.

	How to set up each one: docs/vault/Project/Publishing.md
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
	starter: boolean?, -- cash and boost are paid out once, when the pass is first seen to be bought
	treatMinutes: number?, -- 2x cash for everyone in the server
	event: string?, -- a town event (EventConfig.Town) this starts
	ad: boolean?, -- the reward for watching an ad; never shown as something to buy
	giftOf: string?, -- buys the item with this key for somebody else
	step: number?, -- its place on the cash track
	brings: string?, -- a step that also gives the pass with this key
}

local Passes: { Item } = {
	{
		key = "CourierPlus",
		id = 0,
		robux = 399,
		name = "Courier+ VIP",
		icon = "crown",
		text = "+25% cash from every delivery, a gold name, the VIP title and the Gilded wrap",
	},
	{ key = "PriorityDispatch", id = 0, robux = 149, name = "Priority Dispatch", icon = "phone", text = "A 4th job offer and instant refreshes" },
	{ key = "Overdrive", id = 0, robux = 199, name = "Overdrive", icon = "nitro", text = "Nitro recharges twice as fast" },
	{
		key = "ArmouredCargo",
		id = 0,
		robux = 149,
		name = "Armoured Cargo",
		icon = "shield",
		text = "Raiders do half the damage and need 60% longer to grab a parcel",
	},
	{
		key = "DepotManager",
		id = 0,
		robux = 199,
		name = "Depot Manager",
		icon = "depot",
		text = "Your safe holds three times as much, and couriers work 12 hours while you are away",
	},
	{
		key = "VoltEV",
		id = 0,
		robux = 449,
		name = "Volt EV",
		icon = "ev",
		text = "Legendary electric coupe with legendary pay. Never falls behind the best car you have bought",
		vehicle = "VoltEV",
	},
	{
		key = "BigRig",
		id = 0,
		robux = 599,
		name = "Big Stomper",
		icon = "monster",
		text = "Legendary monster truck with legendary pay. Never falls behind the best car you have bought",
		vehicle = "BigStomper",
	},
	{ key = "NumberPlate", id = 0, robux = 149, name = "Custom number plate", icon = "tag", text = "Your own words on the plates of every car you drive" },
	{ key = "HornPack", id = 0, robux = 99, name = "Horn Pack", icon = "siren", text = "Four more horns: truck, tune, duck and train" },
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
	-- a gamepass, so Roblox itself makes sure nobody buys it twice
	{
		key = "StarterPack",
		id = 0,
		robux = 99,
		name = "Starter Pack",
		icon = "gift",
		text = "£15,000, 30 minutes of 2x cash and the Airmail wrap",
		cash = 15000,
		boostMinutes = 30,
		starter = true,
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
	{ key = "CashVan", id = 0, robux = 1299, name = "Bank Van", icon = "truck", text = "£600,000", cash = 600000 },
	{ key = "CashBank", id = 0, robux = 2999, name = "Town Bank", icon = "depot", text = "£1,600,000", cash = 1600000 },
	{ key = "Boost30", id = 0, robux = 59, name = "2x Cash", icon = "double", text = "Double delivery cash for 30 minutes of play", boostMinutes = 30 },
	{ key = "StreakSaver", id = 0, robux = 25, name = "Streak Saver", icon = "saver", text = "Restore the streak you just lost" },
	-- for the whole server
	{
		key = "TownTreat",
		id = 0,
		robux = 149,
		name = "Treat the Town",
		icon = "heart",
		text = "2x cash for everybody in this server for 10 minutes, with your name on it",
		treatMinutes = 10,
	},
	{ key = "StartRush", id = 0, robux = 79, name = "Start a Rush Hour", icon = "chart", text = "Extra pay on every delivery in town", event = "RushHour" },
	{ key = "StartCrates", id = 0, robux = 79, name = "Start a Supply Drop", icon = "gift", text = "Crates of cash land all over town", event = "CrateDrop" },
	{ key = "StartInvasion", id = 0, robux = 79, name = "Start a UFO Invasion", icon = "ufo", text = "Saucers over the roads of the town", event = "Invasion" },
	{ key = "AdBoost", id = 0, robux = 15, name = "Ad reward", icon = "double", text = "2x cash for 10 minutes", boostMinutes = 10, ad = true },
}

-- The cash track: a row of prizes taken in order, each once per player. A step with FREE for an id is claimed for nothing,
-- the others are developer products. Saved as the number of steps taken, so only add to the end. Hidden until every paid
-- step has an id, or the row would stop half way. Each paid step is better value than the plain packs above.
local FREE = -1
local Track: { Item } = {
	{ key = "Track1", id = FREE, robux = 0, name = "Pocket Money", icon = "coin", text = "£1,500", cash = 1500 },
	{ key = "Track2", id = 0, robux = 39, name = "Cash Roll", icon = "cash", text = "£9,000", cash = 9000 },
	{ key = "Track3", id = 0, robux = 59, name = "2x Cash", icon = "double", text = "2x cash, 45 min", boostMinutes = 45 },
	{ key = "Track4", id = FREE, robux = 0, name = "Free Briefcase", icon = "briefcase", text = "£15,000", cash = 15000 },
	{ key = "Track5", id = 0, robux = 99, name = "Long 2x Cash", icon = "double", text = "2x cash, 90 min", boostMinutes = 90 },
	{ key = "Track6", id = 0, robux = 199, name = "Full Safe", icon = "safe", text = "£60,000", cash = 60000 },
	{ key = "Track7", id = 0, robux = 399, name = "Gold Stack", icon = "gold", text = "£150,000", cash = 150000 },
	{ key = "Track8", id = 0, robux = 799, name = "Volt EV and Cash", icon = "ev", text = "Volt EV + £300,000", cash = 300000, brings = "VoltEV" },
}

-- Gifts: Roblox only sells a gamepass to the person who will own it, so each thing that can be given away needs a developer
-- product of its own, at the same price. Leave them out of the Store tab ("Listed" off): a gift needs somebody to go to.
local Gifts: { { key: string, id: number } } = {
	{ key = "SeasonPass", id = 0 },
	{ key = "StarterPack", id = 0 },
	{ key = "CourierPlus", id = 0 },
	{ key = "PriorityDispatch", id = 0 },
	{ key = "Overdrive", id = 0 },
	{ key = "ArmouredCargo", id = 0 },
	{ key = "DepotManager", id = 0 },
	{ key = "VoltEV", id = 0 },
	{ key = "BigRig", id = 0 },
	{ key = "NumberPlate", id = 0 },
	{ key = "HornPack", id = 0 },
	{ key = "HexPulseWrap", id = 0 },
	{ key = "NebulaWrap", id = 0 },
	{ key = "RainbowPack", id = 0 },
	{ key = "ThunderPack", id = 0 },
	{ key = "CashSmall", id = 0 },
	{ key = "CashMedium", id = 0 },
	{ key = "CashLarge", id = 0 },
	{ key = "CashMega", id = 0 },
	{ key = "CashVan", id = 0 },
	{ key = "CashBank", id = 0 },
	{ key = "Boost30", id = 0 },
}

-- What can be written on a gift. Saved by index, so only add to the end.
local GiftNotes = { "Enjoy!", "Thanks for the help!", "Happy birthday!", "Merry Christmas!", "You're a great driver!", "See you on the road!", "Good luck!" }

-- A monthly subscription, made under Monetization > Subscriptions. Its id is text such as "EXP-1234"; "" keeps it hidden.
local Club = {
	key = "Club",
	subscription = "",
	robux = 249,
	name = "Courier Club",
	icon = "star",
	text = "Every day you play: a pay packet and 10 minutes of 2x cash. Plus the Club title. Renews monthly, cancel any time",
	cash = 2500, -- grows with level and best car, like all free cash
	boostMinutes = 10,
}

-- Rewarded video ads. Once Roblox has accepted the game for them, AdBoost above needs an id and this has to be true.
local Ads = { on = false, perDay = 3 }

-- Set to true once private servers have a price on the Creator Hub
local PrivateServers = false

local byKey: { [string]: Item }, passById: { [number]: Item }, productById: { [number]: Item } = {}, {}, {}
local isPass: { [string]: boolean } = {}
for _, item in Passes do
	byKey[item.key] = item
	isPass[item.key] = true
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

local trackOpen = true
for i, item in Track do
	item.step = i
	byKey[item.key] = item
	if item.id > 0 then
		productById[item.id] = item
	elseif item.robux > 0 then
		trackOpen = false
	end
end

local giftFor: { [string]: Item } = {} -- by the key of what is given
for _, gift in Gifts do
	local item = byKey[gift.key]
	local wrapped: Item = { key = `Gift{gift.key}`, id = gift.id, robux = item.robux, name = item.name, icon = item.icon, text = item.text, giftOf = gift.key }
	giftFor[gift.key] = wrapped
	if gift.id > 0 then
		productById[gift.id] = wrapped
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
	Track = Track,
	TrackOpen = trackOpen,
	ByKey = byKey,
	PassById = passById,
	ProductById = productById,
	packFor = packFor,
	packWith = packWith,
	CourierPlusBonus = 0.25,
	IsPass = isPass,
	GiftFor = giftFor,
	GiftNotes = GiftNotes,
	GiftCash = 200, -- for a gift somebody already has: this much game cash for each Robux it cost
	Club = Club,
	Ads = Ads,
	PrivateServers = PrivateServers,
}
