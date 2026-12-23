--!strict
--[[
	Pace: how much of the clock is left at the door, and what that is worth. The server pays from
	`bonus`; the meter on screen uses the same function with a projected finish, so they always agree.
]]
export type Zone = { name: string, icon: string, from: number, color: Color3 }

local Pace = {}
Pace.Full = 0.75 -- share of the clock left that earns everything
Pace.Zones = {
	{ name = "Steady", icon = "🙂", from = 0, color = Color3.fromRGB(74, 158, 240) },
	{ name = "Quick", icon = "⚡", from = 0.25, color = Color3.fromRGB(25, 195, 125) },
	{ name = "Blazing", icon = "🔥", from = 0.5, color = Color3.fromRGB(247, 150, 50) },
} :: { Zone }
Pace.Late = { name = "Running late", icon = "🐢", from = -1, color = Color3.fromRGB(235, 87, 80) } :: Zone

function Pace.zone(share: number): Zone
	local zone = Pace.Late
	for _, z in Pace.Zones do
		if share >= z.from then
			zone = z
		end
	end
	return zone
end

-- Share of the delivery fee paid on top. Every second counts, and the last ones count most.
function Pace.bonus(share: number, most: number): number
	return most * math.clamp(share / Pace.Full, 0, 1) ^ 1.5
end

--[[
	Share of the clock that should be left on arrival. `typical` is a normal average speed for the car: it steadies the
	guess for the first few seconds, before there is any driving to judge by.
]]
function Pace.project(limit: number, elapsed: number, driven: number, remaining: number, typical: number): number
	local average = (math.max(0, driven) + typical * 6) / (elapsed + 6)
	return (limit - elapsed - remaining / math.max(average, 1)) / limit
end

return Pace
