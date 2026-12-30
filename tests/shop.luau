--[[ lune run tests/shop   (needs build/DeliveryRush.rbxl: rojo build -o build/DeliveryRush.rbxl)
	Everything sold for Robux: passes and trials, the Starter Pack, gifts with their mailbox, treats and events for the town,
	plates, horns, the depot manager and the club, and the screens they are sold on.
	"shop gifts", "shop town" and "shop screens" run a third each, so they can go side by side.
]]
local roblox = require("@lune/roblox")
local Engine = require("./engine")

local only = require("@lune/process").args[1] -- "gifts", "town" or "screens"; each can run by itself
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
local config = raw[Shared.MonetizationConfig].props
local hidden = config.Source
local nextId = 100
config.Source = hidden
	:gsub("id = 0", function()
		nextId += 1
		return `id = {nextId}`
	end)
	:gsub('subscription = ""', 'subscription = "EXP-1"')
raw[Shared.EventConfig].props.Source = raw[Shared.EventConfig].props.Source:gsub("FirstEventAfter = %d+", "FirstEventAfter = 1e6")

local function S(name)
	return serverEnv.require(Server[name])
end
local MC, Depot = serverEnv.require(Shared.MonetizationConfig), serverEnv.require(Shared.DepotConfig)
local VehicleConfig = serverEnv.require(Shared.VehicleConfig)
local sent = {} -- the last thing told to each player, by topic
Engine.onClientEvent = function(player, topic, payload)
	sent[player] = sent[player] or {}
	sent[player][topic] = payload
end

-- a returning player with a taste for couriers, away for ten hours
local Points = serverEnv.require(Shared.CityData).Points
local function saved(userId, changes)
	local data = S("DataService").reconcile({ version = 2, cash = 1000, deliveries = 30, xp = 4000 })
	data.funnel, data.funnelSeen = 5, 31
	for k, v in changes or {} do
		data[k] = v
	end
	Engine.stores.DeliveryRush_Player_v1 = Engine.stores.DeliveryRush_Player_v1 or {}
	Engine.stores.DeliveryRush_Player_v1[`Player_{userId}`] = { data = data }
end
local function join(name, userId, me)
	local p = Engine.addPlayer(name, userId, me)
	Engine.fire(service("Players"), "PlayerAdded", p)
	Engine.spawnCharacter(p, Points.player.x, Points.player.z)
	return p
end
local function leave(p)
	Engine.fire(service("Players"), "PlayerRemoving", p)
	p.Parent = nil
	Engine.run(2)
end

Engine.task.spawn(Engine.load(Server, serverEnv))
local clock = serverEnv.os.time()
saved(1, { depot = { couriers = 10, banked = 0, seen = clock - 10 * 3600 } })
saved(2)
Engine.owned[`1:{MC.ByKey.DepotManager.id}`] = true
Engine.owned[`1:{MC.ByKey.StarterPack.id}`] = "trial"
Engine.passFailures = #MC.Passes -- the first question about every pass fails
local me = join("Anna", 1, true)
Engine.run(1)
Engine.task.spawn(Engine.load(Client, clientEnv))
Engine.run(1)
local Data, Economy, Money, Gift = S("DataService"), S("EconomyService"), S("MonetizationService"), S("GiftService")
local Store = clientEnv.require(Client.Store)
local data = Data.get(me)
local function has(key)
	return Economy.hasPass(me, key)
end
local decision
local function receipt(p, id, purchase)
	decision = nil
	Engine.task.spawn(function()
		decision = tostring(Money.processReceipt({ PlayerId = p.UserId, ProductId = id, PurchaseId = purchase }))
	end)
	for _ = 1, 30 do
		if not decision then
			Engine.run(0.5)
		end
	end
	Engine.run(1.5)
	return decision ~= nil and decision:find("PurchaseGranted") ~= nil
end
local function remote(name, ...)
	local result
	local args = table.pack(...)
	Engine.task.spawn(function()
		result = table.pack(service("ReplicatedStorage").Remotes[name]:InvokeServer(table.unpack(args, 1, args.n)))
	end)
	for _ = 1, 600 do
		if result then
			break
		end
		Engine.step(1 / 60)
	end
	assert(result, name .. " never answered")
	return table.unpack(result, 1, result.n)
end

Engine.run(8)
local base = data.cash
local other, theirs
local function meet()
	other = join("Ben", 2)
	Engine.run(9)
	theirs = Data.get(other)
