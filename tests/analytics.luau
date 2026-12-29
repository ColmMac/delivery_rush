--[[ lune run tests/analytics   (needs build/DeliveryRush.rbxl: rojo build -o build/DeliveryRush.rbxl)
	What is sent about players who leave: somebody walks out in every kind of situation, and the funnels and the "Left"
	events have to say so. Also that everything sent keeps to Roblox's limits.
	"analytics jobs" and "analytics places" run half each, so they can go side by side.
]]
local Engine = require("./engine")
local only = require("@lune/process").args[1] -- "jobs" or "places"

local passed, failed = 0, 0
local function check(name, ok, info)
	if ok then
		passed += 1
		print("  ok   " .. name)
	else
		failed += 1
		print(`  FAIL {name}  {tostring(info or "")}`)
	end
end

Engine.loadPlace("build/DeliveryRush.rbxl")
local serverEnv, clientEnv = Engine.environment({}), Engine.environment({})
local service, raw = Engine.service, Engine.raw
local Server = service("ServerScriptService").Server
local Client = service("StarterPlayer").StarterPlayerScripts.Client
local Shared = service("ReplicatedStorage").Shared
local nextId = 100
raw[Shared.MonetizationConfig].props.Source = raw[Shared.MonetizationConfig].props.Source:gsub("id = 0", function()
	nextId += 1
	return `id = {nextId}`
end)
raw[Shared.EventConfig].props.Source = raw[Shared.EventConfig].props.Source:gsub("FirstEventAfter = %d+", "FirstEventAfter = 1e6")
local function S(name)
	return serverEnv.require(Server[name])
end
local function R(name)
	return serverEnv.require(Shared[name])
end
local function CL(...)
	local at = Client
	for _, n in { ... } do
		at = at[n]
	end
	return clientEnv.require(at)
end

Engine.stores.DeliveryRush_Player_v1 = {}
local Data = S("DataService")
local function join(name, id, me, save)
	if save then
		local data = Data.reconcile({ version = 2, cash = 1000, deliveries = 12, xp = 4000, raidsEscaped = 1, goalsDone = 6 })
		data.funnel, data.funnelSeen, data.eventIn = 14, 2 ^ 14 - 1, 6
		for k, v in save do
			data[k] = v
		end
		Engine.stores.DeliveryRush_Player_v1[`Player_{id}`] = { data = data }
	end
	local player = Engine.addPlayer(name, id, me)
	Engine.fire(service("Players"), "PlayerAdded", player)
	local at = R("CityData").Points.player
	Engine.spawnCharacter(player, at.x, at.z)
	return player
end
local function leave(player)
	Engine.fire(service("Players"), "PlayerRemoving", player)
	player.Parent = nil
	Engine.run(0.5)
