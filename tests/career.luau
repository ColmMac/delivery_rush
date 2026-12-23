--[[ lune run tests/career : badges, titles, mastery, regulars, cosmetics, goals, friends and the weekly table ]]
local H = require("./harness")({ save = { tutorial = 8, deliveries = 9, onTime = 9, earned = 4000, bestStreak = 6, cash = 5000, streak = 2, xp = 200 } })
local Engine, check, remote, S, CL, Store, player, data = H.Engine, H.check, H.remote, H.S, H.CL, H.Store, H.player, H.data
local service = H.service
local Config = H.shared("CareerConfig")
local Career, Data = S("CareerService"), S("DataService")

print("badges")
check("an old save starts with what it already did", data.stats.deliveries == 9 and data.stats.bestStreak >= 6 and data.stats.cars == 0)
check("and is paid for badges it had already earned", data.badges.Streak == 1 and data.cash == 5000 + 200, data.cash)
local vehicle = S("VehicleService").get(player)
Engine.fire(vehicle.prompt, "Triggered", player)
Engine.run(0.5)
local job = Store.get("Offers").jobs[1]
data.regulars[job.pickup] = 1
remote("AcceptJob", job.id)
Engine.run(0.3)
local cash = data.cash
check("deliver", H.nextStop() and H.nextStop())
Engine.run(0.3)
check("tenth delivery earns bronze Parcel Pro once", data.badges.Parcels == 1 and data.badges.OnTime == 1 and data.cash > cash)
check("the client hears about it", Store.get("Career").badges.Parcels == 1 and Store.get("Career").stats.deliveries == 10)
local badges = 0
for _, w in Engine.logged do
	badges += if w.call == "LogCustomEvent" and w.args[1] == "BadgeEarned" then 1 else 0
end
check("logged once each", badges == 3, badges)
check("title needs the badge", not remote("SetTitle", "Raids"))
Engine.run(0.3)
check("wear a title", remote("SetTitle", "Parcels") and data.title == "Parcels" and vehicle.model:GetAttribute("Title") == "Parcel Pro")
Engine.run(0.3)
check("take it off: rank shows instead", remote("SetTitle", "") and vehicle.model:GetAttribute("Title") == Config.rank((H.shared("Progression").fromXP(data.xp))).name)