end
local function part(name, title, f)
	if not only or only == name then
		print(title)
		f()
	end
end

part("gifts", "passes", function()
	check("a pass is found although Roblox did not answer at first", has("DepotManager"))
	check("a free trial can be used", has("StarterPack"))
	check("but its cash is not paid out", not data.shop.starter and data.cash < 2000, data.cash)
	check("and it still counts as something to give", not Economy.keeps(me, "StarterPack") and Economy.keeps(me, "DepotManager"))
	check("nothing they do not own", not has("CourierPlus") and not has("HornPack"))
	do -- anybody can send the signal that a purchase went through
		local plus = MC.ByKey.CourierPlus
		sent[me].Purchased = nil
		for _ = 1, 5 do
			Engine.fire(service("MarketplaceService"), "PromptGamePassPurchaseFinished", me, plus.id, true)
		end
		Engine.run(4)
		check("saying that you paid is not enough", not has("CourierPlus") and sent[me].Purchased == nil)
		Engine.owned[`1:{plus.id}`] = true
		Engine.run(5)
		check("but one that Roblox is slow about does arrive", has("CourierPlus") and sent[me].Purchased.name == plus.name)
	end
	do
		local rate = Depot.rate(10)
		local owed = math.min(rate * 600 * Depot.OfflineShare, Depot.cap(10, true))
		check("the manager: ten hours away are paid", math.abs(data.depot.banked - owed) < rate, `{data.depot.banked} of {owed}`)
		check("more than four hours' worth", data.depot.banked > rate * 240 * Depot.OfflineShare * 2)
		check("the safe holds three times as much", Depot.cap(10, true) == Depot.cap(10) * 3 and Store.get("Depot").manager == true)
		local full = Depot.cap(10, true)
		check("money over the plain limit is never taken out", Depot.earn(10, full, 5) == full and Depot.earn(10, full, 5, true) == full)
	end
	local starter = MC.ByKey.StarterPack
	Engine.owned[`1:{starter.id}`] = true
	Engine.fire(service("MarketplaceService"), "PromptGamePassPurchaseFinished", me, starter.id, true)
	Engine.run(4)
	check(
		"the Starter Pack pays £15,000 and 30 minutes",
		data.cash == base + 15000 and data.boostLeft > 1750 and data.boostLeft <= 1800,
		`{data.cash} {data.boostLeft}`
	)
	Engine.fire(service("MarketplaceService"), "PromptGamePassPurchaseFinished", me, starter.id, true)
	Engine.run(4)
	check("once", data.cash == base + 15000)
	check("and brings its wrap", Economy.restyle(me, "Hatchback", { wrap = select(2, serverEnv.require(Shared.StyleConfig).lookOf("StarterPack")) }))
	check(
		"which nobody has without it",
		serverEnv.require(Shared.StyleConfig).lookOf("StarterPack") == "wrap" and serverEnv.require(Shared.StyleConfig).lookOf("CourierPlus") == "wrap"
	)
end)

part("gifts", "cash packs", function()
	do
		local dearest = 0
		for _, car in VehicleConfig.List do
			dearest = math.max(dearest, if car.pass then 0 else car.price)
		end
		local pack = MC.packFor(dearest)
		check("one pack covers the dearest car", pack ~= nil and pack.cash >= dearest, dearest)
		local last, best = 0, 0
		for _, item in MC.Products do
			if item.cash then
				check(`{item.name} is a better deal than the one before`, item.cash > last and item.cash / item.robux >= best, item.cash / item.robux)
				last, best = item.cash, item.cash / item.robux
			end
		end
		local before = data.cash
		check("the biggest is paid out", receipt(me, MC.ByKey.CashBank.id, "bank") and data.cash == before + 1600000)
		data.cash = 1000
	end
end)

