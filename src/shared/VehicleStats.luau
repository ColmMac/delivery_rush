--!strict
-- Resolves a vehicle's catalogue entry plus its purchased upgrades into the numbers the physics uses.
local VehicleConfig = require(script.Parent.VehicleConfig)

local VehicleStats = {}

VehicleStats.UpgradeOrder = { "Engine", "Tyres", "Brakes", "Nitro" }
VehicleStats.MaxUpgrade = 5
VehicleStats.Upgrades = {
	Engine = { name = "Engine", icon = "🔧", text = "+3% top speed, +5% acceleration" },
	Tyres = { name = "Tyres", icon = "🛞", text = "+5% cornering grip" },
	Brakes = { name = "Brakes", icon = "🛑", text = "+8% braking" },
	Nitro = { name = "Nitro", icon = "🔥", text = "+15% nitro capacity" },
}

-- Upgrades cost a slice of the car's value so they stay relevant for every tier
function VehicleStats.upgradeCost(id: string, level: number): number
	local car = VehicleConfig.ById[id]
	local base = if car.pass then 8000 else math.max(car.price, 1500)
	return math.floor(base * (0.04 + 0.022 * level) / 25 + 0.5) * 25
end

function VehicleStats.effective(id: string, upgrades: { [string]: number }?): any
	local out = table.clone(VehicleConfig.ById[id]) :: any
	local u: { [string]: number } = upgrades or {}
	out.topSpeed *= 1 + 0.03 * (u.Engine or 0)
	out.accel *= 1 + 0.05 * (u.Engine or 0)
	out.grip *= 1 + 0.05 * (u.Tyres or 0)
	out.brake *= 1 + 0.08 * (u.Brakes or 0)
	out.nitroSize = (out.nitro or 1) * (1 + 0.15 * (u.Nitro or 0))
	return out
end

return VehicleStats
