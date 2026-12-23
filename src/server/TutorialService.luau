--!strict
-- Walks a new player through one complete loop: drive, take a job, deliver it, spend the money.
-- Progress only ever comes from things that really happened on the server.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.TutorialConfig)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Moments = require(script.Parent.Moments)
local Network = require(script.Parent.Network)

local TutorialService = {}
local driven: { [Player]: number } = {}

local index: { [string]: number } = {}
for i, step in Config.Steps do
	index[step.id] = i
end

function TutorialService.push(player: Player)
	local data = DataService.get(player)
	if data then
		Network.send(player, "Tutorial", { step = data.tutorial })
	end
end

-- True until the practice delivery is finished: one easy job is offered instead of the usual board
function TutorialService.practising(player: Player): boolean
	local data = DataService.get(player)
	return data ~= nil and data.tutorial <= index.Deliver
end

local function finish(player: Player, data: DataService.SaveData, skipped: boolean)
	data.tutorial = Config.Done
	Network.send(player, "Tutorial", { step = data.tutorial, finished = not skipped, skipped = skipped, cash = if skipped then 0 else Config.FinishCash })
	if skipped then
		Analytics.event(player, "SkippedTutorial")
	else
		Analytics.onboard(player, "Tutorial finished")
		EconomyService.grant(player, Config.FinishCash, Config.FinishXP, "Tutorial")
	end
end

-- `done` has been completed: move on to the step after it, never backwards
local function complete(player: Player, done: string)
	local data = DataService.get(player)
	if not data or data.tutorial >= Config.Done or data.tutorial > index[done] then
		return
	end
	data.tutorial = index[done] + 1
	if data.tutorial >= Config.Done then
		finish(player, data, false)
	else
		TutorialService.push(player)
	end
end

function TutorialService.start()
	Moments.on("Joined", function(player)
		local data = DataService.get(player)
		-- a job in progress is not saved, so someone who left half way starts again from the car
		if data and data.tutorial < index.Upgrade then
			data.tutorial = 1
		end
		driven[player] = 0
	end)
	Moments.on("EnteredCar", function(player)
		complete(player, "GetIn")
	end)
	Moments.on("Drove", function(player, info)
		driven[player] = (driven[player] or 0) + info.studs
		if driven[player] >= Config.DriveStuds then
			complete(player, "Drive")
		end
	end)
	Moments.on("Report", function(player, info)
		if info.what == "Phone" and info.detail == "Jobs" then
			complete(player, "Phone")
		end
	end)
	Moments.on("Accepted", function(player)
		complete(player, "Accept")
	end)
	Moments.on("Collected", function(player)
		complete(player, "Collect")
	end)
	Moments.on("Delivered", function(player)
		complete(player, "Deliver")
	end)
	Moments.on("BoughtUpgrade", function(player)
		complete(player, "Upgrade")
	end)
	Moments.on("Cancelled", function(player)
		local data = DataService.get(player)
		if data and data.tutorial > index.Phone and data.tutorial <= index.Deliver then
			data.tutorial = index.Phone
			TutorialService.push(player)
		end
	end)
	Network.handle("SkipTutorial", 1, function(player)
		local data = DataService.get(player)
		if not data or data.tutorial >= Config.Done then
			return false
		end
		finish(player, data, true)
		Moments.fire("SkippedTutorial", player)
		return true
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		driven[player] = nil
	end)
end

return TutorialService
