--[[ lune run tests/uishots [touch]  then  node tests/uishots.js
	Puts the real client UI into interesting states and dumps the GUI tree to build/ui/*.json,
	which uishots.js turns into approximate screenshots (Chromium, not Roblox).
]]
local Engine = require("./engine")
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local touch = process.args[1] == "touch"
local suffix = if touch then "_phone" else ""

Engine.loadPlace("build/DeliveryRush.rbxl")
local service, raw = Engine.service, Engine.raw
if touch then
	raw[service("UserInputService")].props.TouchEnabled = true
	raw[service("UserInputService")].props.MouseEnabled = false
	raw[service("Workspace").CurrentCamera].props.ViewportSize = Engine.roblox.Vector2.new(844, 390)
end
local Shared = service("ReplicatedStorage").Shared
local n = 100
raw[Shared.MonetizationConfig].props.Source = raw[Shared.MonetizationConfig].props.Source:gsub("id = 0", function()
	n += 1
	return `id = {n}`
end)
local sEnv, cEnv = Engine.environment({}), Engine.environment({})
local Server, Client = service("ServerScriptService").Server, service("StarterPlayer").StarterPlayerScripts.Client
Engine.task.spawn(Engine.load(Server, sEnv))
local player = Engine.addPlayer("Tester", 1, true)
Engine.fire(service("Players"), "PlayerAdded", player)
local P = sEnv.require(Shared.CityData).Points
Engine.spawnCharacter(player, P.player.x, P.player.z)
Engine.task.spawn(Engine.load(Client, cEnv))
Engine.run(2)
local S = function(name)
	return sEnv.require(Server[name])
end
local UI = function(name)
	return cEnv.require(Client.UI[name])
end
local data = S("DataService").get(player)

local function value(v)
	local t = typeof(v)
	if t == "Color3" then
		return { math.floor(v.R * 255 + 0.5), math.floor(v.G * 255 + 0.5), math.floor(v.B * 255 + 0.5) }
	elseif t == "UDim2" then
		return { v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset }
	elseif t == "UDim" then
		return { v.Scale, v.Offset }
	elseif t == "Vector2" then
		return { v.X, v.Y }
	elseif t == "EnumItem" then
		return tostring(v):match("[^.]+$")
	elseif t == "number" or t == "string" or t == "boolean" then
		return v
	end
	return nil
end
local KEYS = { "Name", "Position", "Size", "AnchorPoint", "BackgroundColor3", "BackgroundTransparency", "Visible", "Text", "TextSize", "TextColor3", "TextTransparency", "TextXAlignment", "TextYAlignment",
	"TextWrapped", "TextTruncate", "Font", "RichText", "Rotation", "ZIndex", "LayoutOrder", "ClipsDescendants", "CornerRadius", "Color", "Thickness", "Transparency", "Padding", "FillDirection", "HorizontalAlignment", "Scale", "PaddingLeft",
	"PaddingRight", "PaddingTop", "PaddingBottom", "DisplayOrder", "Enabled", "ApplyStrokeMode" }
local function dump(i)
	local out = { class = i.ClassName, props = {}, children = {} }
	for _, k in KEYS do
		local ok, v = pcall(function()
			return i[k]
		end)
		if ok and v ~= nil and not raw[v] then
			out.props[k] = value(v)
		end
	end
	if i.ClassName == "ViewportFrame" then
		for _, m in i:GetChildren() do
			if m.ClassName == "Model" then
				out.props.Text = m.Name
			end
		end
		return out
	end
	for _, c in i:GetChildren() do
		table.insert(out.children, dump(c))
	end
	return out
end
fs.writeDir("build/ui")
local function shot(name)
	fs.writeFile(`build/ui/{name}{suffix}.json`, serde.encode("json", { size = if touch then { 844, 390 } else { 1280, 720 }, tree = dump(player.PlayerGui) }))
	print("dumped", name .. suffix)
end

Engine.run(1)
shot("tutorial1")
data.tutorial = 3
S("TutorialService").push(player)
Engine.run(2)
shot("tutorial3")
data.tutorial = 4
S("TutorialService").push(player)
UI("Phone").open("Jobs")
Engine.run(2)
shot("tutorial4")
UI("Phone").close()
data.tutorial = 5
S("TutorialService").push(player)
Engine.run(2)
shot("tutorial5")
data.tutorial = 8
service("ReplicatedStorage").Remotes.State:FireClient(player, "Tutorial", { step = 8, finished = true, cash = 300 })
Engine.run(0.6)
shot("tutorial8")
Engine.fire(player.PlayerGui.Tutorial.Farewell.Go, "Activated")
S("DeliveryService").refresh(player)
UI("Phone").open("Jobs")
Engine.run(0.8)
shot("jobs")
data.cash, data.xp, data.streak, data.deliveries, data.earned = 6480, 1900, 4, 31, 7200
data.owned.DeliveryVan = true
data.paints.Hatchback = 7
S("EconomyService").pushProfile(player)
S("QuestService").progress(player, "deliveries", 4)
S("QuestService").push(player)
UI("Phone").open("Garage")
Engine.run(1)
shot("garage")
data.depot.couriers, data.depot.banked = 3, 2140
S("DepotService").push(player)
Engine.fire(player.PlayerGui.Phone:FindFirstChild("Tune", true), "Activated")
Engine.run(0.6)
for _, c in player.PlayerGui.Phone.Phone.Garage.ScrollingFrame:GetChildren() do -- the picture cannot scroll, so take away the top
	if c:IsA("GuiObject") and c.LayoutOrder < 20 then
		c:Destroy()
	end
end
shot("style")
data.stats = { deliveries = 31, onTime = 27, bestStreak = 9, cash = 7200, distance = 26000, drift = 64, bullseye = 7, raidsEscaped = 3, Express = 6, crates = 1, quests = 4, upgrades = 3, cars = 1 }
data.badges = { Parcels = 1, OnTime = 1, Streak = 1, Money = 1, Distance = 1, Drift = 1, Bullseye = 1, Raids = 1, Express = 1, Cars = 1 }
data.title, data.mastery, data.week = "Drift", { Hatchback = 22, DeliveryVan = 9 }, { id = math.floor(1.8e9 / 604800), cash = 7200 }
for i, l in sEnv.require(Shared.CityData).Locations do
	if l.kind == "Restaurant" and #l.id > 0 then
		data.regulars[l.id] = i % 13 + 1
	end
end
S("CareerService").push(player)
UI("Phone").open("Career")
Engine.run(0.5)
shot("career")
for _, view in { "Badges", "Regulars", "Weekly" } do
	service("ReplicatedStorage").Remotes.State:FireClient(player, "Board", { me = 1, mine = 7200, endsAt = 1.8e9 + 3 * 86400, rows = { { id = 5, name = "SpeedyParcel", cash = 48210 }, { id = 6, name = "VanLife22", cash = 31900 }, { id = 1, name = "Tester", cash = 7200 } } })
	Engine.fire(player.PlayerGui.Phone.Phone.Career.Views[view], "Activated")
	Engine.run(0.5)
	shot(view:lower())
end
UI("Phone").open("Depot")
Engine.run(1.5)
shot("depot")
UI("Phone").open("Rewards")
Engine.run(0.5)
shot("rewards")
UI("Phone").open("Shop")
Engine.run(0.5)
shot("shop")
UI("Phone").close()
Engine.run(0.5)
UI("Dealership").open()
Engine.run(0.5)
shot("dealership")
UI("Dealership").close()
-- driving with a delivery, an event and a raid
S("EventService").begin("RushHour")
S("VehicleService").seat(player)
Engine.run(0.5)
local offers = cEnv.require(Client.Store).get("Offers").jobs
Engine.task.spawn(function()
	S("DeliveryService").accept(player, offers[1].id)
end)
Engine.run(1)
UI("FullMap").open()
Engine.run(0.5)
shot("map")
UI("FullMap").close()
data.tutorial = 6
S("TutorialService").push(player)
Engine.run(2)
shot("tutorial6")
data.tutorial = 8
S("TutorialService").push(player)
Engine.run(3)
Engine.keys.W = true
Engine.keys.LeftShift = true
Engine.run(3)
Engine.keys.Space, Engine.keys.D = true, true
Engine.run(1.6)
shot("drift")
Engine.keys.Space, Engine.keys.D, Engine.keys.LeftShift = false, false, false
S("EventService").begin("Dash")
Engine.run(0.35)
shot("eventstart")
Engine.run(4)
UI("FullMap").open()
Engine.run(0.5)
shot("eventmap")
UI("FullMap").close()
S("EventService").begin("RushHour")
Engine.run(4)
S("RaidService").begin(player, 2, function() end)
Engine.run(8)
shot("driving")
S("RaidService").stop(player)
S("EventService").begin("Rain")
local J = S("JobGenerator")
local V = sEnv.require(Shared.VehicleConfig)
service("ReplicatedStorage").Remotes.State:FireClient(player, "Completed", {
	job = offers[1], xp = 32, streak = 5, timeLeft = 12, bullseye = true,
	payout = J.payout(offers[1], { vehicle = V.ById.DeliveryVan, timeLeft = 12, streak = 4, raid = "escaped", drift = 6, bullseye = true, multipliers = { { label = "Rush hour", factor = 1.5 } } }),
})
Engine.run(0.7)
shot("receipt")
assert(#Engine.errors == 0, "script errors")
