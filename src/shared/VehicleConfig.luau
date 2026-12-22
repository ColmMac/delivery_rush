--!strict
-- Vehicle catalogue. Speeds are studs/s, accelerations studs/s^2.
export type VehicleStats = {
	id: string,
	name: string,
	tagline: string,
	price: number,
	tier: number,
	topSpeed: number,
	accel: number,
	brake: number,
	grip: number,
	reverseSpeed: number,
	steerLow: number, -- max wheel angle at a standstill, degrees
	steerHigh: number, -- max wheel angle at top speed, degrees
	payBonus: number, -- multiplier on every delivery
	bonusFor: string?, -- delivery type that gets an extra BonusAmount
	bonusAmount: number,
	enginePitch: { number }, -- playback speed at idle / at the limiter
	gears: number,
	pass: string?, -- gamepass key for exclusives
	level: number?, -- courier level needed to buy it
	character: string?, -- one-line handling note for the showroom
	-- handling character; leave out for the default feel
	drift: number?, -- share of grip left on the handbrake (default 0.42, lower slides more)
	steerRate: number?, -- how fast the wheel turns (default 1)
	lean: number?, -- body roll and dive (default 1)
	nitro: number?, -- nitro tank size (default 1)
}

local Catalogue: { VehicleStats } = {
	{
		id = "Hatchback", name = "Pip City", tagline = "Small, cheap and cheerful",
		price = 0, tier = 1, topSpeed = 84, accel = 36, brake = 80, grip = 120, reverseSpeed = 26,
		steerLow = 44, steerHigh = 5.5, payBonus = 1, bonusAmount = 0, character = "Nippy and forgiving", enginePitch = { 0.7, 1.75 }, gears = 5,
	},
	{
		id = "DeliveryVan", name = "Haulster", tagline = "Carries more, earns more",
		price = 2500, tier = 2, topSpeed = 88, accel = 34, brake = 74, grip = 112, reverseSpeed = 24,
		steerLow = 44, steerHigh = 5, payBonus = 1.25, character = "Steady, leans in corners", lean = 1.25, steerRate = 0.9, bonusFor = "LongDistance", bonusAmount = 0.15, enginePitch = { 0.55, 1.4 }, gears = 5,
	},
	{
		id = "Bramble", name = "Bramble 4x4", tagline = "Looks after the china",
		price = 4800, tier = 2, topSpeed = 98, accel = 42, brake = 92, grip = 128, reverseSpeed = 28,
		steerLow = 45, steerHigh = 5.2, payBonus = 1.3, bonusFor = "Fragile", bonusAmount = 0.25, enginePitch = { 0.5, 1.5 }, gears = 5,
		character = "Soft ride, strong brakes", lean = 1.45,
	},
	{
		id = "SportsSedan", name = "Strada S", tagline = "Quick, composed, VIP approved",
		price = 8000, tier = 3, topSpeed = 116, accel = 52, brake = 105, grip = 150, reverseSpeed = 30,
		steerLow = 43, steerHigh = 4.4, payBonus = 1.35, character = "Balanced and predictable", bonusFor = "Express", bonusAmount = 0.15, enginePitch = { 0.7, 1.9 }, gears = 6,
	},
	{
		id = "Colt", name = "Colt 72", tagline = "Sideways is a direction", level = 5,
		price = 13500, tier = 3, topSpeed = 130, accel = 66, brake = 98, grip = 134, reverseSpeed = 32,
		steerLow = 46, steerHigh = 4.6, payBonus = 1.45, bonusFor = "MultiDrop", bonusAmount = 0.2, enginePitch = { 0.45, 1.6 }, gears = 4,
		character = "Loves to drift, bigger nitro", drift = 0.3, lean = 1.3, nitro = 1.35,
	},
	{
		id = "Performance", name = "Kestrel GT", tagline = "Track manners, town plates",
		price = 20000, tier = 4, topSpeed = 144, accel = 68, brake = 130, grip = 178, reverseSpeed = 34,
		steerLow = 43, steerHigh = 3.8, payBonus = 1.55, level = 7, character = "Grips hard, stops harder", steerRate = 1.15, lean = 0.8, bonusFor = "Express", bonusAmount = 0.2, enginePitch = { 0.75, 2.1 }, gears = 6,
	},
	{
		id = "Titan", name = "Titan 750", tagline = "The whole street in one trip", level = 9,
		price = 34000, tier = 4, topSpeed = 104, accel = 36, brake = 84, grip = 118, reverseSpeed = 24,
		steerLow = 47, steerHigh = 4.6, payBonus = 2, bonusFor = "LongDistance", bonusAmount = 0.35, enginePitch = { 0.35, 1.05 }, gears = 7,
		character = "Slow and heavy, best paid per job", steerRate = 0.75, lean = 1.35, drift = 0.5,
	},
	{
		id = "Supercar", name = "Zenith V12", tagline = "The fastest parcel in town",
		price = 75000, tier = 5, topSpeed = 176, accel = 88, brake = 160, grip = 205, reverseSpeed = 38,
		steerLow = 42, steerHigh = 3.3, payBonus = 1.9, level = 12, character = "Glued down and very quick", steerRate = 1.2, lean = 0.65, bonusFor = "VIP", bonusAmount = 0.3, enginePitch = { 0.8, 2.4 }, gears = 7,
	},
	{
		id = "Aurora", name = "Aurora X", tagline = "Arrives before the order does", level = 18,
		price = 150000, tier = 5, topSpeed = 194, accel = 100, brake = 182, grip = 226, reverseSpeed = 40,
		steerLow = 42, steerHigh = 3, payBonus = 2.15, bonusFor = "VIP", bonusAmount = 0.35, enginePitch = { 0.85, 2.5 }, gears = 8,
		character = "The top of the ladder", steerRate = 1.25, lean = 0.55, nitro = 1.2,
	},
	{
		id = "VoltEV", name = "Volt EV", tagline = "Silent, sharp, slightly smug", pass = "VoltEV",
		price = 0, tier = 4, topSpeed = 138, accel = 86, brake = 128, grip = 172, reverseSpeed = 34,
		steerLow = 43, steerHigh = 3.9, payBonus = 1.5, character = "Instant pull, no gears", lean = 0.8, bonusFor = "Express", bonusAmount = 0.2, enginePitch = { 0.9, 2.6 }, gears = 1,
	},
	{
		id = "BigStomper", name = "Big Stomper", tagline = "Kerbs are a suggestion", pass = "BigRig",
		price = 0, tier = 4, topSpeed = 118, accel = 62, brake = 105, grip = 140, reverseSpeed = 34,
		steerLow = 46, steerHigh = 4.8, payBonus = 1.75, character = "Bouncy, tall and unbothered", lean = 1.6, bonusFor = "Secure", bonusAmount = 0.25, enginePitch = { 0.45, 1.3 }, gears = 4,
	},
}

local ById: { [string]: VehicleStats } = {}
for _, stats in Catalogue do
	ById[stats.id] = stats
end

return { List = Catalogue, ById = ById }
