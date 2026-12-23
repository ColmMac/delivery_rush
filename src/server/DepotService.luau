--!strict
-- Hires couriers and pays out what they have earned.
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local DepotConfig = require(Shared.DepotConfig)
local Format = require(Shared.Format)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)

local DepotService = {}

function DepotService.push(player: Player)
	local data = DataService.get(player)
	if data then
		Network.send(player, "Depot", { couriers = data.depot.couriers, banked = data.depot.banked, stamp = workspace:GetServerTimeNow() })
	end
end

-- Credits the time since the last visit
function DepotService.addPlayer(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local depot = data.depot
	if depot.couriers > 0 and depot.seen > 0 then
		local away = math.clamp(os.time() - depot.seen, 0, DepotConfig.OfflineHours * 3600)
		local before = depot.banked
		depot.banked = DepotConfig.earn(depot.couriers, before, away / 60 * DepotConfig.OfflineShare)
		if depot.banked - before >= 50 then
			Network.send(player, "Notice", {
				title = "Your couriers kept working", body = `{Format.money(depot.banked)} is waiting at the depot`, tone = "good",
			})
		end
	end
	depot.seen = os.time()
	DepotService.push(player)
end

function DepotService.tick(player: Player, seconds: number)
	local data = DataService.get(player)
	if data and data.depot.couriers > 0 then
		data.depot.banked = DepotConfig.earn(data.depot.couriers, data.depot.banked, seconds / 60)
		data.depot.seen = os.time()
	end
end

function DepotService.hire(player: Player): (boolean, string?)
	local data = DataService.get(player)
	if not data then
		return false
	end
	local depot = data.depot
	if EconomyService.level(player) < DepotConfig.MinLevel then
		return false, `Reach level {DepotConfig.MinLevel} first`
	elseif depot.couriers >= DepotConfig.MaxCouriers then
		return false, "Your depot is full"
	end
	local cost = DepotConfig.cost(depot.couriers)
	if data.cash < cost then
		return false, "Not enough cash yet"
	end
	EconomyService.move(player, data, -cost, "Courier")
	depot.couriers += 1
	depot.seen = os.time()
	EconomyService.pushProfile(player)
	DepotService.push(player)
	return true
end

function DepotService.collect(player: Player): (boolean, string?)
	local data = DataService.get(player)
	local cash = if data then math.floor(data.depot.banked) else 0
	if not data or cash < 1 then
		return false, "Nothing to collect yet"
	end
	data.depot.banked -= cash
	EconomyService.grant(player, cash, 0, "Depot")
	DepotService.push(player)
	return true
end

function DepotService.start()
	Network.handle("HireCourier", 0.4, DepotService.hire)
	Network.handle("CollectDepot", 0.5, DepotService.collect)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, player in Players:GetPlayers() do
				DepotService.tick(player, 5)
			end
		end
	end)
end

return DepotService
