--[[ lune run tests/raids   RAIDS=5 measures the escape rate ]]
local H = require("./harness")({ save = { tutorial = 8, equipped = "DeliveryVan", owned = { DeliveryVan = true }, upgrades = { DeliveryVan = { Engine = 1 } } } })
local Engine, check, remote, S, CL, Store, player, data = H.Engine, H.check, H.remote, H.S, H.CL, H.Store, H.player, H.data
local service, Shared, serverEnv = H.service, H.Shared, H.serverEnv
local process = require("@lune/process")
local Raids, Economy, Vehicles = S("RaidService"), S("EconomyService"), S("VehicleService")
local Navigator = CL("World", "Navigator")
local drive = require("./bot")(H)
Engine.fire(Vehicles.get(player).prompt, "Triggered", player)
Engine.run(0.5)
print("raids")
data.deliveries, data.xp = 10, 5000
Economy.pushProfile(player)
local outcome
Raids.begin(player, 2, function(o)
	outcome = o
end)
Engine.run(5.5)
check("raiders drawn on the client", #CL("World", "Raiders").mine() == 2)
Engine.run(40)
check("sitting still gets you robbed", outcome == "stolen", outcome)
outcome = nil
-- run away along the ring road
local JG = S("JobGenerator")
Engine.run(1)
local escapes, trials = 0, tonumber(process.env.RAIDS) -- RAIDS=5 measures the escape rate
for _ = 1, trials or 3 do -- the bot is a clumsy driver, so normally it gets three tries
outcome = nil
Engine.run(1)
Navigator.setOverride({ x = 700, z = -700, name = "x", color = Engine.roblox.Color3.new(1, 1, 1), radius = 20 })
Raids.begin(player, 1, function(o)
	outcome = o
end)
local laps = { { 700, 700 }, { -700, 700 }, { -700, -700 }, { 700, -700 } }
local lap = 1
drive(60, function()
	if not Navigator.target then
		local c = laps[lap % 4 + 1]
		lap += 1
		Navigator.setOverride({ x = c[1], z = c[2], name = "x", color = Engine.roblox.Color3.new(1, 1, 1), radius = 20 })
	end
	return outcome ~= nil
end)
Navigator.setOverride(nil)
	escapes += if outcome == "escaped" then 1 else 0
	if escapes > 0 and not trials then
		break
	end
end
check(`driving hard shakes them off ({escapes} of {trials or "up to 3"})`, escapes >= (trials or 1) * 0.6, outcome)
H.finish()
