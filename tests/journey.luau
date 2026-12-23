--[[ lune run tests/journey
	A brand new player's first minutes: the tutorial from the kerb to the first upgrade, and what analytics records.
]]
local H = require("./harness")()
local Engine, check, remote, S, CL, Store, player, data = H.Engine, H.check, H.remote, H.S, H.CL, H.Store, H.player, H.data
local Config = H.shared("TutorialConfig")
local Tutorial, Phone = CL("UI", "Tutorial"), CL("UI", "Phone")
local gui = player.PlayerGui.Tutorial
local function step()
	local s = Config.Steps[data.tutorial]
	return if s then s.id else "Done"
end
local function logged(call, match)
	local n, last = 0, nil
	for _, e in Engine.logged do
		if e.call == call and match(e.args) then
			n += 1
			last = e
		end
	end
	return n, last
end
local function onboarding(name)
	return logged("LogOnboardingFunnelStepEvent", function(a)
		return a[2] == name
	end)
end
local function funnel(name, stepName)
	return logged("LogFunnelStepEvent", function(a)
		return a[1] == name and a[4] == stepName
	end)
end

-- Roblox lays the screen out; here the buttons just need a size for the spotlight
for name, value in { AbsoluteSize = Engine.roblox.Vector2.new(80, 40), AbsolutePosition = Engine.roblox.Vector2.new(300, 300) } do
	Engine.fallback[name] = value
end

print("tutorial")
check("starts at the car", step() == "GetIn" and Tutorial.active() and gui.Coach.Visible, step())
check("the car is marked", gui.TutorialGlow.Enabled and gui.TutorialCar.Enabled and gui.TutorialCar.Adornee ~= nil)
check("one practice job on the board", #Store.get("Offers").jobs == 1 and Store.get("Offers").jobs[1].type == "Standard")
check("practice job is close to the kerb", Store.get("Offers").jobs[1].pickupDistance <= Config.Job.pickup[2] * 1.5, Store.get("Offers").jobs[1].pickupDistance)
local vehicle = S("VehicleService").get(player)
Engine.fire(vehicle.prompt, "Triggered", player)
Engine.run(0.6)
check("getting in moves on to driving", step() == "Drive", step())
check("the marker goes away", not gui.TutorialGlow.Enabled)
check("key caps are shown", gui.Coach.Keys.Visible)
Engine.keys.W = true
for _ = 1, 40 do
	Engine.run(0.25)
	if step() ~= "Drive" then
		break
	end
end
Engine.keys.W = false
check("driving a little way moves on", step() == "Phone", step())
Engine.run(0.3)
check("the phone button is lit up", gui.Ring.Visible)
H.press("Q")
Engine.run(0.5)
check("opening the phone moves on", step() == "Accept", step())
check("Accept is lit up", gui.Ring.Visible and Phone.isOpen())
local offer = Store.get("Offers").jobs[1]
check("accepting moves on", remote("AcceptJob", offer.id) and step() == "Collect", step())
Engine.run(0.6)
check("cancelling goes back a step", remote("CancelJob") and step() == "Phone", step())
Engine.run(1)
check("and offers another easy one", #Store.get("Offers").jobs == 1)
remote("AcceptJob", Store.get("Offers").jobs[1].id)
Engine.run(0.5)
check("side goals are listed", gui.Coach.Extras:FindFirstChild("Map") ~= nil)
H.press("M")
Engine.run(0.3)
H.press("M")
check("a side goal ticks itself off", gui.Coach.Extras.Map.Text:find("✓") ~= nil)
check("collect", H.nextStop() and step() == "Deliver", step())
check("deliver", H.nextStop() and step() == "Upgrade", step())
Engine.run(0.5)
check("the full board opens afterwards", #Store.get("Offers").jobs == 3)
local cash = data.cash
Engine.run(1)
check("buying an upgrade finishes it", remote("BuyUpgrade", "Hatchback", "Engine") and step() == "Done", step())
Engine.run(0.5)
check("send-off panel and bonus", gui:FindFirstChild("Farewell") ~= nil and data.cash > cash - 1000, data.cash - cash)
check("player is level 2 by the end", (H.shared("Progression").fromXP(data.xp)) >= 2, data.xp)
check("card is gone", not gui.Coach.Visible and not gui.Ring.Visible)
check("cannot be skipped for anything afterwards", not remote("SkipTutorial"))

print("analytics")
for i, name in H.shared("AnalyticsConfig").Onboarding do
	if name ~= "Second delivery" then
		local n = onboarding(name)
		check(`onboarding {i} "{name}" once`, n == 1, n)
	end
end
local order, last = true, 0
for _, e in Engine.logged do
	if e.call == "LogOnboardingFunnelStepEvent" then
		order = order and e.args[1] > last
		last = e.args[1]
	end
end
check("onboarding steps are in order", order)
check("two delivery runs begun, one finished", funnel("Delivery", "Accepted") == 2 and funnel("Delivery", "Delivered") == 1, funnel("Delivery", "Accepted"))
local _, a = funnel("Delivery", "Delivered")
local _, b = funnel("Delivery", "Collected")
check("steps of one run share an id", a and b and a.args[2] == b.args[2])
check("platform is attached", a and a.args[5].CustomField01 == "Desktop", a and a.args[5].CustomField01)
local balance, wrong = 500, 0
for _, e in Engine.logged do
	if e.call == "LogEconomyEvent" then
		balance += if tostring(e.args[1]):find("Source") then e.args[3] else -e.args[3]
		if math.abs(balance - e.args[4]) > 0.5 then
			wrong += 1
		end
	end
end
check("every pound is accounted for", wrong == 0 and math.abs(balance - data.cash) < 0.5, `{balance} vs {data.cash}`)
check("made-up reports refused", not remote("Report", "Hack") and not remote("Report", "Phone", "Bank") and not remote("Report", "Tune", "NotACar") and not remote("Report", {}))
local flooded = false
for _ = 1, 40 do
	Engine.task.spawn(function()
		if not H.service("ReplicatedStorage").Remotes.Report:InvokeServer("Map") then
			flooded = true
		end
	end)
end
Engine.run(0.5)
check("a flood of reports is cut off", flooded)

print("skipping")
local other = H.join("Skipper", 1002)
local otherData = S("DataService").get(other)
check("second player starts the tutorial", otherData.tutorial == 1)
local otherCash = otherData.cash
local skipped
Engine.task.spawn(function()
	skipped = Engine.raw[H.service("ReplicatedStorage").Remotes.SkipTutorial].props.OnServerInvoke(other)
end)
Engine.run(0.3)
check("skipping ends it without the bonus", skipped and otherData.tutorial == Config.Done and otherData.cash == otherCash)
local reconcile = S("DataService").reconcile
check("players from before the tutorial are left alone", reconcile({ cash = 5, deliveries = 12 }).tutorial == Config.Done and reconcile({ cash = 5 }).tutorial == 1)
H.finish()
