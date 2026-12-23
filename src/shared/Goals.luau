--!strict
-- "What am I working towards?" One clear next goal, shown on the HUD and in the Career tab.
local CareerConfig = require(script.Parent.CareerConfig)
local VehicleConfig = require(script.Parent.VehicleConfig)
local VehicleStats = require(script.Parent.VehicleStats)

export type Goal = { icon: string, text: string, have: number, need: number, money: boolean, ready: boolean, vehicle: string? }

local Goals = {}

function Goals.next(profile: any): Goal
	for _, stats in VehicleConfig.List do
		if not stats.pass and not profile.owned[stats.id] then
			local ready = profile.cash >= stats.price
			return {
				icon = "🚗",
				text = if ready then `Buy the {stats.name}!` else stats.name,
				have = math.min(profile.cash, stats.price),
				need = stats.price,
				money = true,
				ready = ready,
				vehicle = stats.id,
			}
		end
	end
	-- every car is yours: max them out, then climb the ranks
	for i = #VehicleConfig.List, 1, -1 do
		local stats = VehicleConfig.List[i]
		if profile.owned[stats.id] and not stats.pass then
			local done, total = 0, 0
			for _, part in VehicleStats.UpgradeOrder do
				done += profile.upgrades[stats.id] and profile.upgrades[stats.id][part] or 0
				total += VehicleStats.MaxUpgrade
			end
			if done < total then
				return { icon = "🔧", text = `Max out the {stats.name}`, have = done, need = total, money = false, ready = false, vehicle = stats.id }
			end
		end
	end
	local rank, following = CareerConfig.rank(profile.level)
	if following then
		return {
			icon = following.icon,
			text = `Reach {following.name}`,
			have = profile.level - rank.level,
			need = following.level - rank.level,
			money = false,
			ready = false,
		}
	end
	return { icon = "👑", text = "Top of the town", have = 1, need = 1, money = false, ready = false }
end

return Goals
