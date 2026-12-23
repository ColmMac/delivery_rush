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
	tip: number?, -- replaces PaceBonus
}

-- A twist that any offer may carry. `pay` and `time` multiply the base; `accel` slows the loaded car.
export type Modifier = {
	name: string,
	icon: string,
	blurb: string,
	color: Color3,
	weight: number,
	minLevel: number,
	pay: number,
	time: number,
	xp: number,
	accel: number?,
	grip: number?,
}

local Modifiers: { [string]: Modifier } = {
	BigTipper = {
		name = "Big tipper",
		icon = "💸",
		blurb = "This customer rounds up",
		color = Color3.fromRGB(63, 170, 110),
		weight = 5,
		minLevel = 1,
		pay = 1.35,
		time = 1,
		xp = 1,
	},
	Hurry = {
		name = "In a hurry",
		icon = "⏱️",
		blurb = "Less time, more money",
		color = Color3.fromRGB(226, 110, 60),
		weight = 4,
		minLevel = 2,
		pay = 1.6,
		time = 0.8,
		xp = 1.25,
	},
	Heavy = {
		name = "Heavy load",
		icon = "🏋️",
		blurb = "Your car will feel this one",
		color = Color3.fromRGB(110, 122, 150),
		weight = 4,
		minLevel = 2,
		pay = 1.45,
		time = 1.1,
		xp = 1.25,
		accel = 0.72,
		grip = 0.88,
	},
	Golden = {
		name = "Golden order",
		icon = "🌟",
		blurb = "Rare. Don't let it get away",
		color = Color3.fromRGB(214, 160, 30),
		weight = 1,
		minLevel = 2,
		pay = 2.75,
		time = 1,
		xp = 2,
	},
}

local Types: { [string]: DeliveryType } = {
	Standard = {
		id = "Standard",
		blurb = "An easy local run",
		name = "Standard",
		icon = "📦",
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
		dropoffs = { "House", "Office", "Civic" },
	},
	Express = {
		id = "Express",
		blurb = "Tight clock, better pay",
		name = "Express",
		icon = "⚡",
		color = Color3.fromRGB(243, 156, 61),
		minLevel = 2,
		minTier = 1,
		weight = 7,
		distance = { 450, 1500 },
		basePay = 110,
		payPerStud = 0.18,
		refSpeed = 43,
		grace = 10,
		difficulty = 3,
		xp = 40,
		pickups = { "Restaurant", "Shop" },
		dropoffs = { "House", "Office" },
	},
	LongDistance = {
		id = "LongDistance",
		blurb = "Across town from the depots",
		name = "Long haul",
		icon = "🚚",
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
		dropoffs = { "House", "Office", "Shop", "Restaurant", "Civic", "Medical" },
	},
	VIP = {
		id = "VIP",
		blurb = "Picky clients, big tips",
		name = "VIP",
		icon = "👑",
		color = Color3.fromRGB(232, 184, 48),
		minLevel = 5,
		minTier = 3,
		weight = 5,
		distance = { 800, 2300 },
		basePay = 215,
		payPerStud = 0.21,
		refSpeed = 58,
		grace = 10,
		difficulty = 4,
		xp = 90,
		pickups = { "Restaurant", "Shop", "Office" },
		dropoffs = { "Office", "House" },
	},
	MultiDrop = {
		id = "MultiDrop",
		blurb = "One pickup, several doors",
		name = "Multi-drop",
		icon = "📬",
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
		dropoffs = { "House", "Office", "Civic" },
		stops = { 2, 3 },
	},
	Fragile = {
		id = "Fragile",
		blurb = "Every crash costs you",
		name = "Fragile",
		icon = "🏺",
		color = Color3.fromRGB(242, 128, 170),
		minLevel = 3,
		minTier = 1,
		weight = 5,
		distance = { 500, 1500 },
		basePay = 170,
		payPerStud = 0.19,
		refSpeed = 27,
		grace = 18,
		difficulty = 3,
		xp = 60,
		pickups = { "Shop", "Office" },
		dropoffs = { "House", "Office", "Civic" },
		fragile = true,
	},
	Medical = {
		id = "Medical",
		blurb = "Every second you save pays",
		name = "Medical run",
		icon = "🚑",
		color = Color3.fromRGB(56, 178, 190),
		minLevel = 4,
		minTier = 1,
		weight = 5,
		distance = { 500, 1700 },
		basePay = 130,
		payPerStud = 0.18,
		refSpeed = 34,
		grace = 16,
		difficulty = 3,
		xp = 75,
		tip = 1.3,
		pickups = { "Medical" },
		dropoffs = { "House", "Civic", "Office" },
	},
	Secure = {
		id = "Secure",
		blurb = "Raiders WILL come for this",
		name = "Secure cargo",
		icon = "🚨",
		color = Color3.fromRGB(226, 80, 74),
		minLevel = 4,
		minTier = 1,
		weight = 4,
		distance = { 900, 2200 },
		basePay = 230,
		payPerStud = 0.21,
		refSpeed = 34,
		grace = 18,
		difficulty = 5,
		xp = 100,
		pickups = { "Warehouse", "Office" },
		dropoffs = { "Office", "House" },
	},
}

