--!strict
--[[
	The server's half of film mode (Studio only, see client/Film): puts the car at the start of the route with a parcel on
	its roof, and sends two raiders after it when the song starts. DevTools calls this.
]]
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local FilmConfig = require(Shared.FilmConfig)
local MapConfig = require(Shared.MapConfig)

local DeliveryService = require(script.Parent.DeliveryService)
local EventService = require(script.Parent.EventService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local RaidService = require(script.Parent.RaidService)
local VehicleService = require(script.Parent.VehicleService)

local FilmService = {}
local takes: { [Player]: number } = {} -- when each take started, which tells an old one from a new one

-- Is a car here about to drift round a corner of the route, or still coming out of one? The raiders drop back for that
local function swinging(x: number, z: number): boolean
	for _, corner in FilmConfig.Route do
		if corner.drift and (corner.x - x) ^ 2 + (corner.z - z) ^ 2 < 110 ^ 2 then
			return true
		end
	end
	return false
end

local function finish(player: Player): boolean
	if not takes[player] then
		return false
	end
	takes[player] = nil
	EventService.held = next(takes) ~= nil
	RaidService.stop(player)
	DeliveryService.cancel(player)
	Network.send(player, "Film", {})
	return true
end

-- The car is still rolling when the autopilot lets go of it, so it is put on the nearest road, standing still
function FilmService.stop(player: Player)
	if not finish(player) then
		return
	end
	local vehicle = VehicleService.get(player)
	-- not a car that is being put somewhere already, nor one that nobody is in
	if vehicle and vehicle.seat.Occupant and not vehicle.chassis.Anchored and not Moments.racing(player) then
		task.spawn(VehicleService.reset, player)
	end
end

function FilmService.start(player: Player): boolean
	if not RunService:IsStudio() then
		return false
	end
	finish(player)
	local vehicle = VehicleService.get(player)
	if not vehicle or not vehicle.seat.Occupant or Moments.racing(player) or MapConfig.at(vehicle.chassis.Position.X) ~= MapConfig.Home then
		return false
	end
	EventService.held = true -- no rain or saucers in the middle of a take
	EventService.finish()
	local from, to = FilmConfig.Route[1], FilmConfig.Route[2]
	pcall(function()
		player:RequestStreamAroundAsync(Vector3.new(from.x, 4, from.z), 5)
	end)
	local at = Vector3.new(from.x, 0, from.z)
	VehicleService.spots[player] = function()
		return CFrame.lookAt(at, Vector3.new(to.x, 0, to.z))
	end
	local ok = VehicleService.reset(player)
	VehicleService.spots[player] = nil
	if not ok then
		EventService.held = next(takes) ~= nil
		return false
	end
	RaidService.stop(player)
	DeliveryService.test(player, "Standard", false) -- a real parcel on the roof
	local now = Workspace:GetServerTimeNow()
	takes[player] = now
	Network.send(player, "Film", { goesAt = now + FilmConfig.Countdown })
	task.delay(FilmConfig.Countdown, function()
		if takes[player] ~= now then
			return
		end
		local way = (at - Vector3.new(to.x, 0, to.z)).Unit
		local starts = {}
		for i, behind in FilmConfig.RaidersBehind do
			starts[i] = at + way * behind
		end
		RaidService.film(player, starts, swinging, function()
			FilmService.stop(player)
		end)
	end)
	return true
end

function FilmService.removePlayer(player: Player)
	takes[player] = nil
	EventService.held = next(takes) ~= nil
end

return FilmService
