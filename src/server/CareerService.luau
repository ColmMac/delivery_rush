--!strict
-- Lifetime stats, badges, titles, car mastery, regular customers and cosmetics.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CareerConfig = require(Shared.CareerConfig)
local RoadNetwork = require(Shared.RoadNetwork)
local StyleConfig = require(Shared.StyleConfig)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local VehicleService = require(script.Parent.VehicleService)

local CareerService = {}

function CareerService.push(player: Player)
	local data = DataService.get(player)
	if data then
		Network.send(player, "Career", {
			stats = data.stats,
			badges = data.badges,
			title = data.title,
			mastery = data.mastery,
			regulars = data.regulars,
			cosmetics = data.cosmetics,
			style = data.style,
		})
	end
end

-- Clients draw glow, trail, horn and name tag from these, so everyone sees them
local function dress(player: Player)
	local data, vehicle = DataService.get(player), VehicleService.get(player)
	if not data or not vehicle then
		return
	end
	for _, slot in StyleConfig.Slots do
		vehicle.model:SetAttribute(slot, data.style[slot])
	end
	local badge = CareerConfig.BadgeById[data.title]
	vehicle.model:SetAttribute("Title", if badge then badge.name else (CareerConfig.rank(EconomyService.level(player))).name)
end

local function checkBadges(player: Player, data: DataService.SaveData, stat: string)
	for _, badge in CareerConfig.Badges do
		if badge.stat == stat then
			local tier = CareerConfig.steps(badge.goals, data.stats[stat] or 0)
			local had = data.badges[badge.id] or 0
			while had < tier do
				had += 1
				data.badges[badge.id] = had -- before paying, so it can only ever be paid once
				EconomyService.grant(player, CareerConfig.TierCash[had], CareerConfig.TierXP[had], "Badge")
				Network.send(player, "Badge", { id = badge.id, tier = had, cash = CareerConfig.TierCash[had] })
				Moments.fire("Badge", player, { id = badge.id, tier = had })
			end
		end
	end
end

function CareerService.add(player: Player, stat: string, amount: number)
	local data = DataService.get(player)
	if data and amount > 0 then
		data.stats[stat] = (data.stats[stat] or 0) + amount
		checkBadges(player, data, stat)
	end
end

local function atLeast(player: Player, stat: string, value: number)
	local data = DataService.get(player)
	if data and value > (data.stats[stat] or 0) then
		data.stats[stat] = value
		checkBadges(player, data, stat)
	end
end

-- Extra lines for a delivery receipt, as shares of the job's basic pay
function CareerService.extras(player: Player, vehicleId: string, pickup: string): { { label: string, share: number } }
	local data = DataService.get(player)
	local out = {}
	if data then
		local stars = CareerConfig.steps(CareerConfig.Mastery.Stars, data.mastery[vehicleId] or 0)
		if stars > 0 then
			table.insert(out, { label = `Car mastery {string.rep("★", stars)}`, share = stars * CareerConfig.Mastery.Pay })
		end
		local hearts = CareerConfig.steps(CareerConfig.Regulars.Hearts, data.regulars[pickup] or 0)
		if hearts > 0 then
			table.insert(out, { label = `Regular {string.rep("♥", hearts)}`, share = hearts * CareerConfig.Regulars.Pay })
		end
	end
	return out
end

