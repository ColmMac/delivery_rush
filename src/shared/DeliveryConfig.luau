--!strict
-- Delivery types, pay and difficulty. Distances are road distances in studs.
export type DeliveryType = {
	id: string,
	name: string,
	icon: string,
	color: Color3,
	minLevel: number,
	minTier: number, -- vehicle tier the player must own
	weight: number,
	distance: { number }, -- min / max length of the drop-off leg
	basePay: number,
	payPerStud: number,
	refSpeed: number, -- average speed the time limit is built on
	grace: number, -- flat seconds added to the limit
	difficulty: number, -- 1-5 stars before modifiers
	xp: number,
	pickups: { string },
	dropoffs: { string },
}

local Types: { [string]: DeliveryType } = {
	Standard = {
		id = "Standard", name = "Standard", icon = "📦", color = Color3.fromRGB(63, 156, 235),
		minLevel = 1, minTier = 1, weight = 10, distance = { 380, 1150 },
		basePay = 75, payPerStud = 0.12, refSpeed = 27, grace = 16, difficulty = 1, xp = 25,
		pickups = { "Restaurant", "Shop" }, dropoffs = { "House", "Office" },
	},
	Express = {
		id = "Express", name = "Express", icon = "⚡", color = Color3.fromRGB(243, 156, 61),
		minLevel = 2, minTier = 1, weight = 7, distance = { 450, 1500 },
		basePay = 105, payPerStud = 0.17, refSpeed = 38, grace = 11, difficulty = 3, xp = 40,
		pickups = { "Restaurant", "Shop" }, dropoffs = { "House", "Office" },
	},
	LongDistance = {
		id = "LongDistance", name = "Long haul", icon = "🚚", color = Color3.fromRGB(125, 98, 196),
		minLevel = 3, minTier = 1, weight = 6, distance = { 1300, 2900 },
		basePay = 110, payPerStud = 0.16, refSpeed = 34, grace = 16, difficulty = 2, xp = 55,
		pickups = { "Warehouse" }, dropoffs = { "House", "Office", "Shop", "Restaurant" },
	},
	VIP = {
		id = "VIP", name = "VIP", icon = "👑", color = Color3.fromRGB(232, 184, 48),
		minLevel = 5, minTier = 3, weight = 5, distance = { 800, 2300 },
		basePay = 240, payPerStud = 0.27, refSpeed = 50, grace = 12, difficulty = 4, xp = 90,
		pickups = { "Restaurant", "Shop", "Office" }, dropoffs = { "Office", "House" },
	},
}

return {
	Types = Types,
	Order = { "Standard", "Express", "LongDistance", "VIP" },

	OfferCount = 3,
	RefreshCooldown = 15,
	PickupDistance = { 150, 1000 }, -- preferred road distance from player to pickup

	ZoneRadius = 17, -- studs from the kerbside stop
	StopSpeed = 9, -- must be slower than this to load / unload
	DwellTime = 1.0, -- seconds stationary in the zone

	PickupLegPay = 0.03, -- per stud driven empty
	LevelPayBonus = 0.03, -- per level above 1
	LevelTimeCut = 0.012, -- time limits tighten per level ...
	MinTimeFactor = 0.8, -- ... but never below this
	SpeedTip = 0.35, -- max tip, scaled by time left
	StreakBonus = 0.05, -- per consecutive on-time delivery
	StreakCap = 10,
	LatePay = 0.5, -- late parcels still earn something

	-- Anti-exploit: a leg finished faster than straightLine / (topSpeed * this) is held back
	MaxSpeedTolerance = 1.3,

	Items = {
		Restaurant = { "Hot lunch box", "Family feast", "Fresh dinner order", "Party platter", "Late breakfast" },
		Shop = { "Birthday present", "Grocery bag", "Click & collect order", "Gift hamper", "Fragile parcel" },
		Warehouse = { "Flat-pack wardrobe", "Pallet of parts", "Office supplies", "Restock crate", "New washing machine" },
		Office = { "Signed contracts", "Prototype case", "Board papers", "Sealed briefcase" },
	},
}
