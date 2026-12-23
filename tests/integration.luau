--[[ lune run tests/integration   (needs build/DeliveryRush.rbxl: rojo build -o build/DeliveryRush.rbxl)
	Boots the real server and client and checks every system except driving (tests/driving), raids (tests/raids)
	and the first few minutes (tests/journey).
]]
local H = require("./harness")({ save = { tutorial = 8, streak = 3, deliveries = 3 } })
local Engine, check, remote, S, CL, Store, player, data = H.Engine, H.check, H.remote, H.S, H.CL, H.Store, H.player, H.data
local service, Shared, serverEnv = H.service, H.Shared, H.serverEnv
local process = require("@lune/process")
local Navigator, Drive = CL("World", "Navigator"), CL("Drive", "DriveController")

print("boot")
local profile = Store.get("Profile")
check("profile replicated with £500", profile and profile.cash == 500)
check("three offers", Store.get("Offers") and #Store.get("Offers").jobs == 3)
check("rewards replicated", Store.get("Rewards") and #Store.get("Rewards").quests == 4)
local Vehicles, Economy, Data = S("VehicleService"), S("EconomyService"), S("DataService")
local Quests, Money, Events = S("QuestService"), S("MonetizationService"), S("EventService")
local vehicle = Vehicles.get(player)
check("starter car waiting and anchored", vehicle and vehicle.chassis.Anchored)
local c0, n0
local Points = H.shared("CityData").Points
Engine.fire(vehicle.prompt, "Triggered", player)
Engine.run(0.5)

print("security")
local ok = remote("AcceptJob", "J999999")
check("unknown job refused", not ok)
Engine.run(1)
check("junk arguments refused", not remote("AcceptJob", { evil = true }))
Engine.run(1)
local offer = Store.get("Offers").jobs[1]
check("accept works", remote("AcceptJob", offer.id))
Engine.run(1)

print("map")
local FullMap, PhoneUI = CL("UI", "FullMap"), CL("UI", "Phone")
local mapGui, miniGui = player.PlayerGui.FullMap, player.PlayerGui.Minimap
local uis = service("UserInputService")
local function press(code, processed)
	Engine.fire(uis, "InputBegan", { KeyCode = Engine.roblox.Enum.KeyCode[code], UserInputType = Engine.roblox.Enum.UserInputType.Keyboard }, processed or false)
	Engine.run(0.4)
end
check("map starts closed", not FullMap.isOpen() and not mapGui.Panel.Visible)
press("M", true)
check("typing an M in chat does not open it", not FullMap.isOpen())
press("M")
check("M opens the map", FullMap.isOpen() and mapGui.Panel.Visible)
check("every stop of the job is on it", #Navigator.stops == 1 + #offer.dropoffs and #Navigator.legs == #offer.dropoffs, #Navigator.stops)
local area = mapGui.Panel.Area
local canvas = area.Canvas
local function shown(name)
	local count = 0
	for _, c in canvas:GetChildren() do
		if c.Name == name and c.Visible then
			count += 1
		end
	end
	return count
end
check("route, next leg and stops are drawn", shown("Route") >= 1 and shown("Later") >= 1 and shown("Badge") >= 2 + #Navigator.stops, `{shown("Route")} {shown("Later")} {shown("Badge")}`)
local turned = 0
for _, gui in { mapGui, miniGui } do
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d.Name ~= "Arrow" and d.Rotation ~= 0 then
			turned += 1
		end
	end
end
check("nothing on the maps is rotated (Roblox would not clip it)", turned == 0, turned)
-- wheel over a point a quarter of the way in: that point must stay put, and panning must stop at the edge
Engine.raw[area].props.AbsoluteSize, Engine.raw[area].props.AbsolutePosition = Engine.roblox.Vector2.new(560, 560), Engine.roblox.Vector2.new(100, 50)
local function under(px, pz)
	return (px - canvas.Position.X.Offset) / canvas.Size.X.Offset, (pz - canvas.Position.Y.Offset) / canvas.Size.Y.Offset
end
local ux, uz = under(140, 140)
Engine.fire(area, "InputChanged", { UserInputType = Engine.roblox.Enum.UserInputType.MouseWheel, Position = Engine.roblox.Vector3.new(240, 190, 3) })
local vx, vz = under(140, 140)
check("scrolling zooms at the cursor", canvas.Size.X.Offset > 1000 and math.abs(ux - vx) < 1e-3 and math.abs(uz - vz) < 1e-3, `{ux} {vx}`)
local grab = { UserInputType = Engine.roblox.Enum.UserInputType.MouseButton1, Position = Engine.roblox.Vector3.new(200, 200, 0) }
Engine.fire(area, "InputBegan", grab)
Engine.fire(uis, "InputChanged", { UserInputType = Engine.roblox.Enum.UserInputType.MouseMovement, Position = Engine.roblox.Vector3.new(9000, 9000, 0) })
check("dragging stops at the edge of town", math.abs(canvas.Position.X.Offset) < 0.01 and math.abs(canvas.Position.Y.Offset) < 0.01, canvas.Position)
Engine.fire(uis, "InputEnded", grab)
press("Q")
check("opening the phone puts the map away", PhoneUI.isOpen() and not FullMap.isOpen())
Engine.fire(miniGui.Map.Open, "Activated")
Engine.run(0.4)
check("pressing the minimap opens it and closes the phone", FullMap.isOpen() and not PhoneUI.isOpen())
press("M")
check("M closes it again", not FullMap.isOpen() and not mapGui.Panel.Visible)

print("security, continued")
check("second job refused while active", not remote("AcceptJob", offer.id))
Engine.run(1)
-- teleport straight to the pickup: must not load before the trip is physically possible
local RN = serverEnv.require(Shared.RoadNetwork)
local from = vehicle.chassis.Position
local far, farD
for id, l in RN.LocationById do
	local d = (l.x - from.X) ^ 2 + (l.z - from.Z) ^ 2
	if not farD or d > farD then
		far, farD = l, d
	end
end
offer.pickup = far.id -- same table as the server's copy in this harness
vehicle.model:PivotTo(Engine.roblox.CFrame.new(far.x, 0.1, far.z))
vehicle.chassis.AssemblyLinearVelocity = Engine.roblox.Vector3.zero
Engine.run(3)
check("teleporting does not load the parcel", Store.get("Delivery").stage == "ToPickup", Store.get("Delivery").stage)
Engine.run(14)
check("loads once the time is plausible", Store.get("Delivery").stage == "ToDropoff", Store.get("Delivery").stage)
Engine.run(1)
local streakBefore = Data.get(player).streak
check("cancel", remote("CancelJob") and Data.get(player).streak == 0 and streakBefore > 0)
check("cancel removes cargo", vehicle.model:FindFirstChild("Cargo") == nil)
check("cannot refresh instantly", not remote("RefreshJobs"))

print("dealership")
data.cash = 100000
Engine.run(1)
vehicle.model:PivotTo(Engine.roblox.CFrame.new(700, 0.1, 700))
check("cannot buy from across town", not remote("BuyVehicle", "DeliveryVan"))
vehicle.model:PivotTo(Engine.roblox.CFrame.new(Points.dealer.x, 0.1, Points.dealer.z))
Engine.run(1)
data.cash = 2499
check("cannot buy when £1 short", not remote("BuyVehicle", "DeliveryVan"))
data.cash = 2600
Engine.run(1)
check("buy van", remote("BuyVehicle", "DeliveryVan"))
check("charged exactly once (and paid £200 for the first Collector badge)", data.cash == 100 + 200 and data.owned.DeliveryVan)
Engine.run(1)
check("cannot buy twice", not remote("BuyVehicle", "DeliveryVan"))
Engine.run(1)
check("gamepass car not buyable with cash", not remote("BuyVehicle", "VoltEV"))
check("spawn unowned refused", not remote("SpawnVehicle", "Supercar"))
Engine.run(4)
check("spawn van and get seated", remote("SpawnVehicle", "DeliveryVan"))
Engine.run(1)
vehicle = Vehicles.get(player)
check("driving the van", vehicle.stats.id == "DeliveryVan" and Drive.ride and Drive.ride.id == "DeliveryVan")
data.cash = 5000
check("upgrade", remote("BuyUpgrade", "DeliveryVan", "Engine") and data.upgrades.DeliveryVan.Engine == 1 and data.cash < 5000)
Engine.run(0.5)
check("upgrade reaches the physics", Drive.ride.stats.topSpeed > 88)
check("bad upgrade refused", not remote("BuyUpgrade", "DeliveryVan", "Wings"))
check("respray", remote("Respray", "DeliveryVan", 3) and data.paints.DeliveryVan == 3)
Engine.run(0.5)
check("bad paint refused", not remote("Respray", "DeliveryVan", 99))
check("exit", remote("ExitVehicle"))
Engine.run(0.5)
check("car parks and controls return", vehicle.chassis.Anchored and Drive.ride == nil)
Engine.fire(vehicle.prompt, "Triggered", player)
Engine.run(0.5)
check("reset", remote("ResetVehicle"))
Engine.run(1)
check("still driving after reset", Drive.ride ~= nil and not vehicle.chassis.Anchored)

print("events")
Events.begin("CrateDrop")
Engine.run(0.3)
local crate = Store.get("TownEvent").crates[1]
check("crates announced", crate ~= nil)
vehicle = Vehicles.get(player)
vehicle.model:PivotTo(Engine.roblox.CFrame.new(crate.x, 0.1, crate.z))
c0, n0 = data.cash, #Store.get("TownEvent").crates
Events.step()
Engine.run(0.3)
check("crate pays the first to arrive", data.cash > c0 and #Store.get("TownEvent").crates == n0 - 1)
Events.begin("RushHour")
check("rush hour multiplier", Events.multipliers("Shop")[1].factor == 1.5)
Events.finish()

print("dev tools")
check("inert outside Studio", (function()
	local cash = data.cash
	service("Workspace"):SetAttribute("Dev", "cash 500")
	Engine.run(0.2)
	return data.cash == cash
end)())
service("Workspace"):SetAttribute("Dev", nil)
Engine.studio = true
S("DevTools").start()
local devCash = data.cash
service("Workspace"):SetAttribute("Dev", "cash 500")
Engine.run(0.2)
check("cash command", data.cash == devCash + 500, data.cash - devCash)
service("Workspace"):SetAttribute("Dev", "event RushHour")
Engine.run(0.2)
check("event command", Store.get("TownEvent") and Store.get("TownEvent").kind == "RushHour")
Events.finish()
Engine.studio = false

print("depot")
data.cash, data.xp = 12000, 0
Economy.pushProfile(player)
check("depot locked at level 1", not remote("HireCourier"))
data.xp = 5000
Engine.run(0.5)
check("hire charges the listed price", remote("HireCourier") and data.cash == 7000 and data.depot.couriers == 1, data.cash)
Engine.run(0.5)
check("second courier costs more", remote("HireCourier") and data.cash == 250, data.cash)
Engine.run(0.5)
check("cannot hire without cash", not remote("HireCourier"))
Engine.skip(120)
Engine.run(5)
c0 = data.cash
check("couriers earn at the stated rate", data.depot.banked > 0 and data.depot.banked <= 2 * 30 * 3, data.depot.banked)
check("collect pays the safe out once", remote("CollectDepot") and data.cash > c0 and data.depot.banked < 1)
Engine.run(0.6)
data.depot.banked, data.depot.seen = 0, os.time() - 100 * 3600
S("DepotService").addPlayer(player)
check("offline pay is capped", math.abs(data.depot.banked - 3600) < 1, data.depot.banked)
data.depot.banked, data.depot.seen = 0, data.depot.seen + 9999
S("DepotService").addPlayer(player)
check("clock going backwards pays nothing", data.depot.banked == 0)
Events.begin("Rain")
Engine.run(0.3)
check("rain pays extra", Events.multipliers("Shop")[1].factor == 1.3)
Events.finish()

print("rewards")
c0 = data.cash
check("daily claim", remote("ClaimDaily") and data.cash > c0)
Engine.run(1)
check("daily claim only once", not remote("ClaimDaily"))
Engine.dayOffset = 1
Engine.run(1)
check("next day advances the calendar", remote("ClaimDaily") and data.daily.index == 2)
Engine.dayOffset = 9
Engine.run(1)
check("long break restarts at day 1", remote("ClaimDaily") and data.daily.index == 1)
check("quests roll over", #data.quests.list == 4)
check("playtime locked early", not remote("ClaimPlaytime", 6))
Engine.skip(200)
check("playtime reward after 3 minutes", remote("ClaimPlaytime", 1))
Engine.run(1)
check("playtime reward once", not remote("ClaimPlaytime", 1))
check("junk quest index refused", not remote("ClaimQuest", 77))
Quests.progress(player, S("QuestService") and "deliveries", 0)
local quest = data.quests.list[1]
quest.progress = 1e6
Engine.run(1)
c0 = data.cash
check("quest claim", remote("ClaimQuest", 1) and data.cash > c0 and quest.claimed)
Engine.run(1)
check("quest claim once", not remote("ClaimQuest", 1))

print("purchases")
local MC = serverEnv.require(Shared.MonetizationConfig)
local function receipt(id, purchase)
	local decision
	Engine.task.spawn(function()
		decision = Money.processReceipt({ PlayerId = 1001, ProductId = id, PurchaseId = purchase })
	end)
	Engine.run(8)
	return tostring(decision)
end
c0 = data.cash
local small = MC.ByKey.CashSmall
check("cash pack granted", receipt(small.id, "p1"):find("PurchaseGranted") and data.cash == c0 + 2500)
check("same receipt never grants twice", receipt(small.id, "p1"):find("PurchaseGranted") and data.cash == c0 + 2500)
Engine.storeFailures = 3
check("not confirmed while saving fails", receipt(small.id, "p2"):find("NotProcessedYet") and data.cash == c0 + 5000)
check("retry confirms without a second grant", receipt(small.id, "p2"):find("PurchaseGranted") and data.cash == c0 + 5000)
check("unknown product refused", receipt(5, "p3"):find("NotProcessedYet"))
Engine.fire(service("MarketplaceService"), "PromptGamePassPurchaseFinished", player, MC.ByKey.VoltEV.id, true)
check("gamepass car owned immediately", Economy.owns(player, "VoltEV"))
check("gamepass car never written to the save", data.owned.VoltEV == nil)
Engine.run(4)
check("gamepass car drives", remote("SpawnVehicle", "VoltEV"))
Engine.run(1)

print("saving")
local expected = data.cash
Engine.fire(service("Players"), "PlayerRemoving", player)
player.Parent = nil
Engine.run(1)
local saved = Engine.stores.DeliveryRush_Player_v1.Player_1001
check("saved on leave", saved and saved.data.cash == expected and saved.data.owned.DeliveryVan)
check("lock released", saved and saved.lock == nil)
check("car removed", #service("Workspace").Vehicles:GetChildren() == 0)
local again = Engine.addPlayer("Tester", 1001, false)
Engine.fire(service("Players"), "PlayerAdded", again)
Engine.run(1)
check("reload restores progress", Data.get(again) and Data.get(again).cash == expected and Data.get(again).upgrades.DeliveryVan.Engine == 1)
-- a different server holds the lock
Engine.stores.DeliveryRush_Player_v1.Player_7 = { data = { cash = 999 }, lock = { id = "other", time = 1.8e9 + 1e9 } }
local locked = Engine.addPlayer("Locked", 7, false)
Engine.fire(service("Players"), "PlayerAdded", locked)
Engine.skip(40)
check("locked save is never overwritten", Engine.stores.DeliveryRush_Player_v1.Player_7.data.cash == 999 and Data.waitForProfile(locked, 1).persistent == false)
check("corrupt save repaired", (function()
	local d = Data.reconcile({ cash = 0 / 0, owned = { Nope = true, Supercar = true }, equipped = "Nope", paints = { Supercar = "x" } })
	return d.cash == 500 and not d.owned.Nope and d.owned.Supercar and d.equipped == "Hatchback"
end)())
for _, f in Engine.closeCallbacks do
	Engine.task.spawn(f)
end
Engine.run(1)
check("lock released on shutdown", Engine.stores.DeliveryRush_Player_v1.Player_1001.lock == nil)
H.finish()
