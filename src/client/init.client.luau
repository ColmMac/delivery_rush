--!strict
-- Client entry point.
local Audio = require(script.Audio)
local Intro = require(script.Intro)
local Net = require(script.Net)
local Purchases = require(script.Purchases)
local Store = require(script.Store)

local Coach = require(script.UI.Coach)
local Controls = require(script.UI.Controls)
local Dealership = require(script.UI.Dealership)
local Icons = require(script.UI.Icons)
local Hud = require(script.UI.Hud)
local Kit = require(script.UI.Kit)
local Minimap = require(script.UI.Minimap)
local Phone = require(script.UI.Phone)
local Toasts = require(script.UI.Toasts)

local DriveController = require(script.Drive.DriveController)
local FollowCamera = require(script.Drive.FollowCamera)
local VehicleEffects = require(script.Drive.VehicleEffects)

local Crates = require(script.World.Crates)
local Navigator = require(script.World.Navigator)
local Raiders = require(script.World.Raiders)
local Traffic = require(script.World.Traffic)
local Weather = require(script.World.Weather)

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
Weather.start()

Toasts.start()
Hud.start()
Phone.start()
Dealership.start()
Controls.start()
Minimap.start()
Coach.start()
Kit.watchViewport()

DriveController.start()
FollowCamera.start()
task.spawn(VehicleEffects.start)
task.spawn(Intro.run)

-- anything sent before we were listening
while not Net.call("GetSnapshot") do
	task.wait(1)
end
