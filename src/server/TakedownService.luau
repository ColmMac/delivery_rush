--!strict
--[[
	Nitro takedowns: a car that is hit by a fully charged nitro blows up (TakedownConfig). One request for every kind of
	car, sent by the player who did it (Drive/Takedown):

	Raider   out of the chase, whoever it was after: helping somebody out is allowed
	Racer    somebody else in the same race, one of ours or a player: thrown into the air, and has to pick up speed again
	Traffic  only exists on the player's own computer, so there is nothing to check but that they are driving

	The nitro itself is the client's, so what is checked here is what can be: how fast the car is, that the other one is
	about there, and that there has been time to charge. Then everybody hears of it, to see the bang.
]]
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").TakedownConfig)

local Analytics = require(script.Parent.Analytics)
local EconomyService = require(script.Parent.EconomyService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local RaceService = require(script.Parent.RaceService)
local RaidService = require(script.Parent.RaidService)
local VehicleService = require(script.Parent.VehicleService)

local TakedownService = {}
local lastAt: { [Player]: number } = {}
local paidAt: { [Player]: number } = {} -- for traffic

-- `id`: which raider, or which car on the grid. `owner`: the UserId of the player a raider is after.
function TakedownService.land(player: Player, kind: unknown, id: unknown, owner: unknown): (boolean, string?)
	local vehicle, now = VehicleService.get(player), Workspace:GetServerTimeNow()
	if not vehicle or vehicle.chassis.Anchored or now - (lastAt[player] or 0) < Config.Wait then
		return false
	end
	local at, v = vehicle.chassis.Position, vehicle.chassis.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	if speed < Config.Slowest then
		return false
	end
	local reach = Config.Slack + speed * Config.SlackTime
	local where: Vector3?, victim: Player? = nil, nil
	local cash, xp = 0, 0
	if kind == "Raider" and type(id) == "number" and type(owner) == "number" then
		local target = Players:GetPlayerByUserId(owner)
		if target then
			where = RaidService.takeDown(target, id, at, reach)
			victim = if target ~= player then target else nil -- of the raider, not of the bang
		end
		cash, xp = EconomyService.scale(player, Config.Raider.cash), Config.Raider.xp
	elseif kind == "Racer" and type(id) == "number" then
		where, victim = RaceService.takeDown(player, id, reach)
	elseif kind == "Traffic" and not Moments.racing(player) then
		where = at
		if now - (paidAt[player] or -math.huge) > Config.Traffic.Pays then
			paidAt[player] = now
			cash, xp = EconomyService.scale(player, Config.Traffic.cash), Config.Traffic.xp
		end
	end
	if not where then
		return false
	end
	lastAt[player] = now
	if cash > 0 then
		EconomyService.grant(player, cash, xp)
	end
	Analytics.custom(player, "Takedown", 1, `Target - {kind}`)
	if kind == "Racer" then
		Analytics.did(player, "Blew up a rival")
		if victim then
			Analytics.setback(victim, "Blown up in a race")
		end
	end
	local told = {
		kind = kind,
		id = id,
		owner = owner,
		x = where.X,
		z = where.Z,
		by = player.UserId,
		name = player.DisplayName,
		victim = if victim then victim.UserId else nil,
		cash = cash,
	}
	-- traffic is the player's own: nobody else has that car
	for _, other in if kind == "Traffic" then { player } else Players:GetPlayers() do
		Network.send(other, "Takedown", told)
	end
	return true
end

function TakedownService.removePlayer(player: Player)
	lastAt[player], paidAt[player] = nil, nil
end

function TakedownService.start()
	Network.handle("Takedown", 0.3, TakedownService.land)
end

return TakedownService
