--!strict
-- Client entry point.
local Audio = require(script.Audio)
local Intro = require(script.Intro)
local Music = require(script.Music)
local Net = require(script.Net)
local Purchases = require(script.Purchases)
local Store = require(script.Store)

local Coach = require(script.UI.Coach)
local Controls = require(script.UI.Controls)
local DailyRewards = require(script.UI.DailyRewards)
local Garage = require(script.UI.Garage)
local Hud = require(script.UI.Hud)
local Icons = require(script.UI.Icons)
local Kit = require(script.UI.Kit)
local MapScreen = require(script.UI.MapScreen)
local Minimap = require(script.UI.Minimap)
local Phone = require(script.UI.Phone)
local Speedway = require(script.UI.Speedway)
local Toasts = require(script.UI.Toasts)

local DriveController = require(script.Drive.DriveController)
local FollowCamera = require(script.Drive.FollowCamera)
local VehicleEffects = require(script.Drive.VehicleEffects)

local Breakables = require(script.World.Breakables)
local CarFinder = require(script.World.CarFinder)
local Crates = require(script.World.Crates)
local DayNight = require(script.World.DayNight)
local Navigator = require(script.World.Navigator)
local ParkedBodies = require(script.World.ParkedBodies)
local Quality = require(script.World.Quality)
local Raiders = require(script.World.Raiders)
local Signals = require(script.World.Signals)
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
Icons.start()
Purchases.start()
Intro.prepare()
Navigator.start()
Crates.start()
Raiders.start()
Traffic.start()
ParkedBodies.start()
Breakables.start()
Signals.start()
Weather.start()
DayNight.start()
Windows.start()
Quality.start()
CarFinder.start()

Toasts.start()
Hud.start()
Garage.start()
DailyRewards.start()
Phone.start()
Controls.start()
MapScreen.start()
Minimap.start()
Speedway.start()
Coach.start()
Kit.watchViewport()

DriveController.start()
FollowCamera.start()
task.spawn(VehicleEffects.start)
Music.start()
task.spawn(Intro.run)

-- anything sent before we were listening
while not Net.call("GetSnapshot") do
	task.wait(1)
end
