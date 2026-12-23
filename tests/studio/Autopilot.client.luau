--[[
	Drives real deliveries inside Roblox Studio, for testing. Not part of the game: default.project.json does not
	include it. Copy it into StarterPlayerScripts before pressing Play, then in the client command bar:

		workspace:SetAttribute("Auto", "deliver 1")   -- take and finish one job
		workspace:SetAttribute("Auto", "sprint 1")    -- run this week's City Sprint
		workspace:SetAttribute("Auto", "stop")

	It steers through Input.touch, the same path as the on-screen buttons, so the whole client is exercised.
	Results are kept in the StringValue Players.LocalPlayer.AutoLog.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Client = script.Parent:WaitForChild("Client")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DriveController = require(Client:WaitForChild("Drive"):WaitForChild("DriveController"))
local Input = require(Client.Drive:WaitForChild("Input"))
local Net = require(Client:WaitForChild("Net"))
local Navigator = require(Client:WaitForChild("World"):WaitForChild("Navigator"))
local PaceMeter = require(Client:WaitForChild("UI"):WaitForChild("PaceMeter"))
local Pace = require(Shared.Pace)
local DeliveryConfig = require(Shared.DeliveryConfig)
local Store = require(Client:WaitForChild("Store"))

local log = Instance.new("StringValue")
log.Name = "AutoLog"
log.Parent = player
local function say(text)
	log.Value ..= text .. "\n"
end

local touch = Input.touch
local function release()
	for field in touch do
		touch[field] = false
	end
end

-- One steering decision: aim at a point ahead on the route, in the left lane, and slow down for corners
local function steer(): number
	local ride, target = DriveController.ride, Navigator.target
	if not ride or not target then
		release()
		return math.huge
	end
	local route = Navigator.route
	local p, look = ride.chassis.Position, ride.chassis.CFrame.LookVector
	local speed = ride.chassis.AssemblyLinearVelocity:Dot(look)
	local ahead = math.clamp(speed * 0.55, 16, 45)
	local px, pz, dx, dz, corner, walked, found = target.x, target.z, 0, 0, math.huge, 0, false
	for i = 1, #route - 1 do
		local a, b = route[i], route[i + 1]
		local len = math.max(0.01, math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2))
		if not found and walked + len >= ahead then
			local t = (ahead - walked) / len
			px, pz = a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t
			dx, dz = (b.x - a.x) / len, (b.z - a.z) / len
			found = true
		end
		walked += len
		local c = route[i + 2]
		if c and corner == math.huge and math.abs((b.x - a.x) * (c.z - b.z) - (b.z - a.z) * (c.x - b.x)) > 1 then
			corner = walked
		end
	end
	if found then
		px, pz = px + dz * 10, pz - dx * 10
	end
	local toX, toZ = px - p.X, pz - p.Z
	local bearing = math.atan2(toX * -look.Z + toZ * look.X, toX * look.X + toZ * look.Z)
	local turn = bearing + ride.chassis.AssemblyAngularVelocity.Y * 0.28
	local left = math.sqrt((target.x - p.X) ^ 2 + (target.z - p.Z) ^ 2)
	local wanted = math.min(200, math.sqrt(30 ^ 2 + 2 * 45 * math.max(0, corner - 22)))
	local racing = target.middle == nil -- a sprint checkpoint is driven through, not stopped at
	if not racing and math.min(left, walked) < 150 then
		wanted = math.min(wanted, math.sqrt(2 * 45 * math.max(0, left - 6)))
	end
	if math.abs(bearing) > 0.7 then
		wanted = math.min(wanted, 16)
	end
	if not racing and left < 5 then
		wanted = 0
	end
	touch.right, touch.left = turn > 0.05, turn < -0.05
	touch.gas = speed < wanted - 2
	touch.brake = speed > wanted + 5 and speed > 1.5
	touch.nitro = corner > 260 and left > 260 and DriveController.nitro > 0.4 and speed > 40
	return left
end

local backing, turned = 0, 1 -- until when it reverses out of trouble, and which way the wheel goes
local stops = 0 -- times it had to back up
local running = 0
local function run(timeout: number, finished: () -> boolean, each: (number) -> ()): boolean
	running += 1
	local mine, start = running, os.clock()
	while mine == running and os.clock() - start < timeout do
		if finished() then
			release()
			return true
		end
		local left = steer()
		each(left)
		if os.clock() < backing then
			touch.gas, touch.brake, touch.nitro = false, true, false
			touch.left, touch.right = turned > 0, turned < 0
		elseif DriveController.stuckFor > 0.8 then
			turned = if touch.right then 1 else -1
			backing = os.clock() + 1.6
			stops += 1
		end
		if DriveController.stuckFor > 3 then
			say("  stuck, reset")
			Net.call("ResetVehicle")
			task.wait(1)
		end
		RunService.Heartbeat:Wait()
	end
	release()
	return false
end

local perfect = 0
local receipt = nil
Store.on("PerfectStop", function()
	perfect += 1
end)
Store.on("Completed", function(value)
	receipt = value
end)

local function deliver()
	local offers = Store.get("Offers")
	local job = offers and offers.jobs[1]
	if not job then
		return say("no offers")
	end
	local ok, message = Net.call("AcceptJob", job.id)
	if not ok then
		return say("refused: " .. tostring(message))
	end
	say(`{job.type} {job.modifier or ""} fee {job.payment} limit {math.floor(job.timeLimit)}s distance {math.floor(job.distance)}`)
	perfect, receipt, stops = 0, nil, 0
	local last, biggest, samples, trace, nextTrace, closest = nil, 0, 0, {}, 0, math.huge
	local began, shown = os.clock(), nil
	local done = run(300, function()
		return receipt ~= nil
	end, function(left)
		closest = math.min(closest, left)
		local d = Store.get("Delivery")
		if d and d.deadline then
			local share = PaceMeter.share
			shown = shown or os.clock()
			if last and os.clock() - shown > 0.5 then
				biggest = math.max(biggest, math.abs(share - last))
			end
			last = share
			samples += 1
			if os.clock() > nextTrace then
				nextTrace = os.clock() + 2
				table.insert(trace, string.format("%.2f", share))
			end
		end
	end)
	if not done or not receipt then
		return say("NOT FINISHED after " .. math.floor(os.clock() - began) .. "s")
	end
	local payout = receipt.payout
	local most = DeliveryConfig.Types[job.type].tip or DeliveryConfig.PaceBonus
	say(
		string.format(
			"  done in %.0fs, on time %s, total %d, perfect stops %d, backed up %d",
			os.clock() - began,
			tostring(payout.onTime),
			payout.total,
			perfect,
			stops
		)
	)
	say(string.format("  meter: %d samples, biggest step %.3f, trace %s", samples, biggest, table.concat(trace, " ")))
	local actual = receipt.timeLeft / job.timeLimit
	say(
		string.format(
			"  last shown share %.3f (+%d), real share %.3f (+%d)",
			last or 0,
			job.payment * Pace.bonus(last or 0, most),
			actual,
			job.payment * Pace.bonus(actual, most)
		)
	)
	for _, line in payout.lines or {} do
		say(`    {line.label}: {line.amount}`)
	end
end

local function sprint()
	local ok, message = Net.call("Sprint", "start")
	say(`sprint start: {ok} {message or ""}`)
	local began, top = os.clock(), 0
	local done = run(400, function()
		local s = Store.get("Sprint")
		return os.clock() - began > 2 and not (s and s.active)
	end, function()
		top = math.max(top, DriveController.telemetry.forwardSpeed)
	end)
	say(string.format("  sprint finished %s after %.1fs, top speed %.0f", tostring(done), os.clock() - began, top))
end

Workspace:GetAttributeChangedSignal("Auto"):Connect(function()
	local text = Workspace:GetAttribute("Auto")
	if type(text) ~= "string" then
		return
	end
	Workspace:SetAttribute("Auto", nil)
	local command, count = text:match("^(%a+)%s*(%d*)$")
	running += 1
	if command == "deliver" then
		for _ = 1, tonumber(count) or 1 do
			deliver()
			task.wait(1)
		end
	elseif command == "sprint" then
		sprint()
	end
	release()
	say("idle")
end)

say("ready")

-- Two-player test: how smoothly do the cars move on this screen? Your own car is the yardstick for the other one.
local function gauge()
	return { moving = 0, frozen = 0, jumps = 0, worst = 0, off = 0, held = 0, longest = 0 }
end
local watching: RBXScriptConnection? = nil
local mine, theirs, walker = gauge(), gauge(), gauge()
local frames, began, stalls = 0, 0, {} -- a stall on either screen explains a freeze on the other
Workspace:GetAttributeChangedSignal("Watch"):Connect(function()
	local reporter = ReplicatedStorage:FindFirstChild("AutoReport")
	if Workspace:GetAttribute("Watch") then
		local last = {}
		began = os.clock()
		watching = RunService.PreRender:Connect(function(dt)
			frames += 1
			if dt > 0.1 then
				table.insert(stalls, string.format("%.1fs stalled %.0f ms", os.clock() - began, dt * 1000))
			end
			local bodies = Workspace.Vehicles:GetChildren()
			for _, other in Players:GetPlayers() do
				if other ~= player and other.Character then
					table.insert(bodies, other.Character)
				end
			end
			for _, model in bodies do
				local chassis = model:FindFirstChild("Chassis") or model:FindFirstChild("HumanoidRootPart")
				if not chassis then
					continue
				end
				local walking = chassis.Name == "HumanoidRootPart"
				if walking and model.Humanoid.SeatPart then
					continue
				end
				local g = if walking then walker elseif model:GetAttribute("Owner") == player.UserId then mine else theirs
				local p, speed = chassis.Position, chassis.AssemblyLinearVelocity.Magnitude
				if last[model] and speed > (if walking then 10 else 15) then
					local step, expected = (p - last[model]).Magnitude, speed * dt
					local ratio = step / expected
					g.moving += 1
					g.frozen += if ratio < 0.1 then 1 else 0
					g.jumps += if ratio > 2.5 then 1 else 0
					g.worst = math.max(g.worst, step - expected)
					g.off += math.abs(step - expected)
					g.held = if ratio < 0.1 then g.held + dt else 0
					g.longest = math.max(g.longest, g.held)
					if step - expected > 4 then
						table.insert(stalls, string.format("%.1fs car jumped %.0f studs", os.clock() - began, step - expected))
					end
				end
				last[model] = p
			end
		end)
	elseif watching then
		watching:Disconnect()
		reporter:FireServer(string.format("%.0f fps; %s", frames / (os.clock() - began), table.concat(stalls, ", ")))
		for name, g in { ["own car"] = mine, ["other car"] = theirs, ["other player walking"] = walker } do
			reporter:FireServer(
				string.format(
					"%s: %d moving frames, %d frozen (longest %.0f ms), %d jumps, average error %.2f studs, worst jump %.1f studs",
					name,
					g.moving,
					g.frozen,
					g.longest * 1000,
					g.jumps,
					g.off / math.max(1, g.moving),
					g.worst
				)
			)
		end
		reporter.OnClientEvent:Connect(function(order)
			if order == "leave" then
				game:GetService("StudioTestService"):LeaveTest()
			end
		end)
	end
end)

-- the walk that the driving is compared with: Roblox's own replication, with none of this game's code
Workspace:GetAttributeChangedSignal("Walk"):Connect(function()
	while Workspace:GetAttribute("Walk") do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local a = os.clock() * 0.8
			humanoid:Move(Vector3.new(math.cos(a), 0, math.sin(a)))
		end
		RunService.PreSimulation:Wait()
	end
end)
