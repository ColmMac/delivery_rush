--[[ lune run tests/night : the night shift's lighting, with the whole city loaded ]]
local H = require("./harness")({ scenery = true, save = { tutorial = 8, deliveries = 30, xp = 900 } })
local Engine, check, service = H.Engine, H.check, H.service
local Events, vehicle = H.S("EventService"), H.S("VehicleService").get(H.player)

print("night shift")
local Lighting = service("Lighting")
local dayClock, dayAmbient = Lighting.ClockTime, Lighting.OutdoorAmbient
local glass
for _, part in service("Workspace").City:GetDescendants() do
	if part.Name == "Glass" then
		glass = glass or {}
		table.insert(glass, { part = part, material = part.Material })
	end
end
Events.begin("NightShift")
Engine.run(8)
local lit = 0
for _, g in glass do
	lit += if g.part.Material == Engine.roblox.Enum.Material.Neon then 1 else 0
end
check("sun goes down", Lighting.ClockTime > 21 and Lighting.OutdoorAmbient ~= dayAmbient, Lighting.ClockTime)
check("some windows light up", lit > #glass * 0.2 and lit < #glass * 0.6, `{lit}/{#glass}`)
local beams, lamps = 0, 0
for _, item in service("Workspace"):GetDescendants() do
	if item:IsA("SpotLight") and item.Enabled then
		if item.Parent.Name == "LampLight" then
			lamps += 1
		else
			beams += 1
		end
	end
end
check("lamps and headlights are on", lamps > 0 and beams >= 1, `{lamps} lamps, {beams} cars`)
check("better pay", Events.multipliers("Shop")[1].factor == 1.4)
Events.finish()
Engine.run(8)
local wrongAgain = 0
for _, g in glass do
	wrongAgain += if g.part.Material ~= g.material then 1 else 0
end
check("morning puts everything back", math.abs(Lighting.ClockTime - dayClock) < 1e-3 and Lighting.OutdoorAmbient == dayAmbient and wrongAgain == 0, wrongAgain)
check("headlights off", vehicle.chassis:FindFirstChild("Headlights") == nil)
H.finish()
