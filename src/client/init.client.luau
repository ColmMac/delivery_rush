--!strict
-- Client entry point.
local Audio = require(script.Audio)
local Music = require(script.Music)
local Net = require(script.Net)
local Purchases = require(script.Purchases)
local Store = require(script.Store)

local Controls = require(script.UI.Controls)
local Dealership = require(script.UI.Dealership)
local FullMap = require(script.UI.FullMap)
local Hud = require(script.UI.Hud)
local Juice = require(script.UI.Juice)
local Kit = require(script.UI.Kit)
local Minimap = require(script.UI.Minimap)
local Phone = require(script.UI.Phone)
local Toasts = require(script.UI.Toasts)
local Tutorial = require(script.UI.Tutorial)

local DriveController = require(script.Drive.DriveController)
local Feel = require(script.Drive.Feel)
local FollowCamera = require(script.Drive.FollowCamera)
local VehicleEffects = require(script.Drive.VehicleEffects)

local CarStyle = require(script.World.CarStyle)
local Night = require(script.World.Night)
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
	local loading = delivery and delivery.loading or false
	if loading and not Store.get("Loading") then
		Audio.play("Door")
	end
	Store.set("Loading", loading)
end)

Audio.start()
Purchases.start()
Navigator.start()
Crates.start()
Raiders.start()
Traffic.start()
Weather.start()

Juice.start()
Feel.start()
Music.start()
Toasts.start()
Hud.start()
Phone.start()
Dealership.start()
Controls.start()
FullMap.start()
Minimap.start()
Tutorial.start()
Kit.watchViewport()

DriveController.start()
FollowCamera.start()
task.spawn(VehicleEffects.start)
task.spawn(CarStyle.start)
task.spawn(Night.start)

-- anything sent before we were listening
while not Net.call("GetSnapshot") do
	task.wait(1)
end
Net.report("Ready", if Kit.touch then "Touch" elseif game:GetService("UserInputService").KeyboardEnabled then "Desktop" else "Gamepad")
