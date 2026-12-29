--[[ lune run tests/economy [casual|regular|keen] [seed] [pass|solve] : plays the whole economy, day by day, with
	every source of money. "pass" adds the paid season track; "solve" prints what each car should cost for the waits in WAIT.

	tests/world checks how long cars take on delivery pay alone. This one adds what players really get on top: town
	events, chases, 2x cash, quests, the calendar, play time, the season, ranks and level-ups. Pay comes from the game's
	own JobGenerator and configs, so changing a number there changes the result here. How well people drive is a guess
	(see PLAYERS); compare it with real numbers once the game is out.

	Run it after changing anything about money. It fails when the pace leaves the targets in docs/vault/Design/Economy.md.
]]
local Engine = require("./engine")
local process = require("@lune/process")

-- speed: share of the top speed held on average. late: deliveries that miss the clock. escape / rush / fragile: how often
-- those go well. crates: collected per supply drop. goals: how many of the day's quests they go out of their way for.
-- race: how often they join one, then the chance to be first, in the first two and in the first three.
local PLAYERS = {
	casual = {
		minutes = 20,
		playDays = 0.6,
		speed = 0.45,
		gap = 30,
		late = 0.25,
		escape = 0.6,
		rush = 0.5,
		fragile = 0.45,
		crates = 1,
		goals = 0.6,
		race = { 0.5, 0.15, 0.35, 0.55 },
	},
	regular = {
		minutes = 40,
		playDays = 0.8,
		speed = 0.55,
		gap = 25,
		late = 0.15,
		escape = 0.8,
		rush = 0.75,
		fragile = 0.6,
		crates = 1.5,
		goals = 0.85,
		race = { 0.6, 0.35, 0.6, 0.75 },
	},
	keen = {
		minutes = 90,
		playDays = 1,
		speed = 0.62,
		gap = 20,
		late = 0.08,
		escape = 0.95,
		rush = 0.9,
		fragile = 0.8,
		crates = 2.5,
		goals = 1,
		race = { 0.7, 0.6, 0.8, 0.9 },
	},
}
-- Minutes of play each car should take a regular player, for "solve": a flurry in the first hour, then about one a
-- session, then a few sessions each for the dream cars
local WAIT = { 7, 10, 14, 18, 22, 26, 30, 34, 37, 40, 43, 46, 50, 54, 58, 62, 66, 72, 78, 85, 92, 100, 110, 120, 135, 150, 170, 190 }
local MAP_WAIT, MAP_AFTER = 100, 20 -- the same for Manhaven, bought after this many cars
local who = process.args[1] or "regular"
local solve, withPass = process.args[3] == "solve", process.args[3] == "pass"
local P = PLAYERS[who]
assert(P, "casual, regular or keen")

Engine.loadPlace("build/DeliveryRush.rbxl", false)
local env = Engine.environment({})
local Shared, Server = Engine.service("ReplicatedStorage").Shared, Engine.service("ServerScriptService").Server
local R = function(name)
	return env.require(Shared[name])
end
local Config, Events, Vehicles, Stats, Rewards = R("DeliveryConfig"), R("EventConfig"), R("VehicleConfig"), R("VehicleStats"), R("RewardConfig")
local Progression, Season, Ranks, Goals, Game = R("Progression"), R("SeasonConfig"), R("RankConfig"), R("GoalConfig"), R("GameConfig")
local City, Speedway, Maps, Depot = R("CityData"), R("SpeedwayConfig"), R("MapConfig"), R("DepotConfig")
local Jobs = env.require(Server.JobGenerator)
local rng = Engine.Random(tonumber(process.args[2]) or ({ casual = 11, regular = 12, keen = 13 })[who])

-- Real jobs of every kind, made once: the map does not change, only the level bonus does
local pool = {}
for _, id in Config.Order do
	pool[id] = {}
	for i = 1, 50 do
		local spot = City.Locations[rng:NextInteger(1, 155)] -- all in Pinebrook
		pool[id][i] = Jobs.create(rng, spot.x, spot.z, 1, 5, id, {}, {})
	end
end

local cash, xp, boost, streak = Game.StartingCash, 0, 0, 0
local owned = { [Game.StarterVehicle] = true }
local ladder = {}
for _, v in Vehicles.List do
	if not v.pass then
		table.insert(ladder, v)
	end
end
local at, fitted = 1, 0 -- place on the ladder, parts bought for this car
local clock, deliveries, eventIn, raids = 0, 0, Events.Personal.Every[1], 0 -- clock: seconds played
local income, reached = {}, {}
local jobsDone, ranksPaid, stars = {}, {}, 0
local goalsDone = 0

