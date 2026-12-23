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
	voice: string, -- which engine recording: Small, Big or Electric
	pass: string?, -- gamepass key for exclusives
}

local Catalogue: { VehicleStats } = {
	{
		id = "Hatchback", name = "Pip City", tagline = "Small, cheap and cheerful",
		price = 0, tier = 1, topSpeed = 84, accel = 36, brake = 80, grip = 120, reverseSpeed = 26,
		steerLow = 44, steerHigh = 5.5, payBonus = 1, bonusAmount = 0, enginePitch = { 0.7, 1.75 }, gears = 5, voice = "Small",
	},
	{
		id = "DeliveryVan", name = "Haulster", tagline = "Carries more, earns more",
		price = 2500, tier = 2, topSpeed = 88, accel = 34, brake = 74, grip = 112, reverseSpeed = 24,
		steerLow = 44, steerHigh = 5, payBonus = 1.25, bonusFor = "LongDistance", bonusAmount = 0.15, enginePitch = { 0.55, 1.4 }, gears = 5, voice = "Small",
	},
	{
		id = "SportsSedan", name = "Strada S", tagline = "Quick, composed, VIP approved",
		price = 8000, tier = 3, topSpeed = 116, accel = 52, brake = 105, grip = 150, reverseSpeed = 30,
		steerLow = 43, steerHigh = 4.4, payBonus = 1.35, bonusFor = "Express", bonusAmount = 0.15, enginePitch = { 0.7, 1.9 }, gears = 6, voice = "Small",
	},
	{
		id = "Performance", name = "Kestrel GT", tagline = "Track manners, town plates",
		price = 20000, tier = 4, topSpeed = 144, accel = 68, brake = 130, grip = 178, reverseSpeed = 34,
		steerLow = 43, steerHigh = 3.8, payBonus = 1.55, bonusFor = "Express", bonusAmount = 0.2, enginePitch = { 0.75, 2.1 }, gears = 6, voice = "Big",
	},
	{
		id = "Supercar", name = "Zenith V12", tagline = "The fastest parcel in town",
		price = 60000, tier = 5, topSpeed = 176, accel = 88, brake = 160, grip = 205, reverseSpeed = 38,
		steerLow = 42, steerHigh = 3.3, payBonus = 1.9, bonusFor = "VIP", bonusAmount = 0.3, enginePitch = { 0.8, 2.4 }, gears = 7, voice = "Small",
	},
	{
		id = "VoltEV", name = "Volt EV", tagline = "Silent, sharp, slightly smug", pass = "VoltEV",
		price = 0, tier = 4, topSpeed = 138, accel = 86, brake = 128, grip = 172, reverseSpeed = 34,
		steerLow = 43, steerHigh = 3.9, payBonus = 1.5, bonusFor = "Express", bonusAmount = 0.2, enginePitch = { 0.9, 2.6 }, gears = 1, voice = "Electric",
	},
	{
		id = "BigStomper", name = "Big Stomper", tagline = "Kerbs are a suggestion", pass = "BigRig",
		price = 0, tier = 4, topSpeed = 118, accel = 62, brake = 105, grip = 140, reverseSpeed = 34,
		steerLow = 46, steerHigh = 4.8, payBonus = 1.75, bonusFor = "Secure", bonusAmount = 0.25, enginePitch = { 0.45, 1.3 }, gears = 4, voice = "Big",
	},
}

local ById: { [string]: VehicleStats } = {}
for _, stats in Catalogue do
	ById[stats.id] = stats
end

return { List = Catalogue, ById = ById }
