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
	blurb: string,
	stops: { number }?, -- min / max number of drop-offs
	fragile: boolean?, -- crashes reduce the pay
}

local Types: { [string]: DeliveryType } = {
	Standard = {
		id = "Standard",
		blurb = "An easy local run",
		name = "Standard",
		icon = "box",
		color = Color3.fromRGB(63, 156, 235),
		minLevel = 1,
		minTier = 1,
		weight = 10,
		distance = { 380, 1150 },
		basePay = 75,
		payPerStud = 0.12,
		refSpeed = 29,
		grace = 18,
		difficulty = 1,
		xp = 25,
		pickups = { "Restaurant", "Shop" },
		dropoffs = { "House", "Office" },
	},
	Express = {
		id = "Express",
		blurb = "Tight clock, better pay",
		name = "Express",
		icon = "express",
		color = Color3.fromRGB(243, 156, 61),
		minLevel = 2,
		minTier = 1,
		weight = 7,
		distance = { 450, 1500 },
		basePay = 105,
		payPerStud = 0.17,
		refSpeed = 38,
		grace = 11,
		difficulty = 3,
		xp = 40,
		pickups = { "Restaurant", "Shop" },
		dropoffs = { "House", "Office" },
	},
	LongDistance = {
		id = "LongDistance",
		blurb = "Across town from the depots",
		name = "Long haul",
		icon = "truck",
		color = Color3.fromRGB(125, 98, 196),
		minLevel = 3,
		minTier = 1,
		weight = 6,
		distance = { 1300, 2900 },
		basePay = 110,
		payPerStud = 0.16,
		refSpeed = 34,
		grace = 16,
		difficulty = 2,
		xp = 55,
		pickups = { "Warehouse" },
		dropoffs = { "House", "Office", "Shop", "Restaurant" },
	},
	VIP = {
		id = "VIP",
		blurb = "Picky clients, big tips",
		name = "VIP",
		icon = "crown",
		color = Color3.fromRGB(232, 184, 48),
		minLevel = 5,
		minTier = 3,
		weight = 5,
		distance = { 800, 2300 },
		basePay = 240,
		payPerStud = 0.27,
		refSpeed = 50,
		grace = 12,
		difficulty = 4,
		xp = 90,
		pickups = { "Restaurant", "Shop", "Office" },
		dropoffs = { "Office", "House" },
	},
	MultiDrop = {
		id = "MultiDrop",
		blurb = "One pickup, several doors",
		name = "Multi-drop",
		icon = "multi",
		color = Color3.fromRGB(47, 163, 154),
		minLevel = 2,
		minTier = 1,
		weight = 5,
		distance = { 250, 800 },
		basePay = 130,
		payPerStud = 0.15,
		refSpeed = 29,
		grace = 20,
		difficulty = 2,
		xp = 55,
		pickups = { "Shop", "Warehouse" },
		dropoffs = { "House", "Office" },
		stops = { 2, 3 },
	},
	Fragile = {
		id = "Fragile",
		blurb = "Half pay after one crash, lost after two",
		name = "Fragile",
		icon = "fragile",
		color = Color3.fromRGB(242, 128, 170),
		minLevel = 2,
		minTier = 1,
		weight = 6,
		distance = { 500, 1500 },
		basePay = 185,
		payPerStud = 0.19,
		refSpeed = 27,
		grace = 18,
		difficulty = 3,
		xp = 60,
		pickups = { "Shop", "Office" },
		dropoffs = { "House", "Office" },
		fragile = true,
	},
	Secure = {
		id = "Secure",
		blurb = "Raiders WILL come for this",
		name = "Secure cargo",
		icon = "safe",
		color = Color3.fromRGB(226, 80, 74),
		minLevel = 4,
		minTier = 1,
		weight = 4,
		distance = { 1700, 3600 }, -- room for a proper chase
		basePay = 260,
		payPerStud = 0.24,
		refSpeed = 34,
		grace = 18,
		difficulty = 5,
		xp = 100,
		pickups = { "Warehouse", "Office" },
		dropoffs = { "Office", "House" },
	},
}

-- Standard jobs show the parcel itself; every other kind has its own icon
local ITEM_ICONS: { [string]: string } = {
	["Hot lunch box"] = "lunch",
	["Family feast"] = "burger",
	["Fresh dinner order"] = "dinner",
	["Party platter"] = "platter",
	["Late breakfast"] = "coffee",
	["Birthday present"] = "gift",
	["Grocery bag"] = "grocery",
	["Gift hamper"] = "hamper",
	["Shoe box"] = "shoes",
}
local function icon(job: { type: string, item: string }): string
	return if job.type == "Standard" then ITEM_ICONS[job.item] or Types.Standard.icon else Types[job.type].icon
end

return {
	Types = Types,
	icon = icon,
	Order = { "Standard", "Express", "LongDistance", "VIP", "MultiDrop", "Fragile", "Secure" },

	OfferCount = 3,
	RefreshCooldown = 15,
	PickupDistance = { 150, 1000 }, -- preferred road distance from player to pickup
	Newcomer = { deliveries = 2, pickup = { 100, 420 }, distance = { 300, 600 } }, -- the first jobs are short hops with one parcel

	ZoneRadius = 24, -- studs from the kerbside stop
	RollSpeed = 45, -- loading works while rolling through the ring, up to this speed
	DwellTime = 0.6, -- seconds in the ring
	DwellDrain = 0.5, -- how fast the loading falls back outside the ring; a shove out of it does not start it again

	PickupLegPay = 0.03, -- per stud driven empty
	LevelPayBonus = 0.02, -- per level above 1
	LevelTimeCut = 0.02, -- time limits tighten per level ...
	MinTimeFactor = 0.7, -- ... but never below this
	SpeedTip = 0.35, -- max tip, scaled by time left
	StreakBonus = 0.03, -- per consecutive on-time delivery
	StreakCap = 10,
	LatePay = 0.5, -- late parcels still earn something

	-- Fragile cargo: sudden speed loss beyond what the brakes can do counts as a crash
	CrashThreshold = 26, -- studs a second: scrapes and bumps are let off
	CarCrash = 28, -- studs a second at which it met another car: those give way, so little speed is lost
	CrashDamage = 0.5, -- of the parcel, and so of the pay. With nothing left of it the delivery is lost
	CrashPause = 2, -- seconds in which one crash is only counted once
	PerfectBonus = 0.25, -- not a scratch on it

	-- Anti-exploit: a leg finished faster than straightLine / (topSpeed * this) is held back
	MaxSpeedTolerance = 1.6, -- covers nitro and engine upgrades

	Items = {
		Restaurant = { "Hot lunch box", "Family feast", "Fresh dinner order", "Party platter", "Late breakfast" },
		Shop = { "Birthday present", "Grocery bag", "Click & collect order", "Gift hamper", "Shoe box" },
		Warehouse = { "Flat-pack wardrobe", "Pallet of parts", "Office supplies", "Restock crate", "New washing machine" },
		Office = { "Signed contracts", "Prototype case", "Board papers", "Sealed briefcase" },
	},
}