local function level()
	return (Progression.fromXP(xp))
end
local function bestPay()
	local best = 1
	for id in owned do
		best = math.max(best, Vehicles.ById[id].payBonus)
	end
	return best
end
local function scale(amount)
	return math.floor(Rewards.scale(amount or 0, level(), bestPay()) / 5 + 0.5) * 5
end
local function earn(source, amount)
	cash += amount
	income[source] = (income[source] or 0) + amount
end
local function gainXP(amount)
	local before = level()
	xp += amount
	for l = before + 1, level() do
		earn("level ups", Rewards.levelUp(l, bestPay()))
	end
end
local city, cityAt, couriers = Maps.List[2], nil, 0
local price = {}
for i, v in ladder do
	price[i] = v.price
end
local function partCost(stage)
	local base = math.max(price[at], 1500)
	return if solve then base * (if stage == 1 then 0.05 else 0.14) else Stats.upgradeCost(ladder[at].id, stage)
end
local function shop()
	while ladder[at + 1] do
		-- a courier now and then, when one costs little next to the next car
		if level() >= Depot.MinLevel and couriers < Depot.MaxCouriers and Depot.cost(couriers) < price[at] * 0.35 and cash >= Depot.cost(couriers) then
			cash -= Depot.cost(couriers)
			couriers += 1
		end
		-- the first stage of everything and the second of half of it, then the next car
		if fitted < #Stats.UpgradeOrder + 3 then
			local cost = partCost(if fitted < #Stats.UpgradeOrder then 1 else 2)
			if cash < cost then
				return
			end
			cash -= cost
			fitted += 1
			continue
		end
		if not cityAt and at > MAP_AFTER and level() >= city.level then
			if if solve then clock >= reached[at] + MAP_WAIT * 60 else cash >= city.price then
				if solve then
					print("MAP", cash)
					cash = 0
				else
					cash -= city.price
				end
				cityAt = clock
				if solve then
					reached[at] = clock
				end
				continue
			end
			return
		end
		if solve then
			if clock < (reached[at] or 0) + WAIT[at] * 60 then
				return
			end
			price[at + 1] = cash / 1.03
			print("CAR", at + 1, price[at + 1])
			cash = 0
		elseif cash >= price[at + 1] * 1.03 then -- and a little on paint
			cash -= price[at + 1] * 1.03
		else
			return
		end
		at += 1
		fitted = 0
		owned[ladder[at].id] = true
		reached[at] = clock
	end
end
local function goal(id, done)
	local g = Goals.List[goalsDone + 1]
	if g and g.id == id and done then
		goalsDone += 1
		earn("starter goals", g.cash)
	end
end

-- Town events run on the same clock for everyone
local town, townFrom, lastKind = nil, 0, ""
local function townEvent(car)
	while clock >= townFrom + Events.Every or not town do
		townFrom = if town then townFrom + Events.Every else Events.FirstEventAfter
		local kinds, total = {}, 0
		for kind, def in Events.Town do
			if kind ~= lastKind then
				table.insert(kinds, kind)
				total += def.weight
			end
		end
		table.sort(kinds)
		local roll = rng:NextNumber() * total
		for _, kind in kinds do
			roll -= Events.Town[kind].weight
			town = kind
			if roll <= 0 then
				break
			end
		end
		lastKind = town
		if town == "CrateDrop" then
			local def = Events.Town.CrateDrop
			for _ = 1, math.floor(P.crates + rng:NextNumber()) do
				earn("town events", scale((def.cash[1] + def.cash[2]) / 2 * (if cityAt then city.pay else 1)))
				gainXP(15)
				clock += 15
			end
		elseif town == "BigOrder" then
			earn("town events", scale(Events.Town.BigOrder.cash * (if rng:NextNumber() < 0.6 then 1 else 0.5)))
			gainXP(Events.Town.BigOrder.xp)
		elseif town == "Invasion" then
			earn("town events", scale(Events.Town.Invasion.cash * 3))
		elseif town == "Race" and rng:NextNumber() < P.race[1] then
			local def, luck, place = Events.Town.Race, rng:NextNumber(), 1
			while place < 4 and luck > P.race[place + 1] do
				place += 1
			end
			gainXP(def.xp[place])
			if def.shares[place] then
				earn("races", math.min(def.cap, scale(def.cash)) * def.shares[place])
			end
			clock += def.laps * City.Track.length / (car.topSpeed * 0.9) + 25 -- with the way there and back
		end
	end
	return if clock >= townFrom and clock < townFrom + Events.Town[town].duration then town else nil
end

local seasonPoints, seasonTier, seasonId, seasonToday = 0, 0, 0, 0
local function points(amount, day)
	local id, _, double = Season.at(Season.FirstDay + day)
	if id ~= seasonId then
		seasonId, seasonPoints, seasonTier = id, 0, 0
	end
	seasonPoints += amount * (if double then 2 else 1)
	local tiers = Season.tiers(id)
	while tiers[seasonTier + 1] and seasonPoints >= tiers[seasonTier + 1].points do
		seasonTier += 1
		earn("season", scale(tiers[seasonTier].cash))
		boost += (tiers[seasonTier].boost or 0) * 60
		local paid = withPass and Season.paid(id)[seasonTier]
		if paid then
			earn("season pass", scale(paid.cash))
			boost += (paid.boost or 0) * 60
		end
	end
end

local calendar, stamps = 0, 0
local totalDays, playedDays = 0, 0
local perDay = {}
local seasonBest = 0
while at < #ladder and totalDays < 900 do
	local day = totalDays
	totalDays += 1
	if day % 7 == 0 then
		stamps = 0
	end
	if day > 0 and rng:NextNumber() > P.playDays then
		continue
	end
	playedDays += 1
	seasonToday = 0
	local started, played, dayCash = clock, 0, 0
	for _, amount in income do
		dayCash -= amount
	end
	local dayOnTime = 0
	local claimedPlay = 0
	local didDaily = false
	local daily = 0
	if playedDays % 5 == 0 then -- a lap or two most weeks
		clock += 200
		for medal = 1, if who == "casual" then 1 elseif who == "regular" then 2 else 3 do
			earn("speedway", scale(Speedway.Medals[medal].cash))
			gainXP(Speedway.Medals[medal].xp)
		end
	end
	while played < P.minutes * 60 do
		if not didDaily and deliveries >= 2 then
			didDaily = true
			calendar = calendar % #Rewards.Daily + 1
			local prize = Rewards.Daily[calendar]
			local extra = 0
			if prize.car then
				if owned[prize.car] then
					extra = prize.orCash
				end
				owned[prize.car] = true
			end
			earn("calendar", scale((prize.cash or 0) + extra))
			boost += (prize.boost or 0) * 60
			goal("daily", true)
		end
		-- three offers, one of the best two
		local car, lvl = ladder[at], level()
		local levelBonus = 1 + Config.LevelPayBonus * (lvl - 1)
		local offers = {}
		for i = 1, 3 do
			local pick = "Standard"
			if i > 1 then
				local total = 0
				for _, id in Config.Order do
					local t = Config.Types[id]
					total += if lvl >= t.minLevel and car.tier >= t.minTier then t.weight else 0
				end
				local roll = rng:NextNumber() * total
				for _, id in Config.Order do
					local t = Config.Types[id]
					if lvl >= t.minLevel and car.tier >= t.minTier then
						roll -= t.weight
						if roll <= 0 then
							pick = id
							break
						end
					end
				end
			end
			offers[i] = table.clone(pool[pick][rng:NextInteger(1, #pool[pick])])
			offers[i].payment = math.floor(offers[i].payment * levelBonus / 5 + 0.5) * 5
		end
		table.sort(offers, function(a, b)
			return a.payment / (a.distance + a.pickupDistance) > b.payment / (b.distance + b.pickupDistance)
		end)
		local job = offers[rng:NextInteger(1, 2)]
		local kind = Config.Types[job.type]
		if deliveries < 2 then
			job = table.clone(pool.Standard[rng:NextInteger(1, 50)])
			job.distance, job.pickupDistance = 450, 260
		end
		local speed = car.topSpeed * 1.05 * P.speed
		-- learning to drive and finding the menus
		local learning = if deliveries < 10 then 1.6 - deliveries * 0.06 else 1
		local seconds = (P.gap + (job.distance + job.pickupDistance) / speed) * learning
		local onTime = rng:NextNumber() > P.late
		local raid, lost = nil, false
		eventIn = math.max(0, eventIn - 1)
		local personal = nil
		if kind.fragile then
			personal = nil
		elseif Events.Breakdown.Always[job.type] then
			personal = "breakdown" -- on top of what is due, which waits
		elseif Events.Raid.Always[job.type] or deliveries == 1 then
			personal = "raid"
		elseif eventIn == 0 then
			local roll = rng:NextNumber() * 100
			local weights = Events.Personal.Weights
			personal = if roll < weights.raid then "raid" elseif roll < weights.raid + weights.breakdown then "breakdown" else "rush"
		end
		if personal and not Events.Breakdown.Always[job.type] then
			eventIn = rng:NextInteger(Events.Personal.Every[1], Events.Personal.Every[2])
		end
		if personal == "raid" then
			local drive = if deliveries == 1 then Events.Raid.FirstDrive else Events.Raid.Drive
			local further = math.max(0, drive * speed * 0.8 - job.distance)
			job.payment += further * kind.payPerStud * levelBonus
			seconds += further / speed
			lost = deliveries > 1 and rng:NextNumber() > P.escape
			raid = if lost then nil else "escaped"
		elseif personal == "rush" then
			job.rush = true
			seconds = P.gap + job.pickupDistance / speed + 48
			onTime = rng:NextNumber() < P.rush
		elseif personal == "breakdown" then
			seconds += 20
			earn("roadside help", scale(Events.Breakdown.Cash + Events.Breakdown.QuickCash * 0.6))
			gainXP(Events.Breakdown.XP)
		end
		clock += seconds
		played += seconds
		boost = math.max(0, boost - seconds)
		if lost then
			streak = 0
			continue
		end
		local from = clock
		local event = townEvent(car)
		played += clock - from -- an event takes time too
		local plain = {
			vehicle = car,
			timeLeft = if onTime then job.timeLimit * 0.25 else -5,
			streak = streak,
			integrity = if kind.fragile then (if rng:NextNumber() < P.fragile then 1 else 0.5) else nil,
		}
		local rush = job.rush
		job.rush = nil
		local base = Jobs.payout(job, plain).total
		plain.raid, job.rush = raid, rush
		plain.mapPay = if cityAt then city.pay else nil
		local personalPay = Jobs.payout(job, plain).total
		base *= plain.mapPay or 1
		local multipliers = {}
		if event == "Rain" then
			table.insert(multipliers, { label = "", factor = Events.Town.Rain.payMultiplier })
		elseif event == "RushHour" then
			table.insert(multipliers, { label = "", factor = Events.Town.RushHour.payMultiplier })
		elseif event == "Surge" and rng:NextInteger(1, 3) == 1 then
			table.insert(multipliers, { label = "", factor = Events.Town.Surge.payMultiplier })
		end
		plain.multipliers = multipliers
		local eventPay = Jobs.payout(job, plain).total
		if boost > 0 then
			table.insert(multipliers, { label = "", factor = 2 })
		end
		local full = Jobs.payout(job, plain).total
		earn("deliveries", base)
		earn("chases, next minute", personalPay - base)
		earn("town events", eventPay - personalPay)
		earn("2x cash", full - eventPay)
		gainXP(if onTime then job.xp else job.xp // 2)
		streak = if onTime then streak + 1 else 0
		dayOnTime += if onTime then 1 else 0
		deliveries += 1
		daily += 1
		if raid then
			raids += 1
		end
		jobsDone[job.type] = (jobsDone[job.type] or 0) + 1
		goal("first", deliveries >= 1)
		if goalsDone == 1 and cash >= Stats.upgradeCost(ladder[1].id, 1) then
			goal("upgrade", true)
		end
		goal("three", deliveries >= 3)
		goal("raid", raids >= 1)
		goal("car", at > 1)
		if seasonToday < Season.DeliveriesPerDay then
			seasonToday += 1
			points(Season.Points.delivery, day)
		end
		local next = Rewards.Playtime[claimedPlay + 1]
		if next and clock - started >= next.minutes * 60 then
			claimedPlay += 1
			earn("play time", scale(next.cash))
			boost += (next.boost or 0) * 60
		end
		-- ranks and courier stars
		for _, track in Ranks.Tracks do
			local count = if track.id == "Garage" then at elseif track.id == "Raids" then raids else jobsDone[track.id] or 0
			local rank = Ranks.rank(track, count)
			for r = (ranksPaid[track.id] or 0) + 1, rank do
				earn("ranks", scale(Ranks.Cash[r]))
				boost += Ranks.Boost[r] * 60
			end
			ranksPaid[track.id] = rank
		end
		local due = math.max(0, xp - Progression.TopXP) // Ranks.StarXP
		boost += (due - stars) * Ranks.StarBoost * 60
		stars = due
		shop()
	end
	if couriers > 0 then -- what they earned today and while away, which one safe can hold
		earn("depot", math.floor(Depot.rate(couriers) * math.min(P.minutes, 60) + Depot.rate(couriers) * Depot.CapMinutes))
	end
	-- the day's quests, as far as this player gets
	local finished = 0
	for tier = 1, Rewards.DailyQuestCount do
		local options = {}
		for _, quest in Rewards.DailyQuests do
			if quest.tier == tier and level() >= quest.minLevel then
				table.insert(options, quest)
			end
		end
		if #options > 0 and rng:NextNumber() < P.goals and daily >= 8 then
			local quest = options[rng:NextInteger(1, #options)]
			finished += 1
			earn("quests", scale(quest.cash))
			gainXP(quest.xp)
			points(Season.Points.quest, day)
		end
	end
	if finished == Rewards.DailyQuestCount then
		stamps += 1
		points(Season.Points.shift, day)
		for _, m in Rewards.Shift do
			if m.stamps == stamps then
				boost += m.boost * 60
			end
		end
	end
	if day % 7 == 6 and (daily / P.playDays) * 7 * P.playDays >= Rewards.WeeklyQuests[1].goal * 0.8 then
		local quest = Rewards.WeeklyQuests[rng:NextInteger(1, #Rewards.WeeklyQuests)]
		earn("quests", scale(quest.cash))
		gainXP(quest.xp)
		points(Season.Points.weekly, day)
	end
	shop()
	seasonBest = math.max(seasonBest, seasonTier)
	for _, amount in income do
		dayCash += amount
	end
	perDay[playedDays] = { cash = dayCash, minutes = (clock - started) / 60, level = level(), car = at }
end

if solve then
	process.exit(0)
end
print(`{who}: {P.minutes} minutes a day on {math.floor(P.playDays * 7 + 0.5)} days a week`)
local last, longest, longestName = 0, 0, ""
for i = 2, at do
	local wait = reached[i] - last
	if wait > longest then
		longest, longestName = wait, ladder[i].name
	end
	print(string.format("  %-16s £%-8d %6.2f h   +%3.0f min", ladder[i].name, ladder[i].price, reached[i] / 3600, wait / 60))
	last = reached[i]
end
print(string.format("  Manhaven after %.1f h; %d couriers", (cityAt or 0) / 3600, couriers))
local total = 0
for _, amount in income do
	total += amount
end
local names = {}
for name in income do
	table.insert(names, name)
end
table.sort(names, function(a, b)
	return income[a] > income[b]
end)
print("  where the money comes from")
for _, name in names do
	print(string.format("    %-20s %5.1f%%", name, income[name] / total * 100))
end
print("  by day")
for _, d in { 1, 2, 3, 5, 7, 10, 14, 21, 30, 45, 60, 90, 120 } do
	local p = perDay[d]
	if p then
		print(string.format("    day %-3d  £%-7d  £%4.0f/min  level %-2d  car %d", d, p.cash, p.cash / p.minutes, p.level, p.car))
	end
end
print(string.format("  all cars: %.1f h, %d days, level %d, best season step %d", clock / 3600, totalDays, level(), seasonBest))

local passed, failed = 0, 0
local function check(name, ok, info)
	passed += if ok then 1 else 0
	failed += if ok then 0 else 1
	print(`  {if ok then "ok  " else "FAIL"} {name}  {if ok then "" else tostring(info or "")}`)
end
local T = Rewards.Pace
local function hours(car)
	return (reached[car] or math.huge) / 3600
end
if who == "regular" then
	check("first car in the first minutes", hours(2) * 60 >= T.FirstCar[1] and hours(2) * 60 <= T.FirstCar[2], hours(2) * 60)
	local early = 0
	for i = 2, at do
		early += if reached[i] <= 3600 then 1 else 0
	end
	check("several cars in the first hour", early >= T.FirstHour[1] and early <= T.FirstHour[2], early)
	check("no wait longer than a few evenings", longest / 3600 <= T.LongestWait, `{longest / 3600} h for {longestName}`)
	check("the whole showroom is a long game", clock / 3600 >= T.All[1] and clock / 3600 <= T.All[2], clock / 3600)
end
local gifts = 0
for _, name in { "calendar", "play time", "quests", "season", "season pass", "ranks", "level ups", "speedway", "depot" } do
	gifts += (income[name] or 0) / total
end
check("most of the money comes from driving", gifts <= T.Gifts + (if who == "casual" then 0.15 else 0), gifts)
check("2x cash is a treat, not the normal rate", (income["2x cash"] or 0) / total <= T.Boosted, (income["2x cash"] or 0) / total)
check("Manhaven is for later", cityAt and cityAt > 10 * 3600, cityAt)
print(`\n{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