part("gifts", "the cash track", function()
	local track = MC.Track
	local prices, last, best = {}, 0, 0
	for _, item in MC.Products do
		if item.cash and item.robux <= 799 then
			best = math.max(best, item.cash / item.robux)
		end
	end
	for _, item in track do
		if item.robux > 0 then
			table.insert(prices, item.robux)
		end
		if item.cash then
			check(`{item.name} is more cash than the one before`, item.cash > last)
			last = item.cash
		end
	end
	check("the prices climb as agreed", table.concat(prices, " ") == "39 59 99 199 399 799", table.concat(prices, " "))
	check("the last step beats the plain pack of that price", track[8].cash > MC.ByKey.CashMega.cash and track[8].brings == "VoltEV")
	local cash, boost = data.cash, data.boostLeft
	check("the first is free", remote("ClaimTrack") and data.cash == cash + 1500 and data.shop.track == 1)
	Engine.run(1)
	check("once, and the next has to be paid for", not remote("ClaimTrack") and data.cash == cash + 1500)
	check("the shop is told", Store.get("Profile").track == 1)
	check("the second is paid out", receipt(me, track[2].id, "k2") and data.cash == cash + 10500 and data.shop.track == 2)
	receipt(me, track[2].id, "k2")
	check("the same receipt pays once", data.cash == cash + 10500 and data.shop.track == 2)
	receipt(me, track[6].id, "k6")
	check("one bought out of turn is handed over, but skips nothing", data.cash == cash + 70500 and data.shop.track == 2)
	receipt(me, track[3].id, "k3")
	check("2x cash", data.boostLeft > boost + 2600 and data.shop.track == 3, data.boostLeft - boost)
	Engine.run(1)
	check("the second free one", remote("ClaimTrack") and data.cash == cash + 85500 and data.shop.track == 4)
	for i = 5, 7 do
		receipt(me, track[i].id, `kk{i}`)
	end
	check("up to the last", data.shop.track == 7 and data.cash == cash + 295500, data.cash - cash)
	check("which brings the car and cash", receipt(me, track[8].id, "k8") and Economy.owns(me, "VoltEV") and data.cash == cash + 595500)
	local kept = Data.reconcile(data).shop
	check("all of it is saved", kept.track == 8 and kept.gifted.VoltEV == true)
	Engine.run(1)
	check("nothing comes after it", not remote("ClaimTrack"))
	receipt(me, track[8].id, "k9")
	check("a car they have turns into cash", data.cash == cash + 895500 + 449 * MC.GiftCash and data.shop.track == 8)
end)

part("gifts", "pay of Robux cars", function()
	do
		Economy.setPass(me, "BigRig", "BigStomper")
		local own, best = VehicleConfig.ById.BigStomper.payBonus, VehicleConfig.List[1]
		for _, car in VehicleConfig.List do
			if not car.pass and car.payBonus > best.payBonus then
				best = car
			end
		end
		check("its own bonus at first", Economy.payBonus(me, "BigStomper") == own)
		local Goals = serverEnv.require(Shared.GoalConfig)
		for i, car in VehicleConfig.List do
			if car.pass then
				local before, after = VehicleConfig.List[i - 1], VehicleConfig.List[i + 1]
				check(
					`{car.name} is a legendary car, and pays like the ones beside it`,
					car.tier == 5 and before.tier == 5 and car.payBonus >= before.payBonus and car.payBonus <= after.payBonus,
					car.payBonus
				)
				local nextCar, better = Goals.nextCar({ owned = { Hatchback = true, [car.id] = true } })
				check("the next car after it is the one above it", nextCar == after and better, nextCar.id)
			end
		end
		local lesser, step = Goals.nextCar({ owned = { Hatchback = true, EclipseLM = true } })
		check("with the best car, one that was skipped is no step up", lesser.id == "Bean" and not step)
		data.owned[best.id] = true
		check("then that of the best car bought", best.payBonus > own and Economy.payBonus(me, "BigStomper") == best.payBonus)
		check("a bought car keeps its own", Economy.payBonus(me, "Hatchback") == VehicleConfig.ById.Hatchback.payBonus)
		local line = S("JobGenerator").payout(
			{ type = "Standard", payment = 1000, timeLimit = 100, xp = 1 },
			{ vehicle = VehicleConfig.ById.BigStomper, payBonus = best.payBonus, timeLeft = 0, streak = 0 }
		)
		check("which is what a delivery pays", line.total == math.floor(1000 * best.payBonus + 0.5), line.total)
		data.owned[best.id] = nil
	end
end)

