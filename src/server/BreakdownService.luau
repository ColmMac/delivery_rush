--!strict
--[[
	Stranded drivers. On some deliveries somebody has broken down beside the way to the customer. Stopping to help is up
	to the player: it opens a short repair on their screen (UI/Repair) while the delivery clock waits, and pays cash.

	The repair itself happens on the client, so what it says is not trusted: the server decides who has a breakdown, checks
	that the player is there, times the repair itself, and pays each one once.
]]
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local EventConfig = require(Shared.EventConfig)
local Format = require(Shared.Format)
local RoadNetwork = require(Shared.RoadNetwork)
local Config = EventConfig.Breakdown

local Analytics = require(script.Parent.Analytics)
local EconomyService = require(script.Parent.EconomyService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)
local VehicleService = require(script.Parent.VehicleService)

type Breakdown = {
	x: number,
	z: number,
	heading: number,
	seed: number, -- which car it is
	cash: number,
	startedAt: number?, -- when the player began to help
	near: boolean, -- the player has been right beside it
	how: string, -- how it ended, for the charts
	paused: (number?) -> (), -- told when the clock should wait, and nil when it should go on
}

local BreakdownService = {}
local waiting: { [Player]: Breakdown } = {}
local rng = Random.new()

local KERB = 5 -- studs beyond the edge of the road, so that it is clear of the traffic
local CLOSE = { 220, 420 } -- studs ahead when one is asked for with a test command
local ROOM = Vector3.new(9, 6, 19)

local function push(player: Player)
	local b = waiting[player]
	Network.send(
		player,
		"Breakdown",
		if b then { x = b.x, z = b.z, heading = b.heading, seed = b.seed, cash = b.cash, helping = b.startedAt ~= nil } else false
	)
end

-- Lamp posts, trees and parked cars are no place to pull over
local function free(x: number, z: number, heading: number): boolean
	local city = workspace:FindFirstChild("City")
	if not city then
		return true
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { city }
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(x, 5, z) * CFrame.Angles(0, heading, 0), ROOM, params) do
		if part.Size.Y > 0.6 then
			return false
		end
	end
	return true
end

-- A place on the left of the road, somewhere in the middle of the trip
local function findSpot(route: { RoadNetwork.Point }, length: number, close: boolean): (number?, number?, number?)
	for _ = 1, 24 do
		local wanted, walked = if close then rng:NextNumber(CLOSE[1], CLOSE[2]) else length * rng:NextNumber(0.35, 0.7), 0
		for i = 1, #route - 1 do
			local a, b = route[i], route[i + 1]
			local dx, dz = b.x - a.x, b.z - a.z
			local len = math.sqrt(dx * dx + dz * dz)
			if walked + len >= wanted then
				if len > 90 then -- a straight piece, away from its junctions
					local t = math.clamp(wanted - walked, 40, len - 40)
					local hx, hz = dx / len, dz / len
					local cx, cz = a.x + hx * t, a.z + hz * t
					local out = RoadNetwork.snap(cx, cz).half + KERB
					local x, z, heading = cx + hz * out, cz - hx * out, math.atan2(-hx, -hz)
					if free(x, z, heading) then
						return x, z, heading
					end
				end
				break
			end
			walked += len
		end
	end
	return nil
end

-- For a trip that has just begun; false if there is no room for one. `paused` is called when the delivery clock should
-- stop and go on. `near`: for test commands, just ahead of here instead of somewhere on the trip.
function BreakdownService.begin(player: Player, fromId: string, toId: string, paused: (number?) -> (), near: Vector3?): boolean
	local from, to = RoadNetwork.LocationById[fromId], RoadNetwork.LocationById[toId]
	local route, length = RoadNetwork.route(if near then near.X else from.x, if near then near.Z else from.z, to.x, to.z)
	if length < Config.MinRoute then
		return false
	end
	local x, z, heading = findSpot(route, length, near ~= nil)
	if not x or not z or not heading then
		return false
	end
	waiting[player] = {
		x = x,
		z = z,
		heading = heading,
		seed = rng:NextInteger(1, 9999),
		cash = EconomyService.scale(player, Config.Cash),
		startedAt = nil,
		near = false,
		how = "Drove past",
		paused = paused,
	}
	Moments.begin(player, "Breakdown")
	Analytics.breakdown(player, "Breakdown on the way")
	push(player)
	return true
