--[[
	Two-player check for Roblox Studio. Not part of the game; needs Autopilot.client.luau in the place as well.
	Copy it into ServerScriptService, then run this from a plugin or the edit command bar:

		print(game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "two players"))

	Both players drive a delivery while each measures how the other's car looks, then one leaves.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")
local Workspace = game:GetService("Workspace")

if StudioTestService:GetTestArgs() ~= "two players" then
	return
end
local report = Instance.new("RemoteEvent")
report.Name = "AutoReport"
report.Parent = ReplicatedStorage

local results = {}
report.OnServerEvent:Connect(function(player, text)
	table.insert(results, `{player.Name}: {text}`)
end)

local function waitFor(seconds: number, test: () -> any): boolean
	local start = os.clock()
	while os.clock() - start < seconds do
		if test() then
			return true
		end
		task.wait(0.2)
	end
	return false
end

local VehicleService = require(ServerScriptService:WaitForChild("Server"):WaitForChild("VehicleService"))
local function cars(): number
	return #Workspace.Vehicles:GetChildren()
end

local joined = waitFor(60, function()
	return #Players:GetPlayers() == 2 and cars() == 2
end)
table.insert(results, `both joined with a car: {joined}`)
task.wait(8) -- loading screens
local list = Players:GetPlayers()
local apart = (VehicleService.get(list[1]).chassis.Position - VehicleService.get(list[2]).chassis.Position).Magnitude
table.insert(results, string.format("parked %.0f studs apart", apart))
Workspace:SetAttribute("Watch", true)
Workspace:SetAttribute("Walk", true)
task.wait(10)
Workspace:SetAttribute("Walk", false)
for _, player in list do
	table.insert(results, `{player.Name} seated: {VehicleService.seat(player)}`)
end
task.wait(1)
Workspace:SetAttribute("Auto", "deliver 1")
task.wait(35)
Workspace:SetAttribute("Watch", false)
task.wait(2)
for _, player in list do
	local stats = player:FindFirstChild("leaderstats")
	local values = {}
	for _, value in if stats then stats:GetChildren() else {} do
		table.insert(values, `{value.Name} {value.Value}`)
	end
	table.insert(results, `{player.Name} leaderstats: {table.concat(values, ", ")}`)
end
report:FireClient(list[2], "leave")
local gone = waitFor(15, function()
	return #Players:GetPlayers() == 1
end)
task.wait(1)
table.insert(results, `one left: {gone}, cars now {cars()}`)
StudioTestService:EndTest(table.concat(results, "\n"))