return {
	Types = Types,
	Modifiers = Modifiers,
	ModifierOrder = { "BigTipper", "Hurry", "Heavy", "Golden" },
	ModifierChance = 0.35, -- share of offers with a twist
	Order = { "Standard", "Express", "LongDistance", "VIP", "MultiDrop", "Fragile", "Medical", "Secure" },

	OfferCount = 3,
	RefreshCooldown = 15,
	PickupDistance = { 150, 1000 }, -- preferred road distance from player to pickup

	ZoneRadius = 17, -- studs from the kerbside stop
	PerfectRadius = 6, -- load or unload this close to the middle for a perfect stop
	PerfectBonus = 0.1, -- share of the fee when every stop is perfect
	StopSpeed = 9, -- must be slower than this to load / unload
	DwellTime = 1.0, -- seconds stationary in the zone

	-- The very first delivery is close by, short and generous with time
	Starter = { pickupDistance = { 90, 420 }, distance = { 260, 620 }, timeFactor = 1.5 },

	PickupLegPay = 0.03, -- per stud driven empty
	LevelPayBonus = 0.02, -- per level above 1
	LevelTimeCut = 0.012, -- time limits tighten per level ...
	MinTimeFactor = 0.8, -- ... but never below this
	MinTimeLimit = 16, -- seconds, however short and rushed the job
	PaceBonus = 0.8, -- most a fast delivery adds, as a share of the fee; see Pace
	StreakBonus = 0.03, -- per consecutive on-time delivery
	StreakCap = 10,
	LatePay = 0.5, -- late parcels still earn something

	-- Fragile cargo: sudden speed loss beyond what the brakes can do counts as a crash
	CrashThreshold = 26,
	DamagePerStud = 0.006,
	MaxDamagePerHit = 0.35,
	FragileFloor = 0.35, -- a wrecked parcel still pays this share

	-- Anti-exploit: a leg finished faster than straightLine / (topSpeed * this) is held back
	MaxSpeedTolerance = 1.6, -- covers nitro and engine upgrades

	Items = {
		Restaurant = { "Hot lunch box", "Family feast", "Fresh dinner order", "Party platter", "Late breakfast" },
		Shop = { "Birthday present", "Grocery bag", "Click & collect order", "Gift hamper", "Fragile parcel" },
		Warehouse = { "Flat-pack wardrobe", "Pallet of parts", "Office supplies", "Restock crate", "New washing machine" },
		Office = { "Signed contracts", "Prototype case", "Board papers", "Sealed briefcase" },
		Medical = { "Blood samples", "Repeat prescription", "Cooled vaccines", "First aid kits" },
	},
}
