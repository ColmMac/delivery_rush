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
Engine.run(17) -- past the opening cutscene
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
local KEYS = {
	"CanvasPosition",
	"Name",
	"Position",
	"Size",
	"AnchorPoint",
	"BackgroundColor3",
	"BackgroundTransparency",
	"Visible",
	"Text",
	"TextSize",
	"TextColor3",
	"TextTransparency",
	"TextXAlignment",
	"TextYAlignment",
	"TextWrapped",
	"TextTruncate",
	"Font",
	"RichText",
	"Rotation",
	"ZIndex",
	"LayoutOrder",
	"ClipsDescendants",
	"CornerRadius",
	"Color",
	"Thickness",
	"Transparency",
	"Padding",
	"FillDirection",
	"HorizontalAlignment",
	"Scale",
	"PaddingLeft",
	"PaddingRight",
	"PaddingTop",
	"PaddingBottom",
	"DisplayOrder",
	"MaxTextSize",
	"Enabled",
	"ApplyStrokeMode",
}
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
	if i.ClassName == "ImageLabel" then
		out.props.Text = i:GetAttribute("Icon")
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

UI("Phone").open("Jobs")
Engine.run(0.8)
shot("jobs")
data.cash, data.xp, data.streak, data.deliveries, data.earned = 6480, 1900, 4, 31, 7200
data.owned.DeliveryVan = true
data.styles.Hatchback = { paint = "60b8ec" }
S("EconomyService").pushProfile(player)
S("QuestService").progress(player, "deliveries", 4)
S("QuestService").push(player)
local function press(gui, name)
	Engine.fire(player.PlayerGui[gui]:FindFirstChild(name, true), "Activated")
	Engine.run(0.6)
end
UI("Garage").open()
Engine.run(1)
shot("garage")
press("Garage", "HomeCars")
press("Garage", "SportsSedan")
shot("garage_cars")
press("Garage", "Back")
press("Garage", "HomePerformance")
shot("garage_performance")
press("Garage", "Back")
press("Garage", "HomeLooks")
shot("garage_looks")
press("Garage", "Mix")
shot("garage_mix")
press("Garage", "Back")
press("Garage", "HomeBody")
shot("garage_body")
UI("Garage").close()
UI("DailyRewards").open()
Engine.run(1)
shot("daily")
UI("DailyRewards").close()
UI("MapScreen").open()
Engine.run(1)
shot("map")
UI("MapScreen").close()
data.depot.couriers, data.depot.banked = 3, 2140
S("DepotService").push(player)
UI("Phone").open("Depot")
Engine.run(1.5)
shot("depot")
UI("Phone").open("Rewards")
Engine.run(0.5)
shot("rewards")
UI("Phone").open("Goals")
Engine.run(0.5)
shot("goals")
UI("Phone").open("Shop")
Engine.run(0.5)
shot("shop")
do
	local list = player.PlayerGui.Phone:FindFirstChild("StarterPack", true).Parent
	for i = 1, 3 do -- further down the list
		raw[list].props.CanvasPosition = Engine.roblox.Vector2.new(0, i * 430)
		shot(`shop{i + 1}`)
	end
	local MC = cEnv.require(Shared.MonetizationConfig)
	local friend = Engine.addPlayer("Ben", 2)
	Engine.addPlayer("Isla_2015", 3)
	UI("Gifts").pick(MC.ByKey.NebulaWrap)
	Engine.run(0.6)
	Engine.fire(player.PlayerGui.Gifts:FindFirstChild("To2", true), "Activated")
	Engine.run(0.3)
	shot("gift_send")
	UI("Gifts").close()
	UI("Personal").open("Plates")
	Engine.run(0.5)
	shot("plates")
	UI("Personal").open("Horns")
	Engine.run(0.5)
	shot("horns")
	UI("Personal").close()
	S("Network").send(player, "Gifts", { { key = "NebulaWrap", from = "Ben", note = 1 } })
	Engine.run(1.5)
	shot("gift_box")
	Engine.fire(player.PlayerGui.Gifts:FindFirstChild("Open", true), "Activated")
	Engine.run(1.6)
	shot("gift_open")
	Engine.fire(player.PlayerGui.Gifts:FindFirstChild("Thanks", true), "Activated")
	Engine.run(0.5)
	UI("Garage").close()
	friend.Parent = nil
	Engine.run(1)
end
UI("Phone").close()
Engine.run(0.5)
-- driving with a delivery, an event and a raid
S("EventService").begin("RushHour")
S("VehicleService").seat(player)
Engine.run(0.5)
local offers = cEnv.require(Client.Store).get("Offers").jobs
Engine.task.spawn(function()
	S("DeliveryService").accept(player, offers[1].id)
end)
Engine.run(4.5)
Engine.keys.W = true
Engine.run(2)
S("RaidService").begin(player, 2, function() end)
Engine.run(8)
shot("driving")
S("RaidService").stop(player)
S("EventService").begin("Rain")
local J = S("JobGenerator")
local V = sEnv.require(Shared.VehicleConfig)
service("ReplicatedStorage").Remotes.State:FireClient(player, "Completed", {
	job = offers[1],
	xp = 32,
	streak = 5,
	timeLeft = 12,
	payout = J.payout(
		offers[1],
		{ vehicle = V.ById.DeliveryVan, timeLeft = 12, streak = 4, raid = "escaped", multipliers = { { label = "Rush hour", factor = 1.5 } } }
	),
})
Engine.run(3)
shot("receipt")
assert(#Engine.errors == 0, "script errors")
