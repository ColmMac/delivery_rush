--!strict
-- Global tuning values. Everything designers usually touch lives in the *Config modules.
return {
	Currency = "£",
	StartingCash = 500,
	FirstDeliveryBonus = 500, -- brings the second car within reach of the first session
	FriendBonus = 0.1, -- extra delivery pay while a Roblox friend is in the server
	ResprayCost = 250,
	StarterVehicle = "Hatchback",

	-- studs/s -> displayed mph
	SpeedDisplayFactor = 0.85,

	Progression = {
		-- XP needed to go from level n to n + 1 = Base + Step * (n - 1)
		BaseXP = 100,
		StepXP = 60,
		MaxLevel = 30,
	},

	Data = {
		StoreName = "DeliveryRush_Player_v1",
		AutosaveInterval = 120,
		LockTimeout = 300, -- a lock older than this belongs to a dead server
		LockRetries = 5,
		LockRetryDelay = 5,
	},

	Vehicle = {
		SpawnCooldown = 3,
		ResetCooldown = 4,
		SpawnClearance = 20, -- studs between vehicles when choosing a kerb spot
		VoidY = -8, -- below this the car has gone for a swim
	},

	Dealership = {
		BuyRadius = 95, -- must be this close to the dealership to purchase
	},
}
