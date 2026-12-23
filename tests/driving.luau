--[[ lune run tests/driving [count]   (needs build/DeliveryRush.rbxl: rojo build -o build/DeliveryRush.rbxl)
	Drives real deliveries end to end, from the kerb.
]]
local H = require("./harness")({ save = { tutorial = 8 } })
local Engine, check, remote, S, CL, Store, player, data = H.Engine, H.check, H.remote, H.S, H.CL, H.Store, H.player, H.data
local service, Shared, serverEnv = H.service, H.Shared, H.serverEnv
local process = require("@lune/process")
local Data, Vehicles = S("DataService"), S("VehicleService")
local vehicle = Vehicles.get(player)
print("driving")
Engine.fire(vehicle.prompt, "Triggered", player)
Engine.run(0.5)
local Drive = CL("Drive", "DriveController")
local Navigator = CL("World", "Navigator")
check("seated and simulating", Drive.ride ~= nil and not vehicle.chassis.Anchored)
Engine.run(1.5)
local ground = Engine.groundY(vehicle.chassis.Position.X, vehicle.chassis.Position.Z)
check("settles at ride height", math.abs(vehicle.model:GetPivot().Y - ground) < 0.15, vehicle.model:GetPivot().Y - ground)
check("does not creep when idle", vehicle.chassis.AssemblyLinearVelocity.Magnitude < 0.3, vehicle.chassis.AssemblyLinearVelocity.Magnitude)

local drive, stats = require("./bot")(H)
local function deliver(job)
	local ok, message = remote("AcceptJob", job.id)
	assert(ok, message)
	local before = Data.get(player).deliveries
	local done, seconds = drive(300, function()
		return Data.get(player).deliveries > before or not Store.get("Delivery")
	end)
	Engine.run(0.3)
	return done and Data.get(player).deliveries == before + 1, seconds
end

print("deliveries")
local count = tonumber(process.args[1]) or 4
local cash0 = Data.get(player).cash
local total, onTime = 0, 0
for i = 1, count do
	local job = Store.get("Offers").jobs[1]
	local cashBefore = Data.get(player).cash
	local ok, seconds = deliver(job)
	local result = Store.get("Completed")
	total += seconds
	if ok and result.payout.onTime then
		onTime += 1
	end
	check(string.format("%s: %d+%d studs, limit %ds, %.0fs total, left %.0fs, £%d", job.type, job.pickupDistance, job.distance, job.timeLimit, seconds, result and result.timeLeft or 0, Data.get(player).cash - cashBefore), ok)
	if not ok then
		break
	end
	local sum = 0
	for _, line in result.payout.lines do
		sum += line.amount
	end
	if sum ~= result.payout.total then
		check("receipt adds up", false, sum)
	end
	Engine.run(1)
end
check("money earned", Data.get(player).cash > cash0)
check("most deliveries on time", onTime >= count * 0.7, onTime)
check(string.format("stays upright (max tilt %.3f) and on roads (%.1f%% off), top %.0f studs/s", stats.maxRoll, stats.off / stats.samples * 100, stats.top), stats.maxRoll < 0.1 and stats.off / stats.samples < 0.05)
print(string.format("  average delivery %.0fs", total / count))
check("client HUD cash matches server", Store.get("Profile").cash == Data.get(player).cash)
H.finish()