local function delivered(player: Player, info: any)
	local data = DataService.get(player)
	if not data then
		return
	end
	local id, pickup = info.vehicle, info.job.pickup
	local before = CareerConfig.steps(CareerConfig.Mastery.Stars, data.mastery[id] or 0)
	data.mastery[id] = (data.mastery[id] or 0) + 1
	local after = CareerConfig.steps(CareerConfig.Mastery.Stars, data.mastery[id])
	if after > before then
		Network.send(
			player,
			"Notice",
			{
				title = `Car mastery {string.rep("★", after)}`,
				body = `+{math.floor(after * CareerConfig.Mastery.Pay * 100 + 0.5)}% pay in this car`,
				tone = "good",
				sound = "Streak",
			}
		)
	end
	local hearts = CareerConfig.steps(CareerConfig.Regulars.Hearts, data.regulars[pickup] or 0)
	data.regulars[pickup] = (data.regulars[pickup] or 0) + 1
	local now = CareerConfig.steps(CareerConfig.Regulars.Hearts, data.regulars[pickup])
	if now > hearts then
		local name = RoadNetwork.LocationById[pickup].name
		Network.send(
			player,
			"Notice",
			{
				title = `{name} {string.rep("♥", now)}`,
				body = `They ask for you by name: +{math.floor(now * CareerConfig.Regulars.Pay * 100 + 0.5)}% from here`,
				tone = "good",
				sound = "Streak",
			}
		)
		local known = 0
		for _, count in data.regulars do
			if (CareerConfig.steps(CareerConfig.Regulars.Hearts, count)) >= CareerConfig.Regulars.Known then
				known += 1
			end
		end
		atLeast(player, "regulars", known)
	end
	atLeast(player, "bestStreak", data.bestStreak)
	CareerService.push(player)
end

local function hasBadge(data: DataService.SaveData, id: string): boolean
	return (data.badges[id] or 0) >= 3
end

-- Put an item on (buying it first if needed); an empty id takes the slot off
function CareerService.setStyle(player: Player, slot: unknown, id: unknown): (boolean, string?)
	local data = DataService.get(player)
	if not data or type(slot) ~= "string" or type(id) ~= "string" or not table.find(StyleConfig.Slots, slot) then
		return false
	end
	if id ~= "" then
		local item = StyleConfig.ById[id]
		if not item or item.slot ~= slot then
			return false
		end
		if item.badge then
			if not hasBadge(data, item.badge) then
				return false, `Earn the gold {CareerConfig.BadgeById[item.badge].name} badge first`
			end
		elseif not data.cosmetics[id] then
			local price = item.price :: number
			if data.cash < price then
				return false, "Not enough cash yet"
			end
			EconomyService.move(player, data, -price, "Style", id)
			data.cosmetics[id] = true
			EconomyService.pushProfile(player)
			Moments.fire("BoughtStyle", player, { id = id, slot = slot })
		end
	end
	data.style[slot] = id
	dress(player)
	CareerService.push(player)
	return true
end

function CareerService.setTitle(player: Player, id: unknown): (boolean, string?)
	local data = DataService.get(player)
	if not data or type(id) ~= "string" or (id ~= "" and (data.badges[id] or 0) < 1) then
		return false, "Earn that badge first"
	end
	data.title = id
	dress(player)
	CareerService.push(player)
	return true
end

function CareerService.start()
	Moments.on("Stat", function(player, info)
		CareerService.add(player, info.stat, info.amount)
	end)
	Moments.on("Delivered", delivered)
	Moments.on("BoughtCar", function(player)
		CareerService.add(player, "cars", 1)
		CareerService.push(player)
	end)
	Moments.on("BoughtUpgrade", function(player)
		CareerService.add(player, "upgrades", 1)
		CareerService.push(player)
	end)
	Moments.on("Claimed", function(player, info)
		if info.kind == "Quest" then
			CareerService.add(player, "quests", 1)
			CareerService.push(player)
		end
	end)
	Moments.on("EventWon", CareerService.push)
	Moments.on("LevelUp", dress)
	Moments.on("Joined", function(player)
		-- badges earned before badges existed
		local data = DataService.get(player)
		if data then
			for stat in table.clone(data.stats) do
				checkBadges(player, data, stat)
			end
		end
	end)
	VehicleService.onSpawned(dress)
	Network.handle("SetStyle", 0.2, CareerService.setStyle)
	Network.handle("SetTitle", 0.2, CareerService.setTitle)
end

return CareerService
