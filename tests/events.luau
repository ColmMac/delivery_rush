--[[ lune run tests/events : every town event, from start to prize ]]
local H = require("./harness")({ save = { tutorial = 8, deliveries = 30, onTime = 20, earned = 9000, bestStreak = 4, cash = 1000, xp = 900 } })
local Engine, check, S, Store, player, data = H.Engine, H.check, H.S, H.Store, H.player, H.data
local service = H.service
local Events, Vehicles, Moments = S("EventService"), S("VehicleService"), S("Moments")
local Config = H.shared("EventConfig")
local Vector3 = Engine.roblox.Vector3
local vehicle = Vehicles.get(player)

local function event()
	return Store.get("TownEvent")
end
local function logged(step, kind)
	local n = 0
	for _, w in Engine.logged do
		for _, a in w.args do
			if a == step then
				n += 1
				break
			end
		end
	end
	return n
end
local function wins()
	return data.stats.events or 0
end

print("schedule")
check("the next event is announced from the start", Store.get("NextEvent") and Store.get("NextEvent").title ~= nil and not event())
local seen, count = {}, 0
for _ = 1, 8 do
	Engine.skip(math.max(0, Store.get("NextEvent").at - service("Workspace"):GetServerTimeNow() + 0.5))
	Engine.run(0.5)
	check("event begins on time", event() ~= false)
	if event() and not seen[event().kind] then
		seen[event().kind] = true
		count += 1
		check(`{event().kind} has a goal, prize and unit`, event().goal > 0 and Config.Town[event().kind].prize > 0 and event().unit ~= nil)
	end
	Events.finish()
	Engine.run(0.2)
end
check("all eight come round before any repeats", count == 8, count)
local pill = player.PlayerGui:FindFirstChild("TownEvent", true)

print("sitting out costs nothing")
local cash = data.cash
Events.begin("RushHour")
Engine.run(0.5)
check("HUD shows it", pill.Visible and pill.Progress.Text:find("0 / 2") ~= nil, pill.Progress.Text)
Engine.skip(181)
Engine.run(0.5)
check("runs out quietly", not event() and data.cash == cash and wins() == 0)

print("pay events")
Engine.fire(vehicle.prompt, "Triggered", player)
Engine.run(0.5)
Events.begin("RushHour")
local start = wins()
for i = 1, 2 do
	Engine.run(0.5)
	check(`delivery {i}`, H.remote("AcceptJob", Store.get("Offers").jobs[1].id) and H.nextStop() and H.nextStop())
	while Store.get("Delivery") do
		H.nextStop()
	end
	if i == 1 then
		check("counts one", event() and event().mine == 1 and not event().won)
	end
end
Engine.run(0.3)
check("two win the prize, once", wins() == start + 1 and event().won and logged("Won") == 1)
check("events badge", (data.badges.Events or 0) >= 1)
Events.finish()

print("surge only counts its own kind of place")
Events.begin("Surge")
Engine.run(0.2)
local kind = event().surge
local Network = H.shared("RoadNetwork")
local places = {}
for _, l in Network.LocationById do
	places[l.kind] = places[l.kind] or l.id
end
local wrong = if kind == "Shop" then "Restaurant" else "Shop"
local function deliver(from)
	Moments.fire("Delivered", player, { job = { pickup = places[from], type = "Standard", dropoffs = {}, payment = 100 }, payout = { total = 0, onTime = true, lines = {} }, integrity = 1, vehicle = "Hatchback", drift = 0 })
	Engine.run(0.2)
end
check("double pay there, none elsewhere", Events.multipliers(kind)[1].factor == 2 and #Events.multipliers(wrong) == 0)
deliver(wrong)
check("wrong place ignored", event().mine == 0)
deliver(kind)
check("right place counts", event().mine == 1)
Events.finish()

print("checkpoint dash")
Events.begin("Dash")
Engine.run(0.3)
check("eight flags", #event().points == 8)
local flags = 0
for _, m in service("Workspace"):GetChildren() do
	flags += if m:IsA("Model") and #m:GetChildren() == 2 and m.PrimaryPart and m.PrimaryPart.Material == Engine.roblox.Enum.Material.Neon then 1 else 0
end
check("drawn in the world", flags == 8, flags)
Engine.run(0.6)
check("GPS leads to the nearest", H.CL("World", "Navigator").target ~= nil and H.CL("World", "Navigator").target.name == "Checkpoint dash")
start, cash = wins(), data.cash
local first, second = event().points[1], event().points[2]
H.warp(first.x, first.z)
Engine.run(0.3)
check("first flag pays", event().mine == 1 and #event().points == 7 and data.cash > cash)
H.warp(second.x, second.z)
Engine.run(0.3)
check("teleporting to the next is refused", event().mine == 1)
local pal = H.join("Pal", 2002)
check("flags are per person", (function()
	Events.push(pal)
	return event().mine == 1
end)())
while event() and #event().points > 0 do
	local p = event().points[1]
	Engine.skip(14)
	H.warp(p.x, p.z)
	Engine.run(0.3)
	if not event() or event().points[1] == p then
		break
	end
end
check("all eight win", wins() == start + 1 and event() and event().won, event() and event().mine)
check("goes on for the others", event() ~= false)
Events.finish()

print("town challenge")
Events.begin("TownGoal")
Engine.run(0.2)
check("goal grows with the server", event().goal == 4, event().goal)
start = wins()
local palData = S("DataService").get(pal)
for _ = 1, 3 do
	deliver("Shop")
end
check("shared progress", event().together == 3 and event().mine == 3 and wins() == start)
local palCash = palData.cash
deliver("Shop")
Engine.run(0.3)
check("helpers win, bystanders do not", wins() == start + 1 and palData.cash == palCash and not event())
Events.begin("TownGoal")
deliver("Shop")
deliver("Shop")
Moments.fire("EventJoined", pal, { kind = "TownGoal" })
Events.finish()

print("drift fever")
Events.begin("DriftFever")
Engine.run(0.2)
start = wins()
H.warp(first.x, first.z)
vehicle.chassis.Anchored = false
local function slide(seconds, speed)
	for _ = 1, seconds * 10 do
		local cf = vehicle.chassis.CFrame
		vehicle.chassis.AssemblyLinearVelocity = cf.LookVector * speed + cf.RightVector * speed * 0.8
		Events.step(0.1)
	end
end
local before = event().mine
slide(3, 5)
Engine.run(0.1)
check("crawling sideways is not drifting", event().mine == before, event().mine)
slide(4, 40)
Engine.run(0.1)
check("sliding counts seconds", event().mine >= 3 and not event().won, event().mine)
slide(8, 40)
Engine.run(0.1)
check("ten seconds win", wins() == start + 1 and event().won)
Events.finish()

H.finish()
