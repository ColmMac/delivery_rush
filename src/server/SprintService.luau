--!strict
--[[
	Runs the weekly City Sprint. The clock starts when the car crosses the start line and every
	checkpoint is judged here from the car's position; the client only asks to start or stop.
]]
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SprintConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").SprintConfig)

local DataService = require(script.Parent.DataService)
local DeliveryService = require(script.Parent.DeliveryService)
local EconomyService = require(script.Parent.EconomyService)
local Network = require(script.Parent.Network)
local QuestService = require(script.Parent.QuestService)
local VehicleService = require(script.Parent.VehicleService)

type Run = { week: number, vehicle: VehicleService.Vehicle, next: number, startedAt: number, expires: number }

local SprintService = {}
local runs: { [Player]: Run } = {}
local WARM_UP = 180 -- seconds to reach the start line

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- This week's saved result, cleared when the route changes
local function record(data: DataService.SaveData): { week: number, best: number, medal: number }
	local week = SprintConfig.week()
	if data.sprint.week ~= week then
		data.sprint = { week = week, best = 0, medal = 0 }
	end
	return data.sprint
end

function SprintService.push(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local run, saved = runs[player], record(data)
	local cash = {}
	for i, medal in SprintConfig.Medals do
		cash[i] = QuestService.scale(player, medal.cash)
	end
	Network.send(player, "Sprint", {
		active = run ~= nil,
		week = if run then run.week else saved.week,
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
		SprintService.push(player)
		if reason then
			Network.send(player, "Notice", { title = "Sprint over", body = reason, tone = "warn" })
		end
	end
end

function SprintService.toggle(player: Player): (boolean, string?)
	local data, vehicle = DataService.get(player), VehicleService.get(player)
	if not data then
		return false, "Your save is still loading"
	end
	if runs[player] then
		stop(player)
		return true
	end
	if EconomyService.level(player) < SprintConfig.MinLevel then
		return false, `City Sprint opens at level {SprintConfig.MinLevel}`
	end
	if DeliveryService.isBusy(player) then
		return false, "Finish your delivery first"
	end
	if not vehicle or not vehicle.seat.Occupant then
		return false, "Get in your car first"
	end
	runs[player] = { week = SprintConfig.week(), vehicle = vehicle, next = 1, startedAt = 0, expires = now() + WARM_UP }
	SprintService.push(player)
	return true
end

local function finish(player: Player, run: Run, seconds: number)
	runs[player] = nil
	local data = DataService.get(player)
	if not data then
		return
	end
	local saved = record(data)
	if saved.week ~= run.week then
		SprintService.push(player) -- the route changed while driving
		return
	end
	local medal = SprintConfig.medalFor(run.week, seconds, run.vehicle.stats.topSpeed)
	local hundredths = math.max(1, math.floor(seconds * 100))
	local best = saved.best == 0 or hundredths < saved.best
	if best then
		saved.best = hundredths
	end
	-- each medal pays once a week; a better one pays for those below it too
	local cash, xp = 0, 0
	for i = saved.medal + 1, medal do
		cash += QuestService.scale(player, SprintConfig.Medals[i].cash)
		xp += SprintConfig.Medals[i].xp
	end
	saved.medal = math.max(saved.medal, medal)
	if cash > 0 then
		EconomyService.grant(player, cash, xp)
	end
	Network.send(player, "SprintResult", { seconds = seconds, medal = medal, cash = cash, best = best })
	SprintService.push(player)
end

function SprintService.step()
	for player, run in runs do
		local t, vehicle = now(), run.vehicle
		local fair = VehicleService.movedFairly(player)
		if VehicleService.get(player) ~= vehicle or not vehicle.seat.Occupant then
			stop(player, "You left your car")
		elseif DeliveryService.isBusy(player) then
			stop(player, "You took a delivery")
		elseif t > run.expires then
			stop(player, "Out of time. Try again whenever you like")
		elseif not fair then
			if run.startedAt > 0 then
				stop(player, "Lost track of your car")
			end
		else
			local points = SprintConfig.course(run.week).points
			local goal, p = points[run.next], vehicle.chassis.Position
			if (Vector2.new(p.X, p.Z) - Vector2.new(goal.x, goal.z)).Magnitude <= SprintConfig.Radius then
				if run.next == #points then
					finish(player, run, t - run.startedAt)
					continue
				elseif run.next == 1 then
					run.startedAt = t
					run.expires = t + SprintConfig.goal(run.week, 1, vehicle.stats.topSpeed) * 2
				end
				run.next += 1
				SprintService.push(player)
			end
		end
	end
end

function SprintService.removePlayer(player: Player)
	runs[player] = nil
end

function SprintService.start()
	Network.handle("Sprint", 1, SprintService.toggle)
	RunService.Heartbeat:Connect(SprintService.step)
end

return SprintService
