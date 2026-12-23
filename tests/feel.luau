--[[ lune run tests/feel : sounds, camera shake, drift and style pay, horn, music, settings ]]
local fs = require("@lune/fs")
local H = require("./harness")({ save = { tutorial = 8, xp = 3000 } })
local Engine, check, remote, S, CL, Store, player, data = H.Engine, H.check, H.remote, H.S, H.CL, H.Store, H.player, H.data
local service, roblox = H.service, Engine.roblox

print("sound")
local Sounds = H.shared("SoundConfig")
local missing, unused = {}, {}
for name, def in Sounds do
	if not fs.isFile(`assets/audio/{def.file}.ogg`) then
		table.insert(missing, name)
	end
end
for _, file in fs.readDir("assets/audio") do
	local used = false
	for _, def in Sounds do
		used = used or `{def.file}.ogg` == file
	end
	if not used then
		table.insert(unused, file)
	end
end
check("every sound has a file and every file is used", #missing == 0 and #unused == 0, `{table.concat(missing, " ")} / {table.concat(unused, " ")}`)
local Audio = CL("Audio")
local rig = S("VehicleService").get(player)
Engine.fire(rig.prompt, "Triggered", player)
Engine.run(0.6)
local chassis = rig.chassis
local low, high = chassis:FindFirstChild("SmallLow"), chassis:FindFirstChild("SmallHigh")
check("engine idles on the low recording", low.Volume > 0.1 and high.Volume < 0.05, `{low.Volume} {high.Volume}`)
Engine.keys.W = true
local peak, blended = 0, false
for _ = 1, 90 do
	Engine.run(0.05)
	peak = math.max(peak, high.Volume)
	blended = blended or (low.Volume > 0.05 and high.Volume > 0.05)
end
check("it crossfades to the high one as it revs", peak > 0.25 and blended, peak)
check("pitch stays sensible", low.PlaybackSpeed > 0.2 and low.PlaybackSpeed < 5 and high.PlaybackSpeed > 0.2 and high.PlaybackSpeed < 3, high.PlaybackSpeed)
check("wind builds with speed", chassis.Wind.Volume > 0.05)
Engine.played = {}
local camera = service("Workspace").CurrentCamera
local Drive = CL("Drive", "DriveController")

print("knocks")
Engine.emitted = 0
Engine.keys.W = false
local before = camera.CFrame
Engine.raw[chassis].props.AssemblyLinearVelocity = roblox.Vector3.zero -- a wall
Engine.run(0.1)
check("a sudden stop is a crash, with sparks", (Engine.played.Crash or 0) + (Engine.played.Bump or 0) == 1 and Engine.emitted > 5, Engine.emitted)
Engine.run(2)
Engine.played = {}
Engine.keys.W = true
Engine.run(3)
Engine.keys.W, Engine.keys.S = false, true
Engine.run(2)
Engine.keys.S = false
check("hard braking is not a crash", not Engine.played.Crash and not Engine.played.Bump)

print("drifting")
Engine.keys.W = true
Engine.run(3)
Engine.keys.Space, Engine.keys.D = true, true
local shown = false
for _ = 1, 30 do
	Engine.run(0.05)
	shown = shown or player.PlayerGui.Feel.Drift.Visible
end
check("the drift counter appears in a slide", shown)
check("the slide is held, not a spin or a stop", Drive.telemetry.forwardSpeed > 35 and math.abs(Drive.telemetry.sideSpeed) < Drive.telemetry.forwardSpeed, `{Drive.telemetry.forwardSpeed} {Drive.telemetry.sideSpeed}`)
Engine.keys.Space, Engine.keys.D, Engine.keys.W = false, false, false
Engine.run(2.5)
check("and goes away after", not player.PlayerGui.Feel.Drift.Visible)

print("style pay")
local JG = S("JobGenerator")
local job = Store.get("Offers").jobs[1]
local van = H.shared("VehicleConfig").ById.Hatchback
local function pay(extra)
	local ctx = { vehicle = van, timeLeft = 5, streak = 0, multipliers = {} }
	for k, v in extra do
		ctx[k] = v
	end
	return JG.payout(job, ctx).total
end
local base = pay({})
check("drifting tips, up to a limit", pay({ drift = 4 }) > base and pay({ drift = 8 }) == pay({ drift = 500 }) and pay({ drift = 500 }) <= base + job.payment * 0.2 + 1)
check("a perfect stop tips", pay({ bullseye = true }) > base)
check("no showing off when late", pay({ timeLeft = -1, drift = 9, bullseye = true }) == pay({ timeLeft = -1 }))
remote("AcceptJob", job.id)
Engine.run(0.5)
check("deliver on the bullseye", H.nextStop() and H.nextStop())
Engine.run(0.5)
local perfect = false
for _, line in Store.get("Completed").payout.lines do
	perfect = perfect or line.label == "Perfect stop"
end
check("server pays for the perfect stop", perfect and Store.get("Completed").bullseye == true)

print("horn and settings")
check("horn", remote("Horn") and rig.model:GetAttribute("Horn") == 1)
check("horn cannot be spammed", not remote("Horn"))
check("music can be turned off and is remembered", remote("SetSetting", "music", false) and data.settings.music == false)
Engine.run(0.3)
check("unknown settings refused", not remote("SetSetting", "cash", true) and data.settings.cash == nil)
Store.set("Settings", { music = false })
check("music group is silent", service("SoundService").Music.Volume == 0 and service("SoundService").World.Volume > 0)
H.finish()
