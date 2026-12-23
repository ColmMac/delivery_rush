--!strict
-- Client entry point.
local Audio = require(script.Audio)
local Net = require(script.Net)
local Purchases = require(script.Purchases)
local SelfTest = require(script.SelfTest)
local Store = require(script.Store)

local Controls = require(script.UI.Controls)
local Dealership = require(script.UI.Dealership)
local Hud = require(script.UI.Hud)
local Kit = require(script.UI.Kit)
local Minimap = require(script.UI.Minimap)
local Onboarding = require(script.UI.Onboarding)
local Phone = require(script.UI.Phone)
local Toasts = require(script.UI.Toasts)

local DriveController = require(script.Drive.DriveController)
local Drifts = require(script.Drive.Drifts)
local FollowCamera = require(script.Drive.FollowCamera)
local VehicleEffects = require(script.Drive.VehicleEffects)

local Ambience = require(script.World.Ambience)
local Celebrate = require(script.World.Celebrate)
local CarFinder = require(script.World.CarFinder)
local Crates = require(script.World.Crates)
local DayNight = require(script.World.DayNight)
local Navigator = require(script.World.Navigator)
local Pedestrians = require(script.World.Pedestrians)
local Quality = require(script.World.Quality)
local Raiders = require(script.World.Raiders)
local Traffic = require(script.World.Traffic)
local Weather = require(script.World.Weather)
local Windows = require(script.World.Windows)

Net.listen(Store.set)
Store.on("Delivery", function(delivery)
	-- stage changes get their own cue; loading/progress updates do not
	local stage = delivery and `{delivery.job.id}{delivery.stage}{delivery.stop}` or ""
	if delivery and delivery.stage == "ToDropoff" and Store.get("LastStage") ~= stage then
		Audio.play("Pickup")
	end
	Store.set("LastStage", stage)
end)

Audio.start()
SelfTest.start()
Purchases.start()
Navigator.start()
CarFinder.start()
Crates.start()
Raiders.start()
Traffic.start()
Weather.start()
DayNight.start()
Ambience.start()
Windows.start()
Celebrate.start()
Pedestrians.start()
Quality.start()

Toasts.start()
Hud.start()
Phone.start()
Dealership.start()
Onboarding.start()
Controls.start()
Minimap.start()
Kit.watchViewport()

DriveController.start()
FollowCamera.start()
Drifts.start()
task.spawn(VehicleEffects.start)

-- anything sent before we were listening
while not Net.call("GetSnapshot") do
	task.wait(1)
end
game:GetService("Players").LocalPlayer:SetAttribute("Ready", true) -- lifts the loading screen
