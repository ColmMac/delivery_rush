--!strict
--[[
	Runs time trials at the speedway. The clock starts when the car crosses the line and every checkpoint is judged
	here from the car's position; the client only asks to start or stop. Reaching a checkpoint sooner than the car
	could possibly drive there ends the run.
]]
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local SpeedwayConfig = require(Shared.SpeedwayConfig)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local DeliveryService = require(script.Parent.DeliveryService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local VehicleService = require(script.Parent.VehicleService)

type Run = { vehicle: VehicleService.Vehicle, next: number, startedAt: number, passedAt: number, expires: number }

local SpeedwayService = {}
SpeedwayService.closed = false -- while there is a race on (RaceService)
local runs: { [Player]: Run } = {}
local quickest = math.huge -- lap on this server
local WARM_UP = 60 -- seconds to reach the start line
local TOO_FAST = 1.9 -- times top speed: nitro and upgrades stay well below this

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- This week's saved result; the medal starts afresh every week, the best time is kept
local function record(data: DataService.SaveData): { week: number, best: number, medal: number }
	local week = SpeedwayConfig.week()
	if data.speedway.week ~= week then
		data.speedway.week, data.speedway.medal = week, 0
	end
	return data.speedway
end

function SpeedwayService.push(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local run, saved = runs[player], record(data)
	local cash = {}
	for i, medal in SpeedwayConfig.Medals do
		cash[i] = EconomyService.scale(player, medal.cash)
	end
	Network.send(player, "Speedway", {
		active = run ~= nil,
		next = if run then run.next else 1,
		startedAt = if run then run.startedAt else 0,
		best = saved.best / 100,
		medal = saved.medal,
		cash = cash,
	})
end

local function stop(player: Player, reason: string?)
	if runs[player] then
		runs[player] = nil
		Analytics.trial(player, false)
		SpeedwayService.push(player)
		if reason then
			Analytics.setback(player, "Time trial failed")
			Network.send(player, "Notice", { title = "Time trial over", body = reason, tone = "warn" })
		end
	end
end

function SpeedwayService.cancel(player: Player)
	stop(player)
end

function SpeedwayService.toggle(player: Player): (boolean, string?)
	local data, vehicle = DataService.get(player), VehicleService.get(player)
	if not data then
		return false, "Your save is still loading"
	end
	if runs[player] then
		stop(player)
		return true
	end
	if SpeedwayService.closed then
		return false, "There is a race on"
	end
	if DeliveryService.isBusy(player) then
		return false, "Finish your delivery first"
	end
	if not vehicle or not vehicle.seat.Occupant then
		return false, "Press Reset to get back in your car"
	end
	local line, p = SpeedwayConfig.Gates[1], vehicle.chassis.Position
	if (Vector2.new(p.X, p.Z) - Vector2.new(line.x, line.z)).Magnitude > SpeedwayConfig.NearStart + 20 then
		return false, "Drive to the start line first"
	end
	runs[player] = { vehicle = vehicle, next = 1, startedAt = 0, passedAt = now(), expires = now() + WARM_UP }
	Analytics.trial(player, true)
	SpeedwayService.push(player)
	return true
end

-- The big screen over the pits shows the quickest lap since the server started, from time trials and races
function SpeedwayService.lapped(seconds: number)
	if seconds < quickest then
		quickest = seconds
		local city = Workspace:FindFirstChild("City")
		local label = city and city:FindFirstChild("LapRecord", true)
		if label and label:IsA("TextLabel") then
			label.Text = string.format("%d:%05.2f", seconds // 60, seconds % 60)
		end
	end
end

local function finish(player: Player, run: Run, seconds: number)
	runs[player] = nil
	Analytics.trial(player, false)
	SpeedwayService.lapped(seconds)
	local data = DataService.get(player)
	if not data then
		return
	end
	local saved = record(data)
	local medal = SpeedwayConfig.medalFor(seconds, run.vehicle.stats.topSpeed)
	local hundredths = math.max(1, math.floor(seconds * 100))
	local best = saved.best == 0 or hundredths < saved.best
	if best then
		saved.best = hundredths
	end
	-- each medal pays once a week; a better one pays for those below it too
	local cash, xp = 0, 0
	for i = saved.medal + 1, medal do
		cash += EconomyService.scale(player, SpeedwayConfig.Medals[i].cash)
		xp += SpeedwayConfig.Medals[i].xp
	end
	saved.medal = math.max(saved.medal, medal)
	if cash > 0 then
		EconomyService.grant(player, cash, xp)
	end
	Analytics.custom(player, "Lap", medal, `Car - {run.vehicle.stats.id}`)
	Network.send(player, "LapResult", { seconds = seconds, medal = medal, cash = cash, best = best })
	SpeedwayService.push(player)
end

-- True when the car could not have come this far since the last checkpoint
local function impossible(run: Run, t: number): boolean
	if run.next == 1 then
		return false
	end
	local a, b = SpeedwayConfig.Gates[run.next - 1], SpeedwayConfig.Gates[run.next]
	local gap = (Vector2.new(a.x, a.z) - Vector2.new(b.x, b.z)).Magnitude - SpeedwayConfig.Radius * 2
	return gap / (run.vehicle.stats.topSpeed * TOO_FAST) > t - run.passedAt
end

function SpeedwayService.step()
	for player, run in runs do
		local t, vehicle = now(), run.vehicle
		if VehicleService.get(player) ~= vehicle or not vehicle.seat.Occupant then
			stop(player, "You left your car")
		elseif DeliveryService.isBusy(player) then
			stop(player, "You took a delivery")
		elseif SpeedwayService.closed then
			stop(player, "There is a race on")
		elseif t > run.expires then
			stop(player, "Out of time. Have another go whenever you like")
		else
			local gate, p = SpeedwayConfig.Gates[run.next], vehicle.chassis.Position
			local x, z = p.X - gate.x, p.Z - gate.z
			local ahead = x * gate.dx + z * gate.dz
			-- the line itself is judged where the car crosses it, checkpoints more loosely
			local line = run.next == 1 or run.next == #SpeedwayConfig.Gates
			if x * x + z * z <= SpeedwayConfig.Radius ^ 2 and (not line or (ahead >= 0 and ahead < 24)) then
				if impossible(run, t) then
					stop(player, "Lost track of your car")
				elseif run.next == #SpeedwayConfig.Gates then
					finish(player, run, t - run.startedAt)
				else
					if run.next == 1 then
						run.startedAt = t
						run.expires = t + math.max(90, SpeedwayConfig.goal(1, vehicle.stats.topSpeed) * 2)
					end
					run.next += 1
					run.passedAt = t
					SpeedwayService.push(player)
				end
			end
		end
	end
end

function SpeedwayService.isRunning(player: Player): boolean
	return runs[player] ~= nil
end

function SpeedwayService.removePlayer(player: Player)
	runs[player] = nil
end

function SpeedwayService.start()
	assert(#SpeedwayConfig.Gates == SpeedwayConfig.Checkpoints + 2, "speedway gates")
	Network.handle("TimeTrial", 1, SpeedwayService.toggle)
	RunService.Heartbeat:Connect(SpeedwayService.step)
end

return SpeedwayService