end
-- the custom fields of an event, in order
local function details(event)
	local custom = event.args[#event.args]
	return { custom.CustomField01 or "", custom.CustomField02 or "", custom.CustomField03 or "" }
end
local function last(player, name)
	for i = #Engine.analytics, 1, -1 do
		local event = Engine.analytics[i]
		if event.player == player and event.name == "LogCustomEvent" and event.args[1] == name then
			return details(event), event.args[2]
		end
	end
	return { "", "", "" }, nil
end
-- how far the latest time through a funnel got, and what its first step said
local function funnel(player, name)
	local id, step, first = nil, 0, nil
	for i = #Engine.analytics, 1, -1 do
		local event = Engine.analytics[i]
		if event.player == player and event.name == "LogFunnelStepEvent" and event.args[1] == name then
			id = id or event.args[2]
			if event.args[2] == id then
				step = math.max(step, event.args[3])
				first = if event.args[3] == 1 then details(event) else first
			end
		end
	end
	local steps = R("AnalyticsConfig").Funnels[name]
	return steps[step] or "nothing", first or { "", "", "" }
end
local function say(player, ...)
	Engine.fire(service("ReplicatedStorage").Remotes.Track, "OnServerEvent", player, ...)
	Engine.run(0.6)
end

Engine.task.spawn(Engine.load(Server, serverEnv))
local me = join("Tester", 1, true, {})
Engine.task.spawn(Engine.load(Client, clientEnv))
Engine.run(6)
local Delivery, Vehicles, Moments, Raids = S("DeliveryService"), S("VehicleService"), S("Moments"), S("RaidService")
local Breakdowns, Events, Races, Economy, Money = S("BreakdownService"), S("EventService"), S("RaceService"), S("EconomyService"), S("MonetizationService")
local Places = R("RoadNetwork").LocationById

local count = 1
local function somebody(save)
	count += 1
	local player = join(`Player{count}`, count, false, save or {})
	Engine.run(3)
	return player
end
local function put(player, x, z)
	local vehicle = Vehicles.get(player)
	vehicle.model:PivotTo(Engine.roblox.CFrame.new(x, 0.2, z))
	vehicle.chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.zero
end
local function accept(player, kind)
	Delivery.offer(player, kind)
	local job
	local listen = Engine.onClientEvent
	Engine.onClientEvent = function(to, topic, payload)
		if to == player and topic == "Offers" and payload.jobs[1] then
			job = payload.jobs[1]
		end
	end
	Delivery.pushAll(player)
	Engine.onClientEvent = listen
	assert(Delivery.accept(player, job.id))
	return job
end
local function visit(player, id)
	Engine.skip(100) -- long enough to have driven there
	put(player, Places[id].x, Places[id].z)
	Engine.run(4)
end
local function collect(player, kind, next)
	local job = accept(player, kind)
	Delivery.forceNext = next or "none"
	visit(player, job.pickup)
	return job
end
local function left(name, player, doing, going, wrong)
	leave(player)
	local game_, during = last(player, "LeftGame"), last(player, "LeftDuring")
	check(
		`left {name}`,
		game_[1] == `Doing - {doing}` and during[1] == game_[1] and (not going or during[2]:find(going, 1, true)) and (not wrong or game_[3] == `Went wrong - {wrong}`),
		`{table.concat(game_, " | ")} || {table.concat(during, " | ")}`
	)
end

if only ~= "places" then
	print("a new player")
	local player = join("New", 500, false)
	Engine.run(1)
	left("before the car came", player, "Waiting for the car", nil, "Nothing")
	player = join("New2", 501, false)
	Engine.run(1)
	say(player, "Screen", "Intro")
	left("during the opening scene", player, "Watching the opening scene")
	local steps = 0
	for _, event in Engine.analytics do
		steps += if event.player == player and event.name == "LogOnboardingFunnelStepEvent" then 1 else 0
	end
	check("their onboarding stops where they did", steps == 1, steps)
	player = Engine.addPlayer("Slow", 502, false)
	S("Analytics").arriving(player)
	Engine.run(3)
	leave(player)
	local _, waited = last(player, "LeftLoading")
	check("left while the save was loading", waited == 3, waited)
end

if only ~= "places" then
	print("deliveries")
	left("with no job", somebody(), "No job yet")
	local player = somebody()
	accept(player, "Standard")
	left("on the way to a pickup", player, "Heading to a pickup")
	check("the funnel stops there", funnel(player, "Delivery") == "Accepted a job", (funnel(player, "Delivery")))
	player = somebody()
	local job = collect(player, "Standard")
	check("collected", funnel(player, "Delivery") == "Collected the parcel", (funnel(player, "Delivery")))
	visit(player, job.dropoffs[#job.dropoffs])
	check("delivered", funnel(player, "Delivery") == "Delivered", (funnel(player, "Delivery")))
	check("split by job, deliveries and map", select(2, funnel(player, "Delivery"))[1] == "Job - Standard" and select(2, funnel(player, "Delivery"))[2] == "Deliveries - 10-24")
	check("which says how it went", last(player, "JobOver")[2] == "Job - Standard", last(player, "JobOver")[1])
	accept(player, "Express")
	local reached = false
	for _, event in Engine.analytics do
		reached = reached or (event.player == player and event.args[4] == "Accepted the next job")
	end
	check("the next job ends the funnel of the last one", reached)
	left("after that", player, "Heading to a pickup")
	player = somebody()
	collect(player, "Standard")
	left("with a parcel", player, "Delivering", "Plenty of time")
	player = somebody()
	collect(player, "Standard")
	Delivery.cancel(player)
	Engine.run(1)
	left("after cancelling", player, "Between jobs", nil, "Cancelled a job")
	check("cancelled with the parcel on board", last(player, "JobOver")[1] == "How - Cancelled with the parcel", last(player, "JobOver")[1])
	check("they had not stayed 15 seconds", funnel(player, "Setback") == "Something went wrong", (funnel(player, "Setback")))
	check("and it was the last thing they did", last(player, "LeftAfter")[1] == "Last - Cancelled a job", last(player, "LeftAfter")[1])
end

if only ~= "places" then
	print("raiders")
	local player = somebody()
	collect(player, "Standard", "raid")
	assert(Raids.isActive(player))
	left("as the raiders were announced", player, "Chased by raiders", "Not begun yet")
	player = somebody()
	collect(player, "Standard", "raid")
	Engine.run(7)
	leave(player)
	check("left during a chase", last(player, "LeftGame")[1] == "Doing - Chased by raiders", last(player, "LeftGame")[1])
	check("with a parcel to deliver", last(player, "LeftDuring")[3] == "Job - Delivering", last(player, "LeftDuring")[3])
	check("the chase was never over for them", funnel(player, "Raid") == "Chase began", (funnel(player, "Raid")))
	player = somebody()
	collect(player, "Standard", "raid")
	for _ = 1, 60 do
		Engine.run(1)
		if not Raids.isActive(player) then
			break
		end
	end
	check("robbed", not Raids.isActive(player) and not Delivery.isBusy(player))
	check("shot or grabbed", last(player, "RaidOver")[1] == "How - Shot to pieces" or last(player, "RaidOver")[1] == "How - Grabbed", last(player, "RaidOver")[1])
	Engine.run(20)
	left("after being robbed", player, "Between jobs", nil, "Parcel stolen")
	check("they stayed for 15 seconds", funnel(player, "Setback") == "15 seconds later", (funnel(player, "Setback")))
	check("but not for a minute", funnel(player, "Raid") == "Chase over", (funnel(player, "Raid")))
	-- somebody who gets away, delivers and stays
	player = somebody()
	collect(player, "Standard", "raid")
	Engine.run(6)
	Raids.stop(player, "escaped")
	check("escaping is not a setback", last(player, "RaidOver")[1] == "How - Escaped" and funnel(player, "Setback") == "nothing", (funnel(player, "Setback")))
	local job
	Engine.onClientEvent = function(to, topic, payload)
		if to == player and topic == "Delivery" and payload then
			job = payload.job
		end
	end
	Delivery.pushAll(player)
	Engine.onClientEvent = nil
	for _, door in job.dropoffs do
		visit(player, door)
	end
	Engine.run(1)
	check("the whole way through", funnel(player, "Raid") == "Delivered a parcel", (funnel(player, "Raid")))
	leave(player)
	-- and somebody who blows them all up with the nitro
	player = somebody()
	collect(player, "Standard", "raid")
	Engine.run(6)
	local at, blown = Vehicles.get(player).chassis.Position, 0
	for id = 1, 6 do
		blown += if Raids.takeDown(player, id, at, 1e5) then 1 else 0
	end
	check("blowing them all up is told apart", blown > 0 and not Raids.isActive(player) and last(player, "RaidOver")[1] == "How - Blew them all up", blown)
	check("and is over for the funnel", funnel(player, "Raid") == "Chase over", (funnel(player, "Raid")))
	leave(player)
end

if only ~= "places" then
	print("a delivery soon after")
	-- "a minute later" is never filled in for somebody who was not there a minute later
	local player = somebody()
	S("Analytics").setback(player, "Reset the car")
	Engine.run(1)
	S("Analytics").accepted(player, "Standard")
	S("Analytics").collected(player)
	S("Analytics").delivered(player, true, false)
	Engine.run(1)
	check("does not count as having stayed", funnel(player, "Setback") == "Something went wrong", (funnel(player, "Setback")))
	Engine.run(185)
	check("until they have", funnel(player, "Setback") == "Delivered a parcel", (funnel(player, "Setback")))
	leave(player)
end

if only ~= "jobs" then
	print("breakdowns")
	local function stranded()
		for _ = 1, 8 do
			local player = somebody()
			local spot
			Engine.onClientEvent = function(to, topic, payload)
				if to == player and topic == "Breakdown" and payload then
					spot = payload
				end
			end
			collect(player, "LongDistance", "breakdown")
			Engine.onClientEvent = nil
			if spot then
				return player, spot
			end
			leave(player)
		end
		error("no room for a breakdown")
	end
	local player = stranded()
	left("on the way to one", player, "Near a breakdown")
	check("never drove up to it", funnel(player, "Breakdown") == "Breakdown on the way", (funnel(player, "Breakdown")))
	local spot
	player, spot = stranded()
	put(player, spot.x, spot.z)
	Engine.run(1)
	check("drove up to it", funnel(player, "Breakdown") == "Drove up to it", (funnel(player, "Breakdown")))
	assert(Breakdowns.help(player))
	say(player, "Screen", "Repair")
	say(player, "Repaired")
	left("in the middle of a repair", player, "Repairing a breakdown")
	check("after the first job", funnel(player, "Breakdown") == "First job done", (funnel(player, "Breakdown")))
	player, spot = stranded()
	put(player, spot.x, spot.z)
	Engine.run(1)
	Breakdowns.help(player)
	Engine.run(5)
	check("fixed", Breakdowns.done(player, true) and funnel(player, "Breakdown") == "All fixed", (funnel(player, "Breakdown")))
	left("after fixing it", player, "Delivering")
	check("which was the last thing they did", last(player, "LeftAfter")[1] == "Last - Fixed a breakdown", last(player, "LeftAfter")[1])
	player, spot = stranded()
	put(player, spot.x, spot.z)
	Engine.run(1)
	Breakdowns.help(player)
	Breakdowns.done(player, false)
	left("after giving up", player, "Near a breakdown", nil, "Gave up a repair")
end

if only ~= "jobs" then
	print("garage, shop and other screens")
	local player = somebody({ cash = 0 })
	say(player, "Screen", "Garage", "Home")
	say(player, "Screen", "Garage", "Cars")
	left("in the garage without a penny", player, "In the garage", "Cars, can afford nothing")
	check("looked round, tried nothing", funnel(player, "Garage") == "Opened a section", (funnel(player, "Garage")))
	check("the screens funnel is still open", funnel(player, "Screens") == "Opened a screen", (funnel(player, "Screens")))
	player = somebody({ cash = 1e6 })
	say(player, "Screen", "Garage", "Cars")
	say(player, "Tried")
	assert(Economy.buy(player, R("VehicleConfig").List[2].id))
	check("bought a car", funnel(player, "Garage") == "Bought something" and last(player, "Bought")[1] == "Kind - Car", (funnel(player, "Garage")))
	check("could afford one", select(2, funnel(player, "Garage"))[1] == "Can afford - A car", select(2, funnel(player, "Garage"))[1])
	leave(player)
	player = somebody()
	say(player, "Screen", "Shop")
	left("just after opening the shop", player, "In the shop", "Only looked")
	check("within 5 seconds", funnel(player, "Shop") == "Opened the shop or an offer", (funnel(player, "Shop")))
	player = somebody()
	say(player, "Screen", "Shop")
	Engine.run(6)
	say(player, "Offer", "StreakSaver")
	check("tapped a price", funnel(player, "Shop") == "Tapped a price", (funnel(player, "Shop")))
	local item = R("MonetizationConfig").ByKey.StreakSaver
	Engine.fire(service("MarketplaceService"), "PromptProductPurchaseFinished", player.UserId, item.id, false)
	Engine.run(0.2)
	check("and changed their mind", last(player, "RobuxOffer")[2] == "How - Closed" and last(player, "RobuxOffer")[3] == "From - Shop", table.concat(last(player, "RobuxOffer"), " | "))
	say(player, "Offer", "StreakSaver")
	local decision
	Engine.task.spawn(function()
		decision = Money.processReceipt({ PlayerId = player.UserId, ProductId = item.id, PurchaseId = "p1" })
	end)
	Engine.run(2)
	check("then bought it", decision and funnel(player, "Shop") == "Bought it" and last(player, "RobuxOffer")[2] == "How - Bought", (funnel(player, "Shop")))
	say(player, "Screen", false)
	say(player, "Screen", "Goals")
	say(player, "Screen", false)
	left("after closing a screen", player, "No job yet")
	check("closed, and gone within 30 seconds", funnel(player, "Screens") == "Closed it" and last(player, "LeftAfter")[1] == "Last - Closed: Goals", last(player, "LeftAfter")[1])
	player = somebody()
	say(player, "Offer", "StreakSaver")
	check("an offer outside the shop counts too", funnel(player, "Shop") == "Tapped a price" and select(2, funnel(player, "Shop"))[1] == "From - Driving", (funnel(player, "Shop")))
	leave(player)
end

if only ~= "jobs" then
	print("races")
	local player, other = somebody(), somebody()
	Races.now({ player })
	check("both were asked, one said yes", funnel(player, "Race") == "Said yes" and funnel(other, "Race") == "Invited", (funnel(player, "Race")))
	leave(other)
	for _ = 1, 200 do
		Engine.run(0.1)
		if funnel(player, "Race") == "On the grid" then
			break
		end
	end
	Engine.run(1)
	check("on the grid", funnel(player, "Race") == "On the grid", (funnel(player, "Race")))
	Engine.run(8)
	left("in the first lap", player, "In a race", "Lap 1")
	check("after the green light", funnel(player, "Race") == "Green light", (funnel(player, "Race")))
	for _ = 1, 600 do
		if not Races.current() then
			break
		end
		Engine.run(0.1)
	end
	player = somebody()
	Races.now({ player })
	for _ = 1, 200 do
		Engine.run(0.1)
		if funnel(player, "Race") == "Green light" then
			break
		end
	end
	local takeDown = Races.takeDown
	Races.takeDown = function() -- a rival next to them does it
		return Vehicles.get(player).chassis.Position, player
	end
	local rival = somebody()
	Vehicles.get(rival).chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.new(0, 0, -90)
	assert(S("TakedownService").land(rival, "Racer", 1))
	Races.takeDown = takeDown
	check("being blown up is a setback", last(player, "Setback") ~= nil or funnel(player, "Setback") ~= "nothing", (funnel(player, "Setback")))
	leave(rival)
	assert(Races.leave(player))
	Engine.run(5)
	check("giving up is told apart", last(player, "Race")[2] == "How - Gave up" and funnel(player, "Race") == "Green light", (funnel(player, "Race")))
	leave(player)
	check("and may be why they left", last(player, "LeftGame")[3] == "Went wrong - Gave up a race", last(player, "LeftGame")[3])
	for _ = 1, 600 do
		if not Races.current() then
			break
		end
		Engine.run(0.1)
	end
end

if only ~= "jobs" then
	print("their own device")
	local player = somebody()
	say(player, "Pulse", 12, 300)
	leave(player)
	local quality, fps = last(player, "LeftQuality")
	check("slow, and idle", fps == 12 and quality[1] == "FPS - 0-15" and quality[2] == "Ping - 0-100 ms" and quality[3] == "Ending - Idle", table.concat(quality, " | "))
	player = somebody()
	local before = #Engine.analytics
	say(player, "Screen", "Nonsense")
	say(player, "Screen", {})
	say(player, "Offer", "Nonsense")
	say(player, "Pulse", 0 / 0, "x")
	say(player, 5)
	say(player)
	check("rubbish is ignored", #Engine.analytics == before and #Engine.errors == 0, #Engine.analytics - before)
	for _ = 1, 100 do
		Engine.fire(service("ReplicatedStorage").Remotes.Track, "OnServerEvent", player, "Screen", "Shop")
		Engine.fire(service("ReplicatedStorage").Remotes.Track, "OnServerEvent", player, "Screen", false)
	end
	Engine.run(1)
	check("and a flood is cut short", #Engine.analytics - before < 60, #Engine.analytics - before)
	leave(player)
	-- the real screens of the player who has a client
	local Phone, Garage = CL("UI", "Phone"), CL("UI", "Garage")
	Phone.open("Shop")
	Engine.run(1)
	check("opening the shop is seen", select(2, funnel(me, "Screens"))[1] == "Screen - Shop", select(2, funnel(me, "Screens"))[1])
	Phone.close()
	Engine.run(1)
	check("and closing it", funnel(me, "Screens") == "Closed it", (funnel(me, "Screens")))
	Garage.open("Performance")
	Engine.run(1)
	check("opening the garage at a section", funnel(me, "Garage") == "Opened a section", (funnel(me, "Garage")))
	for _, card in me.PlayerGui.Garage:GetDescendants() do
		if card:IsA("TextButton") and card:FindFirstChild("Picture") then
			Engine.fire(card, "Activated")
			break
		end
	end
	Engine.run(0.5)
	check("trying a card", funnel(me, "Garage") == "Tried something", (funnel(me, "Garage")))
	Garage.close()
	Engine.run(16)
	leave(me)
	check("frames were counted", last(me, "LeftQuality")[1] == "FPS - 55+", last(me, "LeftQuality")[1])
end

print("Roblox's limits")
do
	local funnels, names, combos, bad, busiest = { Onboarding = true }, {}, {}, nil, 0
	for _, event in Engine.analytics do
		if event.name == "LogFunnelStepEvent" then
			funnels[event.args[1]] = true
		elseif event.name == "LogCustomEvent" then
			names[event.args[1]] = true
		end
		if event.name ~= "LogOnboardingFunnelStepEvent" then
			local list = details(event)
			combos[table.concat(list, "|")] = true
			for _, value in list do
				bad = if value ~= "" and not value:find(" - ", 1, true) then value else bad
			end
			for key in event.args[#event.args] do
				bad = if key:match("^CustomField0[123]$") then bad else key
			end
		end
	end
	local all = 2 -- onboarding and the starter goals
	for _ in R("AnalyticsConfig").Funnels do
		all += 1
	end
	local function size(list)
		local n = 0
		for _ in list do
			n += 1
		end
		return n
	end
	check("ten funnels, the most there can be", all == 10, all)
	check("every detail has a name and a value", not bad, bad)
	print(`  {size(funnels)} funnels, {size(names)} events and {size(combos)} combinations seen here`)
end
check("no script errors", #Engine.errors == 0, #Engine.errors)
print(`\n{passed} passed, {failed} failed`)
require("@lune/process").exit(if failed > 0 then 1 else 0)
