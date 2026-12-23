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
		if c.ClassName == "BillboardGui" then
			continue
		end
		table.insert(out.children, dump(c))
	end
	return out
end
fs.writeDir("build/ui")
local function shot(name, height)
	fs.writeFile(`build/ui/{name}{suffix}.json`, serde.encode("json", { size = if touch then { 844, 390 } else { 1280, height or 720 }, tree = dump(player.PlayerGui) }))
	print("dumped", name .. suffix)
end

do -- a mid-game job list with every kind of badge
	data.xp, data.deliveries = 1900, 31
	S("EconomyService").pushProfile(player)
	S("ShiftService").push(player)
	S("SprintService").push(player)
	local jobs = S("JobGenerator").offers(Engine.Random(3), P.player.x, P.player.z, 8, 3)
	for i, id in { "Golden", "Heavy", "Hurry" } do
		jobs[i].modifier, jobs[i].bonus = id, math.floor(jobs[i].payment * 0.6 / 5) * 5
	end
	service("ReplicatedStorage").Remotes.State:FireClient(player, "Offers", { jobs = jobs, refreshAt = 0 })
	Engine.run(0.2)
end
local seasoned = { data.xp, data.deliveries }
data.xp, data.deliveries = 0, 0
S("VehicleService").seat(player)
S("EconomyService").pushProfile(player)
Engine.run(1)
shot("first")
data.xp, data.deliveries = seasoned[1], seasoned[2]
S("EconomyService").pushProfile(player)
UI("Phone").open("Jobs")
Engine.run(0.8)
shot("jobs")
if not touch then
	local phone = player.PlayerGui.Phone.Phone
	local usual = phone.Size
	phone.Size = Engine.roblox.UDim2.fromOffset(336, 900)
	Engine.run(0.3)
	shot("jobs_full", 1000)
	phone.Size = usual
end
S("DeliveryService").pushAll(player)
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
UI("Phone").open("Depot")
Engine.run(1.5)
shot("depot")
data.milestones = { deliveries = 1, streak = 0 }
data.stats = { distance = 31000, raidsEscaped = 2, Golden = 1 }
data.bestStreak = 6
S("MilestoneService").push(player)
S("EconomyService").pushProfile(player)
UI("Phone").open("Rewards")
Engine.run(0.5)
shot("rewards")
if not touch then -- whole scrolling pages at once
	local phone = player.PlayerGui.Phone.Phone
	local size = phone.Size
	phone.Size = Engine.roblox.UDim2.fromOffset(336, 1420)
	shot("rewards_full", 1500)
	UI("Phone").open("Garage")
	Engine.run(0.3)
	for _, b in phone.Garage:GetDescendants() do
		if b.ClassName == "TextButton" and b.Text == "Tune" then
			Engine.fire(b, "Activated")
			break
		end
	end
	Engine.run(0.3)
	shot("tune_full", 1500)
	phone.Size = size
end
UI("Phone").open("Shop")
Engine.run(0.5)
shot("shop")
UI("Phone").close()
Engine.run(0.5)
UI("Dealership").open()
UI("Dealership").select("Titan")
Engine.run(0.5)
shot("dealership")
UI("Dealership").close()
-- driving with a delivery, an event and a raid
S("EventService").begin("RushHour")
S("ShiftService").begin(player)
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
do -- the same job once loaded, going well
	local job = offers[1]
	local State = service("ReplicatedStorage").Remotes.State
	State:FireClient(player, "Delivery", {
		job = job, stage = "ToDropoff", deadline = service("Workspace"):GetServerTimeNow() + job.timeLimit * 0.93,
		loading = false, target = job.dropoffs[1], stop = 1, integrity = 1, raid = nil,
	})
	Engine.run(1)
	shot("pace")
	Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = Engine.roblox.Enum.KeyCode.M, UserInputType = Engine.roblox.Enum.UserInputType.Keyboard }, false)
	Engine.run(0.3)
	shot("map")
	Engine.fire(service("UserInputService"), "InputBegan", { KeyCode = Engine.roblox.Enum.KeyCode.M, UserInputType = Engine.roblox.Enum.UserInputType.Keyboard }, false)
end
S("RaidService").stop(player)
S("EventService").begin("Rain")
local J = S("JobGenerator")
local V = sEnv.require(Shared.VehicleConfig)
service("ReplicatedStorage").Remotes.State:FireClient(player, "Completed", {
	job = offers[1], xp = 32, streak = 5, timeLeft = 12,
	payout = J.payout(offers[1], { vehicle = V.ById.DeliveryVan, timeLeft = 12, streak = 4, raid = "escaped", multipliers = { { label = "Rush hour", factor = 1.5 } } }),
})
Engine.run(3)
shot("receipt")
S("DeliveryService").cancel(player)
Engine.run(6)
shot("next")
Engine.task.spawn(function()
	S("SprintService").toggle(player)
end)
Engine.run(0.5)
local line = sEnv.require(Shared.SprintConfig).course(sEnv.require(Shared.SprintConfig).week()).points[1]
local racer = S("VehicleService").get(player)
racer.model:PivotTo(Engine.roblox.CFrame.new(line.x, 3, line.z))
racer.seenAt, racer.jumped = nil, -math.huge
Engine.run(9)
shot("sprint")
assert(#Engine.errors == 0, "script errors")
