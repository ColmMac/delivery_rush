--!strict
-- Lights come on behind some of the town's windows at dusk, a few at a time, and go off at dawn.
local Workspace = game:GetService("Workspace")

local DayNight = require(script.Parent.DayNight)

local Windows = {}
local GROUPS = { "Houses", "Shops", "Restaurants", "Offices", "Warehouses", "Headquarters", "Docks", "Factory", "Farm", "Speedway", "Towers" }
local SHARE = 0.6 -- of windows that are ever lit
-- Neon burns out to white in Studio well before these reach full brightness, so they are kept low
local PANE = { Color3.fromRGB(172, 122, 62), Color3.fromRGB(158, 104, 46), Color3.fromRGB(150, 130, 98) }
local SHOPFRONT = 0.72 -- big panes glare more, so they are dimmed further
local BAND = Color3.fromRGB(158, 132, 88) -- whole office floors glow more softly than a single window
local litCount = 0 -- found during the last sweep

-- 0..1, always the same for the same window
local function chance(p: Vector3): number
	return math.abs(math.sin(p.X * 12.9898 + p.Y * 4.1414 + p.Z * 78.233) * 43758.5453) % 1
end

function Windows.apply(part: BasePart, dark: number)
	local roll = chance(part.Position)
	-- each window has its own moment to switch on
	local lit = roll < SHARE and dark > 0.25 + roll
	local before = part:GetAttribute("DayColor") -- kept on the part, so it survives streaming
	if lit and not before then
		part:SetAttribute("DayColor", part.Color)
		part.Material = Enum.Material.Neon
		local width = math.max(part.Size.X, part.Size.Z)
		local pane = PANE[math.floor(roll * 1000) % #PANE + 1]
		part.Color = if width > 14 then BAND elseif width * part.Size.Y > 36 then Color3.new():Lerp(pane, SHOPFRONT) else pane
	elseif before and not lit then
		part.Color, part.Material = before :: Color3, Enum.Material.Glass
		part:SetAttribute("DayColor", nil)
	end
	litCount += if lit then 1 else 0
end

-- One pass over the buildings that are streamed in. Repeating it also catches ones that arrive later.
function Windows.sweep(dark: number)
	local city = Workspace:FindFirstChild("City")
	local count = 0
	litCount = 0
	for _, name in GROUPS do
		local group = city and city:FindFirstChild(name)
		for _, model in if group then group:GetChildren() else {} do
			for _, part in model:GetChildren() do
				if part.Name == "Glass" and part:IsA("BasePart") and part.Size.Y < 10 then
					Windows.apply(part, dark)
				end
			end
			count += 1
			if count % 12 == 0 then
				task.wait() -- spread the work out
			end
		end
	end
end

function Windows.start()
	task.spawn(function()
		while true do
			if DayNight.darkness > 0 or litCount > 0 then
				Windows.sweep(DayNight.darkness)
			end
			task.wait(3)
		end
	end)
end

return Windows