end

-- Gone: helped, driven past or the delivery is over
function BreakdownService.stop(player: Player)
	local b = waiting[player]
	if b then
		waiting[player] = nil
		if b.startedAt then
			b.paused(nil)
		end
		Moments.finish(player, "Breakdown")
		push(player)
		if b.how ~= "Fixed" then
			Analytics.custom(player, "Breakdown", 0, `How - {b.how}`)
		end
	end
end

function BreakdownService.isHelping(player: Player): boolean
	local b = waiting[player]
	return b ~= nil and b.startedAt ~= nil
end

local function beside(player: Player, b: Breakdown): boolean
	local vehicle = VehicleService.get(player)
	local p = if vehicle then vehicle.chassis.Position else nil
	return p ~= nil and (Vector2.new(p.X, p.Z) - Vector2.new(b.x, b.z)).Magnitude <= Config.Reach
end

function BreakdownService.help(player: Player): (boolean, string?)
	local b = waiting[player]
	if not b then
		return false, "They have already gone"
	elseif not beside(player, b) then
		return false, "Pull over next to them"
	end
	if not b.startedAt then
		local now = workspace:GetServerTimeNow()
		b.startedAt = now
		b.how = "Gave up"
		b.paused(now)
		push(player)
		Analytics.breakdown(player, "Began the repair")
	end
	return true
end

-- `fixed` false: the player gave up, and can still try again while they are here
function BreakdownService.done(player: Player, fixed: unknown): (boolean, string?)
	local b = waiting[player]
	if not b or not b.startedAt then
		return false
	end
	local took = workspace:GetServerTimeNow() - b.startedAt
	if fixed ~= true then
		b.startedAt = nil
		b.paused(nil)
		push(player)
		Analytics.setback(player, "Gave up a repair")
		return true
	elseif took < Config.Least then
		return false, "That was a bit too quick"
	elseif not beside(player, b) then
		return false, "Pull over next to them"
	end
	local quick = took <= Config.Quick
	local cash = b.cash + (if quick then EconomyService.scale(player, Config.QuickCash) else 0)
	b.how = "Fixed"
	BreakdownService.stop(player) -- before paying: once only
	EconomyService.grant(player, cash, Config.XP)
	Analytics.breakdown(player, "All fixed")
	Analytics.custom(player, "Breakdown", math.floor(took), if quick then "How - Fixed quickly" else "How - Fixed")
	Network.send(player, "Notice", {
		icon = "wrench",
		title = if quick then "Quick work! All fixed" else "All fixed!",
		body = `They gave you {Format.money(cash)} for your help`,
		tone = "good",
		sound = "Purchase",
	})
	return true
end

function BreakdownService.removePlayer(player: Player)
	waiting[player] = nil
end

-- Notes when somebody comes right up to theirs
function BreakdownService.step()
	for player, b in waiting do
		local vehicle = if b.near then nil else VehicleService.get(player)
		local p = if vehicle then vehicle.chassis.Position else nil
		if p and (Vector2.new(p.X, p.Z) - Vector2.new(b.x, b.z)).Magnitude <= Config.Near then
			b.near = true
			Analytics.breakdown(player, "Drove up to it")
		end
	end
end

function BreakdownService.start()
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			BreakdownService.step()
		end
	end)
	Network.handle("HelpBreakdown", 0.3, BreakdownService.help)
	Network.handle("BreakdownDone", 0.3, BreakdownService.done)
end

return BreakdownService
