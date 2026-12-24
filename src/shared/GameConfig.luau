--!strict
-- Global tuning values. Everything designers usually touch lives in the *Config modules.
return {
	Currency = "£",
	StartingCash = 300,
	StarterVehicle = "Hatchback",
	Winter = "Auto", -- snow and lights in town: "Auto" is December to February, or "On" / "Off"
	IntroEveryVisit = false, -- the opening cutscene normally plays on a player's first visit only

	-- studs/s -> displayed mph
	SpeedDisplayFactor = 0.85,

	Progression = {
		-- XP needed to go from level n to n + 1 = Base + Step * (n - 1) + Curve * (n - 1)^2: the first levels fly by
		BaseXP = 100,
		StepXP = 60,
		CurveXP = 8,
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
}
