--!strict
--[[
	Resolves a vehicle's catalogue entry plus its fitted parts into the numbers the physics uses.
	Every part comes as stock and three stages. Stages are bought in order, and each has its own model
	(ReplicatedStorage.Assets.Parts.Engine0 to Engine3 and so on, made by tools/parts).
]]
local VehicleConfig = require(script.Parent.VehicleConfig)

export type Stage = { name: string, text: string }
export type Part = { name: string, icon: string, text: string, stages: { Stage } } -- stages[1] is stock

local VehicleStats = {}

VehicleStats.UpgradeOrder = { "Engine", "Gearbox", "Tyres", "Brakes", "Suspension", "Nitro" }
VehicleStats.MaxUpgrade = 3
VehicleStats.Upgrades = {
	Engine = {
		name = "Engine",
		icon = "wrench",
		text = "More power: +4% top speed and +6% launch a stage",
		stages = {
			{ name = "Factory four", text = "Does the job" },
			{ name = "Cold air intake", text = "Breathes better, pulls harder" },
			{ name = "Turbo V8", text = "Twice the cylinders and a big turbo" },
			{ name = "Supercharged V8", text = "Blower, twin turbos, eight gold trumpets" },
		},
	},
	Gearbox = {
		name = "Gearbox",
		icon = "gauge",
		text = "Quicker shifts: +3% launch and +1% top speed a stage",
		stages = {
			{ name = "Factory box", text = "Takes its time" },
			{ name = "Short shifter", text = "A shorter lever between gears" },
			{ name = "Close ratio", text = "Keeps the engine on the boil" },
			{ name = "Sequential", text = "Race gears, one flick a shift" },
		},
	},
	Tyres = {
		name = "Tyres",
		icon = "tyre",
		text = "Holds the road: +6% grip a stage",
		stages = {
			{ name = "Road tyres", text = "Long lasting, not much bite" },
			{ name = "Sport tyres", text = "Softer and wider" },
			{ name = "Semi slicks", text = "Track rubber that is still road legal" },
			{ name = "Full slicks", text = "As sticky as it gets" },
		},
	},
	Brakes = {
		name = "Brakes",
		icon = "brake",
		text = "Stops sooner: +13% braking a stage",
		stages = {
			{ name = "Plain discs", text = "One small piston each" },
			{ name = "Drilled discs", text = "Bigger discs that stay cool" },
			{ name = "Slotted, six piston", text = "Bites hard, every time" },
			{ name = "Carbon ceramic", text = "Straight off a race car" },
		},
	},
	Suspension = {
		name = "Suspension",
		icon = "refresh",
		text = "Sharper turning: +5% steering at speed and +2% grip a stage",
		stages = {
			{ name = "Factory springs", text = "Soft and bouncy" },
			{ name = "Lowering springs", text = "Stiffer, less lean" },
			{ name = "Coilovers", text = "Set up for corners" },
			{ name = "Race dampers", text = "Glued to the road" },
		},
	},
	Nitro = {
		name = "Nitro",
		icon = "nitro",
		text = "Longer boosts: +25% nitro a stage",
		stages = {
			{ name = "Small bottle", text = "A quick burst" },
			{ name = "Big bottle", text = "A longer burst" },
			{ name = "Twin bottles", text = "Two are better than one" },
			{ name = "Triple rack", text = "Goes on and on" },
		},
	},
} :: { [string]: Part }

-- The template model of one part at one stage
function VehicleStats.model(part: string, stage: number): string
	return `{part}{stage}`
end

-- Parts cost a slice of the car's value so they stay relevant for every tier. The first stage is a quick
-- treat, and the last one has to be saved up for.
local SHARE = { 0.05, 0.14, 0.35 }
function VehicleStats.upgradeCost(id: string, level: number): number
	local base = math.max(VehicleConfig.ById[id].price, 1500)
	return math.floor(base * SHARE[level] / 25 + 0.5) * 25
end

function VehicleStats.effective(id: string, upgrades: { [string]: number }?): any
	local out = table.clone(VehicleConfig.ById[id]) :: any
	local u = upgrades or {}
	local engine, gearbox, tyres, suspension = u.Engine or 0, u.Gearbox or 0, u.Tyres or 0, u.Suspension or 0
	out.topSpeed *= 1 + 0.04 * engine + 0.01 * gearbox
	out.accel *= 1 + 0.055 * engine + 0.03 * gearbox
	out.grip *= 1 + 0.06 * tyres + 0.02 * suspension
	out.steerHigh *= 1 + 0.05 * suspension
	out.brake *= 1 + 0.13 * (u.Brakes or 0)
	out.nitroSize = 1 + 0.25 * (u.Nitro or 0)
	return out
end

-- Saves from before stages held levels from 0 to 5 for four parts
function VehicleStats.fromLevels(level: number): number
	return math.ceil(math.clamp(level, 0, 5) * 3 / 5)
end

return VehicleStats
