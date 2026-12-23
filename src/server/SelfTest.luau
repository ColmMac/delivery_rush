--!strict
-- Server half of the Studio self-test; see src/client/SelfTest.luau. Reads only, except one throwaway store key.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleConfig = require(Shared.VehicleConfig)
local DataService = require(script.Parent.DataService)
local VehicleService = require(script.Parent.VehicleService)

local SelfTest = {}

function SelfTest.run(): number
	local passed, failed = 0, 0
	local function report(name: string, ok: boolean, detail: string?)
		local suffix = if detail then `  ({detail})` else ""
		if ok then
			passed += 1
			print(`[Check] ok    {name}{suffix}`)
		else
			failed += 1
			warn(`[Check] FAIL  {name}{suffix}`)
		end
	end
	print("[Check] ---- server ----")
	local assets = ReplicatedStorage:WaitForChild("Assets")
	local missing, tilted = {}, {}
	for _, stats in VehicleConfig.List do
		local model = assets.Vehicles:FindFirstChild(stats.id) :: Model?
		if not model then
			table.insert(missing, stats.id)
		elseif model:GetPivot().Position.Magnitude > 0.1 then
			table.insert(tilted, stats.id)
		end
	end
	report("every vehicle model is present", #missing == 0, if #missing > 0 then table.concat(missing, ", ") else nil)
	report("vehicle pivots are at ground level", #tilted == 0, if #tilted > 0 then table.concat(tilted, ", ") else nil)
	local off = {}
	for _, prop in assets.Props:GetChildren() do
		if prop:IsA("Model") and prop:GetPivot().Position.Magnitude > 0.1 then
			table.insert(off, prop.Name)
		end
	end
	report("prop pivots are at ground level", #off == 0, if #off > 0 then `{#off}, such as {off[1]}` else nil)
	local parts = 0
	for _, item in Workspace.City:GetDescendants() do
		if item:IsA("BasePart") then
			parts += 1
		end
	end
	report("the town is complete", parts > 15000, `{parts} parts`)

	for _, player in Players:GetPlayers() do
		local vehicle = VehicleService.get(player)
		report(`{player.Name} has a loaded save and a car`, DataService.get(player) ~= nil and vehicle ~= nil)
		if vehicle then
			report("the car is held by its driver", vehicle.chassis.Anchored or vehicle.chassis:GetNetworkOwner() == player)
		end
		if not DataService.persistent(player) then
			print("[Check] --    saving is off. Publish, then allow Studio access to API services")
		end
	end
	local ok, message = pcall(function()
		DataStoreService:GetDataStore("DeliveryRush_SelfTest"):SetAsync("ping", os.time())
	end)
	if ok then
		report("data stores accept writes", true)
	else
		print(`[Check] --    data stores unavailable: {message}`)
	end
	print(`[Check] server finished: {passed} passed, {failed} failed`)
	Workspace:SetAttribute("RunCheck", ((Workspace:GetAttribute("RunCheck") or 0) :: number) + 1) -- now the client half
	return failed
end

return SelfTest
