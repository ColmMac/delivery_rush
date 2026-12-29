--!strict
-- Background music that follows the action: relaxed while driving, quieter on foot or in menus, urgent in a chase or a race.
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local SoundConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").SoundConfig)
local Audio = require(script.Parent.Audio)
local DriveController = require(script.Parent.Drive.DriveController)
local Store = require(script.Parent.Store)

local Music = {}
local CRUISE = { "Cruise1", "Cruise2" }
local LOOPS = 3 -- times round before changing track

function Music.start()
	local tracks: { [string]: Sound } = {}
	local level: { [string]: number } = {}
	for _, name in { "Cruise1", "Cruise2", "Chase" } do
		tracks[name] = Audio.create(name, SoundService)
		tracks[name].Volume = 0
		level[name] = 0
	end
	local cruise, changeAt = CRUISE[math.random(1, #CRUISE)], 0
	RunService.Heartbeat:Connect(function(dt)
		local raid, race, now = Store.get("Raid"), Store.get("Race"), Workspace:GetServerTimeNow()
		local chased = (raid and not raid.over and now >= raid.startsAt - 1 and now < raid.endsAt) or (race and race.startsAt and race.stage ~= "Back")
		if changeAt == 0 then
			changeAt = os.clock() + LOOPS * 40
		elseif os.clock() > changeAt then
			cruise = if cruise == CRUISE[1] then CRUISE[2] else CRUISE[1]
			changeAt = os.clock() + LOOPS * 40
		end
		local filming = Store.get("Filming") -- it brings its own song
		local wanted = if chased then "Chase" else cruise
		for name, sound in tracks do
			local goal = if name ~= wanted or filming then 0 elseif chased then 1 elseif DriveController.ride then 0.85 else 0.5
			-- a chase cuts in quickly and lets go slowly
			local rate = if chased or filming then 2.5 else 0.6
			level[name] += math.clamp(goal - level[name], -rate * dt, rate * dt)
			sound.Volume = SoundConfig[name].volume * level[name]
			if sound.SoundId ~= "" then
				if level[name] > 0 and not sound.IsPlaying then
					sound:Play()
				elseif level[name] <= 0 and sound.IsPlaying then
					sound:Stop()
				end
			end
		end
	end)
end

return Music
