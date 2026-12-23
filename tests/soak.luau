--[[ lune run tests/soak : all events back to back with people coming and going; nothing may pile up ]]
local H = require("./harness")({ save = { tutorial = 8, deliveries = 30, xp = 900, cash = 9000 } })
local Engine, check, Store, player, data = H.Engine, H.check, H.Store, H.player, H.data
local Events, service = H.S("EventService"), H.service
local vehicle = H.S("VehicleService").get(player)
Engine.fire(vehicle.prompt, "Triggered", player)
Engine.run(0.5)
H.remote("SetStyle", "Glow", "GlowBlue")

local function count()
	return #service("Workspace"):GetDescendants(), #player.PlayerGui:GetDescendants()
end
local world, screen, id = {}, {}, 5000
for round = 1, 4 do
	for _, kind in { "RushHour", "Surge", "Rain", "NightShift", "CrateDrop", "Dash", "DriftFever", "TownGoal" } do
		id += 1
		local guest = H.join(`Guest{id}`, id)
		Events.begin(kind)
		Engine.run(0.8)
		if not Store.get("Delivery") then
			H.remote("AcceptJob", Store.get("Offers").jobs[1].id)
		end
		H.nextStop()
		Events.finish()
		local character = guest.Character
		Engine.fire(service("Players"), "PlayerRemoving", guest)
		guest.Parent = nil
		if character then
			character:Destroy()
		end
		Engine.run(0.3)
	end
	Engine.run(8)
	world[round], screen[round] = count()
end
check("the world does not grow", world[4] <= world[2] + 40, table.concat(world, " "))
check("the screen does not grow", screen[4] <= screen[2] + 40, table.concat(screen, " "))
check("still playing", data.deliveries > 32 and data.cash > 9000, data.deliveries)
H.finish()
