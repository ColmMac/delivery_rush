--!strict
-- Pays once for each landmark a player drives past. Position is judged on the server.
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)
local SightConfig = require(Shared.SightConfig)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MilestoneService = require(script.Parent.MilestoneService)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local VehicleService = require(script.Parent.VehicleService)

local SightService = {}

function SightService.push(player: Player)
	local data = DataService.get(player)
	if data then
		Network.send(player, "Sights", data.sights)
	end
end

function SightService.check(player: Player)
	local data, vehicle = DataService.get(player), VehicleService.get(player)
	if not data or not vehicle or not vehicle.seat.Occupant or not VehicleService.movedFairly(player) then
		return
	end
	local p = vehicle.chassis.Position
	for _, sight in SightConfig.List do
		if not data.sights[sight.id] and (Vector2.new(p.X, p.Z) - Vector2.new(sight.x, sight.z)).Magnitude <= sight.radius then
			data.sights[sight.id] = true
			local cash, found = QuestService.scale(player, SightConfig.Cash), 0
			for _ in data.sights do
				found += 1
			end
			EconomyService.grant(player, cash, SightConfig.XP)
			QuestService.progress(player, "sights", 1)
			MilestoneService.check(player)
			Network.send(player, "Notice", {
				title = `{sight.icon} Found: {sight.name}`,
				body = `{found} of {#SightConfig.List} sights  ·  +{Format.money(cash)}`,
				tone = "good",
			})
			SightService.push(player)
			return -- one at a time, so notices do not pile up
		end
	end
end

function SightService.start()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				SightService.check(player)
			end
		end
	end)
end

return SightService
