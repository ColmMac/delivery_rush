--[[ lune run tests/settings   (needs build/DeliveryRush.rbxl: rojo build -o build/DeliveryRush.rbxl)
	The settings page: opens, changes what it says it changes, saves, and survives junk.
]]
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local Engine = require("./engine")

local passed, failed = 0, 0
local function check(name, ok, info)
	if ok then
		passed += 1
		print("  ok   " .. name)
	else
		failed += 1
		print(`  FAIL {name}  {tostring(info or "")}`)
	end
end

Engine.loadPlace("build/DeliveryRush.rbxl")
local serverEnv, clientEnv = Engine.environment({}), Engine.environment({})
local service = Engine.service
local Server = service("ServerScriptService").Server
local Client = service("StarterPlayer").StarterPlayerScripts.Client
local Shared = service("ReplicatedStorage").Shared

Engine.task.spawn(Engine.load(Server, serverEnv))
local player = Engine.addPlayer("Tester", 1001, true)
Engine.fire(service("Players"), "PlayerAdded", player)
local Points = serverEnv.require(Shared.CityData).Points
Engine.spawnCharacter(player, Points.player.x, Points.player.z)
Engine.task.spawn(Engine.load(Client, clientEnv))
Engine.run(20) -- past the opening scene

local Settings, Screen = clientEnv.require(Client.Settings), clientEnv.require(Client.UI.SettingsScreen)
local Quality = clientEnv.require(Client.World.Quality)
local Audio = clientEnv.require(Client.Audio)
local Data = serverEnv.require(Server.DataService)
local Config = serverEnv.require(Shared.SettingsConfig)
local gui = player.PlayerGui.Settings
local K = roblox.Enum.KeyCode

local function key(code)
	Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = code, UserInputType = roblox.Enum.UserInputType.Keyboard }, false)
	Engine.run(0.4)
end
local function press(name)
	Engine.fire(gui:FindFirstChild(name, true), "Activated")
	Engine.run(0.3)
end

key(K.P)
check("no key opens it", not Screen.isOpen())
local function cog()
	Engine.fire(player.PlayerGui.SettingsButton.Open, "Activated")
	Engine.run(0.4)
end
cog()
check("the cog opens it", Screen.isOpen())
cog()
check("and shuts it", not Screen.isOpen())
key(K.DPadLeft)
check("a controller has D-pad left", Screen.isOpen())
check("the cog shows no key", not player.PlayerGui.SettingsButton:FindFirstChild("Key", true))
key(K.J)
check("other menus wait", not clientEnv.require(Client.UI.Phone).isOpen())
press("graphics2")
check("low graphics", Quality.level == 2 and not service("Lighting").GlobalShadows and not service("Lighting").Bloom.Enabled)
press("graphics4")
check("high graphics", Quality.level == 0 and service("Lighting").GlobalShadows and service("Lighting").Bloom.Enabled)
local full = Audio.group("Music").Volume
press("MusicDown")
check("music down a step", Settings.get("Music") == 90 and math.abs(Audio.group("Music").Volume - full * 0.9) < 1e-6)
Settings.set("volume", 0)
check("volume 0 is silent", Audio.group("Music").Volume == 0 and Audio.group("World").Volume == 0 and Audio.group("Interface").Volume == 0)
press("units2")
check("km/h", select(2, Settings.speed(100)) == "KM/H" and Settings.speed(100) == 137, Settings.speed(100))
Engine.run(3)
local saved = Data.get(player).settings
check("saved with the player", saved.Music == 90 and saved.volume == 0 and saved.units == "KM/H" and saved.graphics == "High")
check("and kept by a reload", Data.reconcile({ settings = saved }).settings.Music == 90)
for _, name in { "Sound", "Game", "Controls", "Graphics" } do
	press(`{name}Tab`)
	check(`{name} page shows`, gui:FindFirstChild(name, true).Visible)
end
press("Defaults")
check("reset", Settings.get("volume") == 100 and Settings.get("units") == "MPH")
key(K.Backspace)
check("Backspace closes it", not Screen.isOpen())

local junk = Config.clean({ volume = 0 / 0, Music = 1e9, World = "x", units = {}, shake = 1, nope = true })
check("junk is repaired", junk.volume == 100 and junk.Music == 100 and junk.World == 100 and junk.units == "MPH" and junk.shake == true and junk.nope == nil)

-- With a controller something is always chosen in the window on top, or nothing in it could be pressed
do
	local input, chooser = Engine.raw[service("UserInputService")].props, service("GuiService")
	local Phone, Results = clientEnv.require(Client.UI.Phone), clientEnv.require(Client.UI.Results)
	local pad = roblox.Enum.UserInputType.Gamepad1
	local function tap(code)
		Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = code, UserInputType = pad }, false)
		Engine.run(0.4)
	end
	Data.get(player).deliveries = 5
	serverEnv.require(Server.EconomyService).pushProfile(player)
	Engine.run(0.5)
	Results.close()
	input.PreferredInput = roblox.Enum.PreferredInput.Gamepad
	tap(K.ButtonY)
	local first = chooser.SelectedObject
	check("a controller starts on the first job", Phone.isOpen() and first ~= nil and first.Name:find("Accept") ~= nil, first and first:GetFullName())
	tap(K.ButtonR1)
	local second = chooser.SelectedObject
	check("RB turns the page", Phone.page() == "Goals" and second ~= nil and second:IsDescendantOf(player.PlayerGui.Phone), second and second:GetFullName())
	tap(K.ButtonL1)
	check("and LB turns it back", Phone.page() == "Jobs" and Phone.isOpen())
	tap(K.ButtonB)
	check("B closes the window and nothing stays chosen", not Phone.isOpen() and chooser.SelectedObject == nil)
	input.PreferredInput = roblox.Enum.PreferredInput.KeyboardAndMouse
end

-- The same screens on a phone, where Roblox's own buttons fill the top left corner and take every tap there
do
	local input, corner = Engine.raw[service("UserInputService")].props, Engine.raw[service("GuiService")].props
	input.TouchEnabled, input.MouseEnabled = true, false
	corner.TopbarInset = { Min = roblox.Vector2.new(164, 0), Max = roblox.Vector2.new(705, 58) }
	Engine.raw[service("Workspace").CurrentCamera].props.ViewportSize = roblox.Vector2.new(705, 338)
	local phoneEnv = Engine.environment({})
	player.PlayerGui.Garage:Destroy()
	phoneEnv.require(Client.UI.Garage).start()
	Engine.run(0.2)
	check("a phone's way out of the garage is clear of Roblox's buttons", player.PlayerGui.Garage.Top.Position.X.Offset >= 164)
	-- the delivery track shares the top bar with Roblox's buttons and the menu, and makes way when they need the room
	local phoneKit = phoneEnv.require(Client.UI.Kit)
	phoneKit.setMenu(6 * 68)
	local high, size = phoneKit.trackPlace(58, 0.5)
	check("on a phone the delivery is in the top bar, and smaller", high < 10 and size < 0.5, `{high}, {size}`)
	corner.TopbarInset = { Min = roblox.Vector2.new(300, 0), Max = roblox.Vector2.new(705, 58) }
	check("or below it when Roblox's buttons need the room", phoneKit.trackPlace(58, 0.5) >= 58)
end
check("no script errors", #Engine.errors == 0, Engine.errors[1])
print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