part("gifts", "gifts", function()
	meet()
	local function give(key, userId, note)
		Engine.run(3.2) -- a gift can be prepared every three seconds
		return remote("PrepareGift", key, userId, note or 1)
	end
	check("not to yourself", not give("Overdrive", 1))
	check("not to somebody who is not here", not give("Overdrive", 99))
	check("not something that is not on the list", not give("StreakSaver", 2) and not give("nonsense", 2) and not give(nil, 2))
	check("not with a note of your own", not remote("PrepareGift", "Overdrive", 2, "hello") and not give("Overdrive", 2, 99))
	check("a gift is prepared", give("Overdrive", 2, 3))
	check("and in the save before any money moves", Engine.stores.DeliveryRush_Player_v1.Player_1.data.shop.giving.Overdrive.to == 2)
	Engine.fire(service("MarketplaceService"), "PromptProductPurchaseFinished", 1, MC.GiftFor.Overdrive.id, false)
	check("changing your mind forgets it", data.shop.giving.Overdrive == nil)
	give("Overdrive", 2, 3)
	local early
	Engine.task.spawn(function()
		early = Money.processReceipt({ PlayerId = 1, ProductId = MC.GiftFor.Overdrive.id, PurchaseId = "g1" })
	end)
	check("asked twice at once, the second has to wait", not receipt(me, MC.GiftFor.Overdrive.id, "g1") and tostring(early):find("PurchaseGranted") ~= nil)
	check("it is paid for", receipt(me, MC.GiftFor.Overdrive.id, "g1"))
	check("the other player has the pass", Economy.hasPass(other, "Overdrive") and theirs.shop.gifted.Overdrive == true)
	check("and it is saved", Engine.stores.DeliveryRush_Player_v1.Player_2.data.shop.gifted.Overdrive == true)
	do
		local news = sent[other].Gifts and sent[other].Gifts[1]
		check("they are told who it is from", news and news.from == "Anna" and news.key == "Overdrive" and news.note == 3 and news.cash == nil)
	end
	check("the buyer has nothing of it", not has("Overdrive") and sent[me].Purchased.name == "Gift sent!")
	check("the mailbox is empty again", #Engine.stores.DeliveryRush_Player_v1_Gifts.Gift_2.list == 0)
	receipt(me, MC.GiftFor.Overdrive.id, "g1")
	check("the same receipt gives nothing more", #theirs.shop.got == 1 and #Engine.stores.DeliveryRush_Player_v1_Gifts.Gift_2.list == 0)
	do
		local ok, message = give("Overdrive", 2)
		check("they have it now, so it can not be given again", not ok and tostring(message):find("already") ~= nil, message)
	end
	do -- cash, while the store has a bad moment
		local before = theirs.cash
		give("CashSmall", 2)
		Engine.storeFailures = 3
		check("no money is taken while the mailbox is down", not receipt(me, MC.GiftFor.CashSmall.id, "g2") and theirs.cash == before)
		Engine.storeFailures = 0
		check("the next try goes through", receipt(me, MC.GiftFor.CashSmall.id, "g2") and theirs.cash == before + 8000, theirs.cash - before)
	end
	do -- posted, but the buyer's own save fails: Roblox asks again after the gift was opened
		local before = theirs.cash
		Engine.task.spawn(function()
			Gift.post(2, { id = "g2", key = "CashSmall", from = "Anna", note = 1 })
			Gift.collect(other)
		end)
		Engine.run(3)
		check("a gift posted again after it was taken in arrives once", theirs.cash == before and #Engine.stores.DeliveryRush_Player_v1_Gifts.Gift_2.list == 0)
	end
	do -- a pass they buy themselves in the meantime
		give("ArmouredCargo", 2)
		Economy.setPass(other, "ArmouredCargo")
		local before = theirs.cash
		receipt(me, MC.GiftFor.ArmouredCargo.id, "g3")
		check(
			"a gift they already have turns into cash",
			theirs.cash == before + MC.ByKey.ArmouredCargo.robux * MC.GiftCash and sent[other].Gifts[1].cash == MC.ByKey.ArmouredCargo.robux * MC.GiftCash
		)
	end
	do -- leaving before it arrives
		give("BigRig", 2, 2)
		give("SeasonPass", 2)
		leave(other)
		check("a gift for somebody who left is paid for", receipt(me, MC.GiftFor.BigRig.id, "g4") and receipt(me, MC.GiftFor.SeasonPass.id, "g5"))
		check("and waits in the mailbox", #Engine.stores.DeliveryRush_Player_v1_Gifts.Gift_2.list == 2)
		other = join("Ben", 2)
		Engine.run(10)
		theirs = Data.get(other)
		check("they get it when they come back", Economy.owns(other, "BigStomper") and theirs.season.pass and #sent[other].Gifts == 2, theirs.season.pass)
		check("with the first gift still there", Economy.hasPass(other, "Overdrive"))
		check("nothing is left in the mailbox", #Engine.stores.DeliveryRush_Player_v1_Gifts.Gift_2.list == 0)
	end
	do -- bought with nobody picked
		check(
			"a gift for nobody stays with the buyer",
			receipt(me, MC.GiftFor.PriorityDispatch.id, "g6") and has("PriorityDispatch") and data.shop.gifted.PriorityDispatch
		)
		local before = data.cash
		receipt(me, MC.GiftFor.PriorityDispatch.id, "g7")
		check("or is worth cash the second time", data.cash == before + 149 * MC.GiftCash, data.cash - before)
	end
	for key in MC.GiftFor do
		if not MC.ByKey[key] or MC.ByKey[key].robux ~= MC.GiftFor[key].robux then
			check(`the gift of {key} is a real item`, false)
		end
	end
end)

part("town", "for the whole town", function()
	meet()
	local Treat, Events, Quests = S("Treat"), S("EventService"), S("QuestService")
	do
		data.boostLeft = 600
		check("a treat is paid out", receipt(me, MC.ByKey.TownTreat.id, "t1") and Treat.active())
		Engine.run(1)
		check("everybody hears who it is from", sent[other].Treat.by == "Anna" and sent[other].Notice ~= nil and Store.get("Treat").endsAt > 0)
		local left = data.boostLeft
		Engine.run(5)
		check("a boost of your own waits meanwhile", data.boostLeft == left and left > 590, `{left} {data.boostLeft}`)
		local ends = sent[me].Treat.endsAt
		receipt(me, MC.ByKey.TownTreat.id, "t2")
		check("a second treat goes on the end", math.abs(sent[me].Treat.endsAt - ends - 600) < 1)
	end
	do
		check("events are paid for", receipt(me, MC.ByKey.StartInvasion.id, "e1"))
		Engine.run(2)
		local event = Events.current()
		check("and start when the town is free", event and event.kind == "Invasion" and #data.shop.events == 0, event and event.kind)
		receipt(other, MC.ByKey.StartRush.id, "e2")
		Engine.run(2)
		check("never on top of another", Events.current().kind == "Invasion" and theirs.shop.events[1] == "RushHour")
		leave(other)
		check("one that did not start is kept", Engine.stores.DeliveryRush_Player_v1.Player_2.data.shop.events[1] == "RushHour")
		Events.current().endsAt = 0
		Engine.run(8)
		check("and does not start without its buyer", Events.current() == nil)
		other = join("Ben", 2)
		Engine.run(9)
		theirs = Data.get(other)
		check("but does when they are back", Events.current() and Events.current().kind == "RushHour" and #theirs.shop.events == 0)
		Events.finish()
	end
end)

part("town", "plates and horns", function()
	do
		local Vehicles = S("VehicleService")
		local function plates()
			local n, words = 0, nil
			for _, child in Vehicles.get(me).model:GetChildren() do
				if child.Name == "OwnPlate" then
					n += 1
					words = child:FindFirstChild("TextLabel", true).Text
				end
			end
			return n, words
		end
		check("no plates without the pass", not remote("SetPlate", "ANNA 1") and plates() == 0)
		Economy.setPass(me, "NumberPlate")
		Engine.run(2.5)
		check(
			"words are tidied and fitted front and back",
			remote("SetPlate", " anna  1!") and select(2, plates()) == "ANNA 1" and plates() == 2,
			select(2, plates())
		)
		Engine.run(2.5)
		do
			local ok, message = remote("SetPlate", "HELLO")
			check("one plate a minute, or people would chat with them", not ok and tostring(message):find("seconds") and data.shop.plate == "ANNA 1", message)
		end
		Engine.skip(60)
		check("rude ones are refused", not remote("SetPlate", "RUDE 1") and data.shop.plate == "ANNA 1")
		Engine.skip(60)
		Engine.filterDown = true
		check("none get through while the filter is down", not remote("SetPlate", "BEN 2") and data.shop.plate == "ANNA 1")
		Engine.filterDown = false
		for _, bad in { "ABCDEFGHI", "!!!", 5, ("A"):rep(500) } do
			Engine.run(2.5)
			check(`"{tostring(bad):sub(1, 10)}" is refused`, not remote("SetPlate", bad))
		end
		local Plates, Fits, Geometry = serverEnv.require(Shared.NumberPlates), serverEnv.require(Shared.PlateFits), serverEnv.require(Shared.VehicleGeometry)
		local sits = true
		for _, car in VehicleConfig.List do
			local g, fit = Geometry[car.id], Fits[car.id]
			if not fit or math.abs(fit.front.Z - g.front) > 1.2 or math.abs(fit.back.Z - g.back) > 1.2 or fit.front.Y < 0.7 or fit.back.Y > 5 then
				sits = false
				print("     ", car.id, fit and fit.front, g.front, fit and fit.back, g.back)
			end
		end
		check("every car has a place for plates at its two ends", sits)
		check("an old plate that is too long is dropped", Plates.clean("ABCDEFGHI") == nil)
		Engine.run(2.5)
		check("they come off again", remote("SetPlate", "") and plates() == 0)

		local Horns = serverEnv.require(Shared.HornConfig)
		local Sounds = serverEnv.require(Shared.SoundConfig)
		for _, horn in Horns.List do
			local def = Sounds[horn.sound]
			check(`the {horn.name} horn can be heard`, def ~= nil and (def.id > 0 or def.fallback ~= nil))
		end
		check("the pack's horns need the pack", not remote("SetHorn", "Duck") and data.shop.horn == "Classic")
		Economy.setPass(me, "HornPack")
		Engine.run(0.5)
		check("with it they fit", remote("SetHorn", "Duck") and Vehicles.get(me).model:GetAttribute("Horn") == "Duck")
		check("nonsense does not", not remote("SetHorn", "Trumpet") and not remote("SetHorn", nil))
		Vehicles.seat(me)
		Engine.run(1.5)
		clientEnv.require(Client.Horn).honk()
		Engine.run(1)
		check("honking reaches everybody", Vehicles.get(me).model:GetAttribute("HornAt") ~= nil)
		data.shop.gifted.PriorityDispatch, data.shop.starter, data.shop.got = true, true, { "a", "b" }
		local again = Data.reconcile(data)
		check(
			"all of it survives a save",
			again.shop.horn == "Duck" and again.shop.starter and again.shop.gifted.PriorityDispatch and #again.shop.got == #data.shop.got
		)
		local junk = Data.reconcile({
			version = 2,
			shop = { gifted = { Nonsense = true }, events = { "Boo" }, plate = 5, horn = 7, giving = { Overdrive = 1 }, got = { 5 } },
			title = "t_vip",
		})
		check(
			"and rubbish does not",
			next(junk.shop.gifted) == nil and #junk.shop.events == 0 and junk.shop.plate == "" and junk.shop.horn == "Classic" and next(junk.shop.giving) == nil
		)
	end
end)

part("town", "VIP and club", function()
	do
		local Titles = S("TitleService")
		check("the VIP title comes with Courier+ only", not remote("SetTitle", "t_vip"))
		Economy.setPass(me, "CourierPlus")
		Engine.run(0.6)
		check("and then it can be worn", remote("SetTitle", "t_vip") and data.title == "t_vip")
		Titles.show(me)
		local cash = data.cash
		Engine.subscribed[1] = true
		Engine.fire(service("Players"), "UserSubscriptionStatusChanged", me, "EXP-1")
		Engine.run(1)
		check("joining the club pays today's packet", has("Club") and data.cash > cash and data.shop.clubDay > 0, data.cash - cash)
		cash = data.cash
		Engine.fire(service("Players"), "UserSubscriptionStatusChanged", me, "EXP-1")
		Engine.run(65)
		check("one a day", data.cash == cash)
		Engine.dayOffset = (Engine.dayOffset or 0) + 1
		Engine.run(65)
		check("and the next day another", data.cash > cash)
		Engine.subscribed[1] = false
		Engine.fire(service("Players"), "UserSubscriptionStatusChanged", me, "EXP-1")
		Engine.run(1)
		check("until it runs out", not has("Club") and not Economy.keeps(me, "Club"))
	end
	check("ads stay off until they are set up", not remote("WatchAd"))
end)

part("screens", "screens", function()
	if not other then
		meet()
	end
	do
		Economy.setPass(me, "HornPack")
		Economy.setPass(me, "NumberPlate")
		local screens = me.PlayerGui
		local function UI(name)
			return clientEnv.require(Client.UI[name])
		end
		local function press(root, name)
			local button = root:FindFirstChild(name, true)
			check(`there is a {name} to press`, button ~= nil)
			if button then
				Engine.fire(button, "Activated")
				Engine.run(0.8)
			end
		end
		Economy.pushProfile(me)
		Engine.run(1)

		-- the Starter Pack on the main screen
		local offer = screens.StarterOffer.Holder
		local ride = clientEnv.require(Client.Drive.DriveController)
		check("somebody with the Starter Pack is not offered it", not has("StarterPack") or not offer.Visible)
		local mine = Store.get("Profile")
		local without = table.clone(mine)
		without.passes = table.clone(mine.passes)
		without.passes.StarterPack = nil
		Store.set("Profile", without)
		Engine.run(2)
		check("the Starter Pack is offered", offer.Visible)
		check("with the live price on it", offer:FindFirstChild("Price", true).Text:find("42") ~= nil, offer:FindFirstChild("Price", true).Text)
		Engine.keys.W = true
		Engine.run(3)
		check("it stays while driving", offer.Visible and ride.telemetry.forwardSpeed > 20, ride.telemetry.forwardSpeed)
		Engine.keys.W = false
		Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = roblox.Enum.KeyCode.U, UserInputType = roblox.Enum.UserInputType.Keyboard }, false)
		Engine.run(1)
		check("U opens the shop on it", UI("Phone").isOpen() and UI("Phone").page() == "Shop" and screens.Phone:FindFirstChild("StarterPack", true) ~= nil)
		check("and it makes way for the shop", not offer.Visible)
		UI("Phone").close()
		Store.set("Profile", mine)
		Engine.run(1)

		local tag = screens.Menu:FindFirstChild("Shop", true).Badge
		check("the shop button says there is something free", tag.Visible)
		UI("Phone").open("Shop")
		Engine.run(1)
		local shop = screens.Phone
		check(
			"the free step can be claimed, the others are locked",
			shop:FindFirstChild("Track1", true):FindFirstChild("Take") and shop:FindFirstChild("Track4", true):FindFirstChild("Locked")
		)
		press(shop:FindFirstChild("Track1", true), "Take")
		Engine.run(1)
		check("claiming it clears the tag", data.shop.track == 1 and not tag.Visible)
		press(shop:FindFirstChild("Track2", true), "Take")
		check("the next one is bought", Engine.prompted[#Engine.prompted] == MC.Track[2].id)
		local Style = serverEnv.require(Shared.StyleConfig)
		for _, item in MC.Passes do
			local there = shop:FindFirstChild(item.key, true) ~= nil or (item.starter == true and has(item.key))
			local look = Style.lookOf(item.key) ~= nil and item.key ~= "CourierPlus" and not item.starter
			check(`{item.name} {if look then "is left to the garage" else "is in the shop"}`, there == not look)
		end
		for _, item in MC.Products do
			local card = shop:FindFirstChild(item.key, true)
			local kept = item.key == "StreakSaver" or item.ad
			check(`{item.name} {if kept then "is not listed" else "is in the shop"}`, (card ~= nil) == not kept)
		end
		for _, item in { MC.ByKey.CashSmall, MC.ByKey.Overdrive, MC.ByKey.RainbowPack, MC.ByKey.VoltEV } do
			local card = (if item.vehicle then shop:FindFirstChild("CarRow", true) else shop):FindFirstChild(item.key, true) -- the track shows the car too
			press(card, "Buy")
			check(`buying {item.name} asks for the right thing`, Engine.prompted[#Engine.prompted] == item.id, Engine.prompted[#Engine.prompted])
		end
		check(
			"the club is there, ads and private servers are not",
			shop:FindFirstChild("Club", true) and not shop:FindFirstChild("Ad", true) and not shop:FindFirstChild("Private", true)
		)
		press(shop, "OpenPass")
		check("the season pass opens from the shop", UI("Phone").page() == "Season")
		press(shop, "BuyPass")
		check("and is sold there", Engine.prompted[#Engine.prompted] == MC.ByKey.SeasonPass.id)
		press(shop, "PassBack")
		check("Back leads to the shop", UI("Phone").page() == "Shop")
		check("with the cars still on the banners", shop:FindFirstChild("RainbowPack", true).Hero:FindFirstChild("Look") ~= nil)
		check("nothing is a present yet", not shop:FindFirstChild("GiftOverdrive", true))
		press(shop, "GiftMode")
		check("what cannot be given is put away", not shop:FindFirstChild("TownTreat", true))
		UI("Phone").open("Goals")
		UI("Phone").open("Shop")
		Engine.run(0.5)
		check(
			"coming back later, things are bought again and not given",
			not shop:FindFirstChild("GiftOverdrive", true) and shop:FindFirstChild("TownTreat", true)
		)
		press(shop, "GiftMode")
		press(shop, "GiftNebulaWrap")
		Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = roblox.Enum.KeyCode.J, UserInputType = roblox.Enum.UserInputType.Keyboard }, false)
		Engine.run(0.4)
		check("menu keys leave the shop alone under the gift window", UI("Phone").isOpen() and UI("Phone").page() == "Shop")
		press(screens.Gifts, "To2")
		press(screens.Gifts, "Note4")
		local before = #Engine.prompted
		press(screens.Gifts, "Send")
		Engine.run(1)
		check("sending asks for the gift's own product", Engine.prompted[#Engine.prompted] == MC.GiftFor.NebulaWrap.id and #Engine.prompted == before + 1)
		check(
			"with the friend and the note in the save",
			data.shop.giving.NebulaWrap and data.shop.giving.NebulaWrap.to == 2 and data.shop.giving.NebulaWrap.note == 4
		)
		check("and the window is gone", not screens.Gifts.Enabled)
		press(shop, "GiftMode")
		press(shop:FindFirstChild("HornPack", true) or shop, "Buy")
		UI("Personal").close()
		UI("Personal").open("Horns")
		Engine.run(0.5)
		press(screens.Personal, "Train")
		check("a horn is picked from its window", data.shop.horn == "Train", data.shop.horn)
		UI("Personal").open("Plates")
		Engine.run(0.5)
		screens.Personal:FindFirstChild("Words", true).Text = "van 7"
		Engine.run(1.5)
		press(screens.Personal, "Fit")
		Engine.run(1)
		check("plates are typed and fitted", data.shop.plate == "VAN 7", data.shop.plate)
		UI("Phone").close()

		-- a present never gets in the way of a delivery
		local jobs = Store.get("Offers").jobs
		remote("AcceptJob", jobs[1].id)
		Engine.run(1)
		S("Network").send(me, "Gifts", { { key = "NebulaWrap", from = "Ben", note = 1 } })
		Engine.run(4)
		check("the Starter Pack stays up during a delivery", has("StarterPack") or screens.StarterOffer.Holder.Visible)
		check("a present waits while there is a delivery", not screens.Gifts.Enabled and Store.get("Delivery"))
		remote("CancelJob")
		Engine.run(3)
		check("and opens afterwards", screens.Gifts.Enabled)
		press(screens.Gifts, "Open")
		Engine.run(1.5)
		press(screens.Gifts, "Thanks")
		check("a wrap leads on to the garage", not screens.Gifts.Enabled and UI("Garage").page() ~= nil)
		UI("Garage").close()
		Engine.run(1)

		data.streak = 7
		Economy.breakStreak(me)
		UI("Phone").open("Jobs")
		Engine.run(1)
		press(screens.Phone:FindFirstChild("StreakSaver", true) or screens.Phone, "Save")
		check("a stolen streak can be saved from the job list", Engine.prompted[#Engine.prompted] == MC.ByKey.StreakSaver.id)
		receipt(me, MC.ByKey.StreakSaver.id, "ss")
		check("which brings it back and clears the offer", data.streak == 7 and not screens.Phone:FindFirstChild("StreakSaver", true))
		UI("Phone").open("Depot")
		Engine.run(1)
		check("somebody with a manager is not sold one", not screens.Phone:FindFirstChild("Manager", true))
		UI("Phone").close()
	end
end)

for _, message in Engine.errors do
	print("SCRIPT ERROR", message)
end
check("no script errors", #Engine.errors == 0)
local ids, twice = {}, nil
for id in hidden:gmatch("id = ([1-9]%d*)") do
	twice = if ids[id] then id else twice
	ids[id] = true
	table.insert(ids, id)
end
check("every item sold has a number of its own", #ids == 63 and not twice, `{#ids} {twice or ""}`)
check("only the ad reward has none", select(2, hidden:gsub("id = 0", "")) == 1 and hidden:find('key = "AdBoost", id = 0', 1, true) ~= nil)
check(
	"the club, ads and private servers are still off",
	hidden:find('subscription = ""') and hidden:find("PrivateServers = false") and hidden:find("on = false")
)
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	require("@lune/process").exit(1)
end