print("mastery and regulars")
check("both counted", data.mastery.Hatchback == 1 and data.regulars[job.pickup] == 2)
data.mastery.Hatchback = 40
local lines = Career.extras(player, "Hatchback", job.pickup)
check("three stars pay 6%, one heart 3%", #lines == 2 and math.abs(lines[1].share - 0.06) < 1e-6 and math.abs(lines[2].share - 0.03) < 1e-6)
local JG = S("JobGenerator")
local plain = JG.payout(job, { vehicle = H.shared("VehicleConfig").ById.Hatchback, timeLeft = 0, streak = 0 }).total
local extra = JG.payout(job, { vehicle = H.shared("VehicleConfig").ById.Hatchback, timeLeft = 0, streak = 0, extras = lines }).total
check("added to the pay", math.abs(extra - plain - job.payment * 0.09) < 2, extra - plain)

print("cosmetics")
data.cash = 1600
check("buy and wear a glow", remote("SetStyle", "Glow", "GlowBlue") and data.cash == 100 and data.style.Glow == "GlowBlue" and vehicle.model:GetAttribute("Glow") == "GlowBlue")
Engine.run(0.5)
check("drawn on the car", vehicle.model:FindFirstChild("Glow") ~= nil and vehicle.chassis:FindFirstChild("Underneath") ~= nil)
check("taking it off is free", remote("SetStyle", "Glow", "") and data.cash == 100 and data.cosmetics.GlowBlue)
Engine.run(0.5)
check("and it is gone", vehicle.model:FindFirstChild("Glow") == nil and vehicle.chassis:FindFirstChild("Underneath") == nil)
check("putting it back is free", remote("SetStyle", "Glow", "GlowBlue") and data.cash == 100)
Engine.run(0.3)
check("too expensive", not remote("SetStyle", "Trail", "TrailBlue") and data.style.Trail == "")
Engine.run(0.3)
check("gold-badge items cannot be bought", not remote("SetStyle", "Trail", "TrailGold"))
Engine.run(0.3)
check("wrong slot and junk refused", not remote("SetStyle", "Horn", "GlowBlue") and not remote("SetStyle", "Wheels", ""))
data.badges.Parcels = 3
Engine.run(0.3)
check("gold badge unlocks its trail", remote("SetStyle", "Trail", "TrailGold") and vehicle.model:GetAttribute("Trail") == "TrailGold")
Engine.run(0.3)
check("trail attached", vehicle.chassis:FindFirstChild("Trail") ~= nil)
Engine.keys.W = true
Engine.run(3)
Engine.keys.W = false
check("trail runs at speed", vehicle.chassis.Trail.Enabled)

print("goals")
local Goals = H.shared("Goals")
local p = Store.get("Profile")
local goal = Goals.next(p)
check("first goal is the van", goal.vehicle == "DeliveryVan" and goal.need == 2500 and not goal.ready)
p = table.clone(p)
p.cash = 3000
check("ready when affordable", Goals.next(p).ready)
p.owned = { Hatchback = true, DeliveryVan = true, SportsSedan = true, Performance = true, Supercar = true }
check("then upgrades", Goals.next(p).text:find("Max out") ~= nil)
p.upgrades = {}
for id in p.owned do
	p.upgrades[id] = { Engine = 5, Tyres = 5, Brakes = 5, Nitro = 5 }
end
check("then ranks", Goals.next(p).text:find("Reach") ~= nil, Goals.next(p).text)
p.level = 60
check("and an end", Goals.next(p).have == 1)

print("career tab")
local Phone = CL("UI", "Phone")
Phone.open("Career")
Engine.run(0.5)
local page = player.PlayerGui.Phone.Phone.Career
for _, view in { "Badges", "Regulars", "Weekly", "Goals" } do
	Engine.fire(page.Views[view], "Activated")
	Engine.run(0.3)
	local cards = 0
	for _, c in page.ScrollingFrame:GetChildren() do
		cards += if c:IsA("GuiObject") then 1 else 0
	end
	check(`{view} view draws`, cards >= 2, cards)
end
Phone.open("Garage")
Engine.run(0.3)
Phone.close()

print("friends")
Engine.friends["1001:2002"] = true
local friend = H.join("Pal", 2002)
Engine.run(0.5)
check("both get the friend bonus", S("FriendsService").withFriend(player) and S("FriendsService").withFriend(friend) and #Store.get("Friends").names == 1)
local stranger = H.join("Stranger", 3003)
Engine.run(0.5)
check("strangers do not", not S("FriendsService").withFriend(stranger))
check("other people's cars get a name tag", (function()
	for _, m in service("Workspace").Vehicles:GetChildren() do
		if m:GetAttribute("Owner") == 2002 then
			return m:FindFirstChild("NameTag") ~= nil
		end
	end
	return false
end)())
Engine.fire(service("Players"), "PlayerRemoving", friend)
friend.Parent = nil
Engine.run(0.3)
check("bonus ends when they leave", not S("FriendsService").withFriend(player) and #Store.get("Friends").names == 0)

print("weekly table")
local week = `DeliveryRush_Week_{math.floor((1.8e9 + Engine.now()) / 604800)}`
Engine.stores[week]["77"] = 999999
Engine.task.spawn(S("FriendsService").refresh)
Engine.run(1)
local board = Store.get("Board")
check("earnings are written and ranked", Engine.stores[week]["1001"] == data.week.cash and board.rows[1].id == 77 and board.rows[2].id == 1001 and board.rows[1].name == "User77", board.mine)

print("saving")
local copy = Data.reconcile(data)
check("everything survives a save", copy.badges.Parcels == 3 and copy.style.Trail == "TrailGold" and copy.style.Glow == "GlowBlue" and copy.mastery.Hatchback == 40 and copy.regulars[job.pickup] == 2 and copy.week.cash == data.week.cash and copy.stats.deliveries == 10)
local bad = Data.reconcile({ badges = { Parcels = 99, Nope = 2 }, style = { Glow = "GlowRainbow", Horn = 5 }, title = "Raids", cosmetics = { Fake = true }, regulars = { L999999 = 4 }, stats = { deliveries = 0 / 0 } })
check("a tampered one is repaired", bad.badges.Parcels == 3 and not bad.badges.Nope and bad.style.Glow == "" and bad.style.Horn == "" and bad.title == "" and not bad.cosmetics.Fake and next(bad.regulars) == nil and bad.stats.deliveries == nil)
H.finish()
